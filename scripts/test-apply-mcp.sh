#!/usr/bin/env sh
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home/.omp/agent" "$tmp/home/.codex"
for command in bunx npx codex; do
  printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/$command"
  chmod +x "$tmp/bin/$command"
done
cat > "$tmp/bin/omp" <<'SH'
#!/bin/sh
printf "%s\n" "$@" >> "$OMP_ARG_LOG"
SH
cat > "$tmp/bin/op" <<'SH'
#!/bin/sh
touch "$OP_MARKER"
exit 1
SH
chmod +x "$tmp/bin/omp" "$tmp/bin/op"
printf '{"mcpServers":{"sentry":{"headers":{"Authorization":"old"}},"posthog":{"headers":{"Authorization":"STALE_POSTHOG_SECRET"}},"linear-server":{"headers":{"Authorization":"STALE_LINEAR_SECRET"}},"linear-ctk":{"headers":{"Authorization":"STALE_CTK_SECRET"}},"local":{"command":"local"}}}\n' > "$tmp/home/.omp/agent/mcp.json"
printf '{"mcpServers":{"custom":{"command":"local"},"coordinator":{"command":"stale"},"posthog":{"headers":{"Authorization":"STALE_POSTHOG_SECRET"}}},"model":"keep"}\n' > "$tmp/home/.claude.json"
# Preserve local tables, replace a managed name, and remove the retired managed block.
printf 'model = "keep"\n\n[mcp_servers.coordinator]\ncommand = "old"\n\n[mcp_servers.coordinator.env]\nX = "1"\n\n[mcp_servers.local]\ncommand = "local"\n\n# >>> dev-config managed mcp servers >>>\n[mcp_servers.posthog]\nurl = "https://example.invalid"\n\n[mcp_servers.posthog.http_headers]\nAuthorization = "STALE_POSTHOG_SECRET"\n# <<< dev-config managed mcp servers <<<\n' > "$tmp/home/.codex/config.toml"
chmod 644 "$tmp/home/.omp/agent/mcp.json" "$tmp/home/.claude.json" "$tmp/home/.codex/config.toml"
export HOME="$tmp/home" PATH="$tmp/bin:$PATH" OP_MARKER="$tmp/op-called" OMP_ARG_LOG="$tmp/omp-argv"
export DEV_CONFIG_MCP_AUTH_SOURCE=env
export LINEAR_API_KEY=TEST_SECRET_LINEAR_987 SENTRY_MCP_KEY=TEST_SECRET_SENTRY_987
export LINEAR_AUDIOSPACE_API_KEY=TEST_SECRET_AUDIOSPACE_987
unset LINEAR_CTK_API_KEY OP_SERVICE_ACCOUNT_TOKEN
unset POSTHOG_MCP_KEY
export VERCEL_MCP_TOKEN=TEST_SECRET_VERCEL_987
export VERCEL_TOKEN=TEST_SECRET_LEGACY_VERCEL_987 COORDINATOR_API_TOKEN=TEST_SECRET_COORDINATOR_987
sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"
test ! -e "$OP_MARKER"
python3 - "$tmp/home" "$tmp/output" "$tmp/error" "$tmp/omp-argv" <<'PY'
import json, pathlib, sys, tomllib
home = pathlib.Path(sys.argv[1])
claude = json.loads((home / '.claude.json').read_text())
omp = json.loads((home / '.omp/agent/mcp.json').read_text())
codex = tomllib.loads((home / '.codex/config.toml').read_text())
expected = {'linear-projects', 'effect-docs', 'vercel', 'sentry'}
assert expected <= set(claude['mcpServers']) and expected <= set(omp['mcpServers'])
assert expected <= set(codex['mcp_servers'])
assert all('posthog' not in config for config in (claude['mcpServers'], omp['mcpServers'], codex['mcp_servers']))
# Optional servers without a credential are skipped and their stale entries removed.
assert all('linear-ctk' not in config and 'linear-server' not in config for config in (claude['mcpServers'], omp['mcpServers'], codex['mcp_servers']))
assert omp['mcpServers']['linear-audiospace']['headers']['Authorization'] == 'Bearer TEST_SECRET_AUDIOSPACE_987'
assert all('STALE_POSTHOG_SECRET' not in json.dumps(config) for config in (claude, omp, codex))
assert codex['mcp_servers']['coordinator']['env']['COORDINATOR_API_TOKEN'] == 'TEST_SECRET_COORDINATOR_987'
# Claude gets coordinator from its marketplace plugin; the managed stale entry is removed.
assert 'coordinator' not in claude['mcpServers'] and 'coordinator' in omp['mcpServers']
assert codex['mcp_servers']['local'] == {'command': 'local'}
assert omp['mcpServers']['sentry']['headers']['Authorization'] == 'Sentry-Bearer TEST_SECRET_SENTRY_987'
assert claude['mcpServers']['vercel']['env']['VERCEL_TOKEN'] == 'TEST_SECRET_VERCEL_987'
assert omp['mcpServers']['vercel']['env']['VERCEL_TOKEN'] == 'TEST_SECRET_VERCEL_987'
assert codex['mcp_servers']['vercel']['env']['VERCEL_TOKEN'] == 'TEST_SECRET_VERCEL_987'
assert all('TEST_SECRET_LEGACY_VERCEL_987' not in json.dumps(config) for config in (claude, omp, codex))
assert claude['model'] == 'keep' and claude['mcpServers']['custom']['command'] == 'local'
assert omp['mcpServers']['local']['command'] == 'local'
assert all('TEST_SECRET_' not in pathlib.Path(path).read_text() for path in sys.argv[2:])
PY
# Previously managed tables outside the Codex block must also be removed.
printf '\n[mcp_servers.posthog]\nurl = "https://example.invalid"\n' >> "$tmp/home/.codex/config.toml"
sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"
python3 - "$tmp/home/.codex/config.toml" <<'PY'
import pathlib, sys, tomllib
servers = tomllib.loads(pathlib.Path(sys.argv[1]).read_text())['mcp_servers']
assert 'posthog' not in servers and servers['local'] == {'command': 'local'}
PY
cp "$tmp/home/.omp/agent/mcp.json" "$tmp/good-omp.json"
cp "$tmp/home/.claude.json" "$tmp/good-claude.json"
cp "$tmp/home/.codex/config.toml" "$tmp/good-codex.toml"
unset VERCEL_MCP_TOKEN
if sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"; then
  echo 'missing required MCP credential succeeded unexpectedly' >&2
  exit 1
