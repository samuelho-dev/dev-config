# Filing and job-died classification

## Filing flake and disposition work

- Parent ticket: an evidence table with one row per test: `file:line`, name, lane, mechanism, evidence, frequency across distinct runs, disposition and hermetic technique.
- Children grouped by disposition (delete, rewrite, isolate). Each child names its `file:line`, mechanism, run ID and hermetic replacement.
- Put deletions, rewrites and lane configuration in separate changes so each can be reverted alone.
- Add a do-not-touch list of deterministic-looking specs, so no one "fixes" them.
- Ambient-env fix: a spec that reads ambient config passes in the PR lane and fails in the push lane, where real secrets are injected. Mock the env module and assert a pinned value instead of reading injected secrets.

## Job died versus test failed

- Read step states, not the job conclusion:
  `gh api repos/O/R/actions/jobs/<jobId> -q '.steps[] | "\(.number) \(.name): \(.status) \(.conclusion)"'`.
  A step with `failure` is a real failure. A step still `in_progress` while the job reads `failure`, with later steps `pending`, is inconsistent runner reporting. Runner loss stays a hypothesis until proven.
- `gh api .../logs` returning `<Error><Code>BlobNotFound</Code>` means the blob is absent at that location. Upload loss, retention and a wrong URL are all candidates. Correlate runner or service evidence before blaming loss.
- Gather evidence from existing runner or pod records first. Ephemeral pods vanish when the job ends, so sample during the run.
- CPU near its limit shows utilization, not cause. Require cgroup throttling counters, node pressure and comparable traces.
- Network theories: `connect: connection refused` is a refused socket, not a 429. A rate limit arrives as HTTP 429 with a `toomanyrequests` body. An earlier success in the same step narrows the failing endpoint but does not exclude an intermittent fault. One occurrence justifies a bounded retry, not a mirror, cache or credential change.
- Base rate: `gh run list --repo O/R --limit 40 --json databaseId,conclusion,workflowName,createdAt`, filtered to failures.
- A force-push does not inherently cancel a run. Inspect `concurrency` and `cancel-in-progress`. Record the failing head SHA even when it is old, because interrupted deploy effects may still matter.
- Reruns (`gh run rerun <runId> --failed`) need explicit authorization.
