#!/usr/bin/env python3
"""Read-only, fresh-home access smoke; fails closed on missing required credentials."""
import json
import os
import select
import subprocess
import sys
import signal



def check(command, *, env=None):
    try:
        result = subprocess.run(command, env=env, text=True, capture_output=True, timeout=180 if command[0] == "node" else 40)
    except subprocess.TimeoutExpired as error:
        raise RuntimeError(f"{command[0]} timed out") from error
    if result.returncode:
        raise RuntimeError(f"{command[0]} failed (exit {result.returncode})")
    return result.stdout.strip()


def require(name):
    value = os.environ.get(name)
    if not value:
        raise RuntimeError(f"missing required {name}")
    return value


def has_vercel_team(result, expected):
    def matches(value):
        if isinstance(value, list):
            return any(map(matches, value))
        if isinstance(value, dict):
            return value.get("id") == expected or value.get("slug") == expected or any(map(matches, value.values()))
        return False

    payloads = [result.get("structuredContent")]
    for item in result.get("content", []):
        try:
            payloads.append(json.loads(item["text"]))
        except (KeyError, TypeError, ValueError):
            continue
    return any(map(matches, payloads))


HTTP_MCP_CHECK = r"""
const url = "https://mcp.sentry.dev/mcp/creativetoolkits";
const token = process.env.SENTRY_MCP_KEY;
async function rpc(method, credential, session, args = {}, allowDenied = false) {
  const headers = {"Authorization": "Sentry-Bearer " + credential, "Content-Type": "application/json", "Accept": "application/json, text/event-stream"};
  if (session) headers["Mcp-Session-Id"] = session;
  const response = await fetch(url, {method: "POST", headers, body: JSON.stringify({
    jsonrpc: "2.0", id: 1, method, params: method === "initialize"
      ? {protocolVersion: "2025-03-26", capabilities: {}, clientInfo: {name: "rex-access-check", version: "1"}} : args
  }), signal: AbortSignal.timeout(20000)});
  if (!response.ok) return {status: response.status};
  const body = await response.text();
  const data = response.headers.get("content-type")?.includes("text/event-stream")
    ? body.split("\n").find(line => line.startsWith("data: "))?.slice(6) : body;
  const message = JSON.parse(data);
  if (message.error || message.result?.isError) {
    if (allowDenied) return {error: message.error || message.result};
    throw Error("sentry " + method + " failed");
  }
  return {result: message.result, session: response.headers.get("mcp-session-id") || session};
}
const init = await rpc("initialize", token);
if (!init.result?.serverInfo) throw Error("sentry did not initialize");
const notification = await fetch(url, {method: "POST", headers: {"Authorization": "Sentry-Bearer " + token, "Content-Type": "application/json", "Accept": "application/json, text/event-stream", ...(init.session ? {"Mcp-Session-Id": init.session} : {})}, body: JSON.stringify({jsonrpc: "2.0", method: "notifications/initialized"}), signal: AbortSignal.timeout(20000)});
if (!notification.ok) throw Error("sentry initialization acknowledgement failed");
const tools = await rpc("tools/list", token, init.session);
if (!tools.result?.tools?.length) throw Error("sentry has no authorized tools");
const toolName = "find_projects";
if (!tools.result.tools.some(tool => tool.name === toolName)) throw Error("sentry read tool unavailable");
const called = await rpc("tools/call", token, init.session, {name: toolName, arguments: {}});
const expected = process.env.REX_EXPECTED_SENTRY_PROJECT;
function hasIdentity(value) {
  if (Array.isArray(value)) return value.some(hasIdentity);
  if (!value || typeof value !== "object") return false;
  if (["id", "slug", "name", "projectId"].some(key => String(value[key]) === expected)) return true;
  return Object.values(value).some(hasIdentity);
}
const payloads = [called.result?.structuredContent, ...(called.result?.content?.map(item => {
  try { return JSON.parse(item.text); } catch { return null; }
}) || [])];
// Older Sentry servers render project rows as Markdown rather than JSON.
const markdownProject = called.result?.content?.some(item => {
  if (typeof item.text !== "string") return false;
  const slug = expected.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return new RegExp("(?:^|\\n)\\s*(?:[-*]\\s*)?(?:(?:\\*\\*)?slug(?:\\*\\*)?\\s*:\\s*`?" + slug + "`?(?=\\s|$)|(?:\\*\\*|`)?" + slug + "(?:\\*\\*|`)?(?=\\s|\\(|$))", "im").test(item.text)
    || new RegExp("/projects/" + slug + "(?:/|[?#)]|$)").test(item.text);
});
if (!payloads.some(hasIdentity) && !markdownProject) throw Error("sentry did not return the expected project");
const denied = await rpc("tools/call", "nonsecret-invalid-auth-probe", undefined, {name: toolName, arguments: {}}, true);
if (![401, 403].includes(denied.status) &&
    !(denied.error && /unauthori[sz]ed|authori[sz]ation expired|re-authori[sz]e|invalid.{0,20}token|authentication|forbidden|access denied/i.test(JSON.stringify(denied.error))))
  throw Error("sentry accepted a false credential");
console.log("sentry: authenticated project read succeeded; invalid credential denied");
"""