fi
case "$(cat "$tmp/error")" in
  *"missing required MCP credential for vercel (env)"*) ;;
  *) echo 'required credential failure was not visible' >&2; exit 1 ;;
esac
case "$(cat "$tmp/error")" in
  *TEST_SECRET_*) echo 'credential leaked in renderer error' >&2; exit 1 ;;
esac
cmp "$tmp/good-omp.json" "$tmp/home/.omp/agent/mcp.json"
cmp "$tmp/good-claude.json" "$tmp/home/.claude.json"
cmp "$tmp/good-codex.toml" "$tmp/home/.codex/config.toml"
test ! -e "$OP_MARKER"
export VERCEL_MCP_TOKEN=TEST_SECRET_VERCEL_987 DEV_CONFIG_MCP_AUTH_SOURCE=op
if sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"; then
  echo 'op failure fell back to environment unexpectedly' >&2
  exit 1
fi
test -e "$OP_MARKER"
cmp "$tmp/good-omp.json" "$tmp/home/.omp/agent/mcp.json"
export DEV_CONFIG_MCP_AUTH_SOURCE=env
MCP_TARGET_CLAUDE=0 MCP_TARGET_OMP=0 MCP_TARGET_CODEX=0 \
  MCP_SERVERS_FILE="$tmp/absent.json" sh "$root/ai/mcp/apply-mcp.sh"
cmp "$tmp/good-omp.json" "$tmp/home/.omp/agent/mcp.json"
cmp "$tmp/good-claude.json" "$tmp/home/.claude.json"
cmp "$tmp/good-codex.toml" "$tmp/home/.codex/config.toml"
printf '{"mcpServers":{}}\n' > "$tmp/empty.json"
MCP_SERVERS_FILE="$tmp/empty.json" sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"
python3 - "$tmp/home" "$tmp/output" "$tmp/error" "$tmp/omp-argv" <<'PY'
import json, pathlib, sys, tomllib
home = pathlib.Path(sys.argv[1])
for path in (home / '.claude.json', home / '.omp/agent/mcp.json', home / '.codex/config.toml'):
    assert path.stat().st_mode & 0o777 == 0o600, path
assert all('TEST_SECRET_' not in pathlib.Path(path).read_text() for path in sys.argv[2:])
claude = json.loads((home / '.claude.json').read_text())
omp = json.loads((home / '.omp/agent/mcp.json').read_text())
codex = tomllib.loads((home / '.codex/config.toml').read_text())
assert claude['model'] == 'keep' and claude['mcpServers'] == {'custom': {'command': 'local'}}
assert omp['mcpServers'] == {'local': {'command': 'local'}}
assert codex['model'] == 'keep' and codex['mcp_servers'] == {'local': {'command': 'local'}}
PY
# env mode with a service-account token: a missing optional key comes from 1Password; required keys never do.
cat > "$tmp/bin/op" <<'SH'
#!/bin/sh
[ "$1 $2" = "read op://Creativetoolkits/Linear/credential" ] || exit 1
printf 'TEST_SECRET_CTK_OP_987\n'
SH
OP_SERVICE_ACCOUNT_TOKEN=test sh "$root/ai/mcp/apply-mcp.sh" > "$tmp/output" 2> "$tmp/error"
python3 - "$tmp/home" <<'PY'
import json, pathlib, sys
omp = json.loads((pathlib.Path(sys.argv[1]) / '.omp/agent/mcp.json').read_text())['mcpServers']
assert omp['linear-ctk']['headers']['Authorization'] == 'Bearer TEST_SECRET_CTK_OP_987'
assert omp['linear-projects']['headers']['Authorization'] == 'Bearer TEST_SECRET_LINEAR_987'
assert omp['linear-audiospace']['headers']['Authorization'] == 'Bearer TEST_SECRET_AUDIOSPACE_987'
PY
