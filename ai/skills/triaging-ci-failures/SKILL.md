---
name: triaging-ci-failures
description: Classifies red or stuck CI checks as flake, regression, dead runner or GitHub degradation and gives each check one disposition. Use when a PR's checks fail, hang or never start. Not for fixing the runner fleet itself.
---

# Triaging CI failures

## Gather evidence from origin/main

1. Refresh with `git fetch -q origin refs/heads/main:refs/remotes/origin/main` and read code with `git show origin/main:<path>`. A stale checkout shows fixed bugs as present.
2. Count runs, do not sample: `gh run list --workflow <file> --repo O/R --limit 80 --json databaseId,headBranch,event,status,conclusion,createdAt,headSha,attempt`.
3. List failed jobs and steps: `gh run view <id> --repo O/R --json jobs --jq '.jobs[] | select(.conclusion=="failure") | {name, databaseId, steps:[.steps[]|select(.conclusion=="failure")|.name]}'`, then `gh run view --repo O/R --job <jobId> --log-failed`.

## Classify

- Same assertion every run, never passing on rerun: deterministic regression.
- Passes on rerun at the same SHA: nondeterminism. Attribute to test, application, dependency or environment first.
- Every spec passed but the shard exited non-zero: worker or lifecycle failure. Passing assertions do not exonerate code.
- Empty `--log-failed` with `cancelled`: cause unproven. Check fail-fast, concurrency and cancellation events.
- Fails on one lane only: diff the lanes' env blocks and fixtures; ambient-env coupling never passes on rerun.
- Count per test identity across distinct runs, not per job name. Record whether a same-SHA rerun passed.
- Job reads `failure` while a step is `in_progress`: see [filing and job-died](references/filing-and-job-died.md).

## Before filing or changing a test

- Already fixed: a later commit on the spec postdates the newest failure, and main has later green runs (`git log --oneline -3 origin/main -- <spec>`, `gh run list --workflow <file> --branch main --limit 5`).
- Gates something: a vendor suite excluded by tag may be a provider's only coverage. Required real-vendor contract gates stay.

## Dispositions (one per check)

- Delete: only after approval and a coverage review.
- Rewrite: probabilistic thresholds, fixed `sleep()` standing in for synchronization, host CPU or heap budgets, real subprocess spawns, unreset module state, host-tool coupling (git config, jq, locale).
- Isolate: fixed ports, one DB shared across shards, stale ready-file handshakes on reusable runners, fixtures keyed on a repeating index.
- Keep, and say so: deterministic specs (loopback servers on port 0, mocked `ECONNREFUSED` negative paths, clock-driven retry specs).
- Vendor transport: retry transient connection and 5xx errors with bounded backoff; honour retry-after or reset on 403 and 429. Never retry authorization or validation defects. An exhausted budget is "vendor transport, not a contract violation".

Reruns, empty commits, probes and workflow dispatches need explicit authorization. Degradation and deploy recovery: [degradation](references/degradation.md). Filing format: "Filing flake and disposition work" in [filing and job-died](references/filing-and-job-died.md).