def check_vercel_access():
    """Verify native owner identity and the separately rendered community MCP."""
    expected_user = require("REX_EXPECTED_VERCEL_USER")
    expected_native_team = require("REX_EXPECTED_VERCEL_TEAM")
    expected_mcp_team = require("REX_EXPECTED_VERCEL_MCP_TEAM")

    native = json.loads(check([
        "vercel", "whoami", "--format=json", "--non-interactive",
        "--scope", expected_native_team,
    ]))
    team = native.get("team")
    if isinstance(team, dict):
        team_ids = (team.get("id"), team.get("slug"))
    else:
        team_ids = (team, native.get("teamId"), native.get("teamSlug"))
    if native.get("username") != expected_user or expected_native_team not in team_ids:
        raise RuntimeError("unexpected native Vercel user or team")

    config_path = os.path.join(os.path.expanduser("~"), ".omp", "agent", "mcp.json")
    with open(config_path, encoding="utf-8") as config_file:
        server = json.load(config_file).get("mcpServers", {}).get("vercel", {})
    command = server.get("command")
    args = server.get("args", [])
    child_env = server.get("env", {})
    if (server.get("type") != "stdio" or not isinstance(command, str) or not command
            or not isinstance(args, list) or not all(isinstance(arg, str) for arg in args)
            or not isinstance(child_env, dict) or not child_env.get("VERCEL_TOKEN")):
        raise RuntimeError("rendered Vercel MCP stdio credentials or launcher missing")
    proc = subprocess.Popen(
        [command, *args], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL, text=True, start_new_session=True,
        env={**os.environ, **child_env},
    )
    try:
        calls = (
            ("initialize", {"protocolVersion": "2025-03-26", "capabilities": {},
                            "clientInfo": {"name": "rex-access-check", "version": "1"}}),
            ("tools/list", {}),
            ("tools/call", {"name": "vercel_list_teams", "arguments": {}}),
        )
        for index, (method, params) in enumerate(calls, 1):
            proc.stdin.write(json.dumps({"jsonrpc": "2.0", "id": index, "method": method, "params": params}) + "\n")
            proc.stdin.flush()
            while True:
                ready, _, _ = select.select([proc.stdout], [], [], 30)
                if not ready:
                    raise RuntimeError("Vercel MCP response timed out")
                line = proc.stdout.readline()
                if not line:
                    raise RuntimeError("Vercel MCP ended before response")
                response = json.loads(line)
                if response.get("id") == index:
                    if "error" in response or response.get("result", {}).get("isError") or not response.get("result"):
                        raise RuntimeError(f"Vercel MCP {method} failed")
                    if method == "tools/call" and not has_vercel_team(response["result"], expected_mcp_team):
                        raise RuntimeError("expected Vercel MCP team ID/slug not accessible")
                    break
    finally:
        if proc.poll() is None:
            os.killpg(proc.pid, signal.SIGTERM)
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(proc.pid, signal.SIGKILL)
                proc.wait(timeout=5)
    print("vercel: native owner and configured MCP team verified")


def main():
    expected = require("REX_EXPECTED_KUBE_IDENTITY")
    kube = require("KUBECONFIG")
    for name in (
        "REX_EXPECTED_AWS_ACCOUNT", "REX_EXPECTED_AWS_ARN", "REX_EXPECTED_POSTGRES_IDENTITY",
        "REX_EXPECTED_SUPABASE_PROJECT_ID", "REX_EXPECTED_SENTRY_PROJECT",
        "SUPABASE_ACCESS_TOKEN", "SENTRY_MCP_KEY",
    ):
        require(name)
    profile = os.environ.get("REX_AWS_PROFILE", "ctk-operator")
    env = {key: value for key, value in os.environ.items() if key not in (
        "AWS_ACCESS_KEY_ID", "AWS_SECRET_ACCESS_KEY", "AWS_SESSION_TOKEN",
        "AWS_SECURITY_TOKEN", "AWS_PROFILE", "AWS_REGION", "AWS_DEFAULT_REGION",
        "AWS_ENDPOINT_URL", "AWS_ENDPOINT_URL_STS",
    )}
    identity = check(["kubectl", "--kubeconfig", kube, "auth", "whoami", "-o", "json"])
    if json.loads(identity)["status"]["userInfo"]["username"] != expected:
        raise RuntimeError("unexpected Kubernetes identity")
    if check(["kubectl", "--kubeconfig", kube, "auth", "can-i", "get", "applications.argoproj.io", "-n", "argocd"]) != "yes":
        raise RuntimeError("Argo read permission denied")
    # Review the actual anonymous user and unauthenticated group explicitly;
    # kubectl auth can-i --as does not model that group without --as-group.
    review = {
        "apiVersion": "authorization.k8s.io/v1",
        "kind": "SubjectAccessReview",
        "spec": {
            "user": "system:anonymous",
            "groups": ["system:unauthenticated"],
            "resourceAttributes": {"namespace": "argocd", "verb": "get", "resource": "secrets"},
        },
    }
    try:
        result = subprocess.run(
            ["kubectl", "--kubeconfig", kube, "create", "-f", "-", "-o", "json"],
            input=json.dumps(review), text=True, capture_output=True, timeout=40,
        )
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("anonymous Kubernetes denial timed out") from error
    if result.returncode:
        raise RuntimeError(f"anonymous Kubernetes access review failed (exit {result.returncode})")
    status = json.loads(result.stdout).get("status", {})
    if not isinstance(status, dict) or status.get("evaluationError") or status.get("allowed") is not False:
        raise RuntimeError("anonymous Kubernetes secret denial not verified")
    check(["argocd-core.sh", "--in-cluster", "app", "list", "-o", "json"])
    aws = json.loads(check(["aws", "--profile", profile, "sts", "get-caller-identity", "--output", "json"], env=env))
    if aws.get("Account") != require("REX_EXPECTED_AWS_ACCOUNT") or aws.get("Arn") != require("REX_EXPECTED_AWS_ARN"):
        raise RuntimeError("unexpected AWS account or principal")
    projects = json.loads(check(["supabase", "projects", "list", "--output", "json"]))
    if not isinstance(projects, list) or not any(
        project.get("id") == require("REX_EXPECTED_SUPABASE_PROJECT_ID") for project in projects
    ):
        raise RuntimeError("expected Supabase project not accessible")
    pg = check(["psql", "-Atqc", "SELECT current_user || '|' || current_database()"])
    if pg != require("REX_EXPECTED_POSTGRES_IDENTITY"):
        raise RuntimeError("unexpected PostgreSQL identity")
    # MCP probes below perform provider reads and assert the expected project/team.
    print(check(["node", "--input-type=module", "-e", HTTP_MCP_CHECK]))
    check_vercel_access()
    print("Kubernetes, Argo, AWS, Supabase: access checked; PostgreSQL: identity checked (elevated owner grants verified separately)")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, RuntimeError) as error:
        print(f"access check failed: {error}", file=sys.stderr)
        sys.exit(1)
