# Lossless probes and OMP delegation

## Lossless read-only probes

Use for multi-host read-only inventories. Probes never mutate.

### Script rules

- Bash 3.2 compatible. Prepend the Nix PATH.
- Never glob `~/Library`, `~/Documents`, `~/Desktop` or `~/Downloads`.
- Output: TSV rows, then `@@BEGIN <lines> <cksum>@@`, then `gzip -9 | base64 | tr -d '\n' | fold -w 76`, then `@@END@@`.

### Run and retrieve

```bash
rex -S Mac --timeout 600s -s "DEV CONFIG" run --keep-open --wait --focus=false --json --label probe -- /bin/bash -c '<script>'
rex -S Mac -s "DEV CONFIG" capture -b <id> --unwrap --trim
```

Take `<id>` from the `run --json` output. Without `--keep-open`, a later capture fails with "block target not found".

Decode the base64 payload, gunzip it, and compare the line count and checksum with the BEGIN line. On a mismatch the capture was lossy: rerun the probe rather than trusting partial output. Close the probe block afterwards by exact ID, as SKILL.md describes.

### Skill inventory

- Consolidation candidates are only the authored, managed and dev-config-distributed skills. Never delete harness-native installs.
- The effective OMP view comes from `omp render-system`.

## Delegating OMP sessions through Rex

1. Before launch, record the owning issue, the brief (goal, scope, guardrails, in-flight work) and the exact return channel for the parent. Never find a parent by project, working directory or title.
2. Find the target session with `rex ls`. Launch without stealing focus, using absolute paths. Repo-local skills are invisible outside their repo:

   ```bash
   rex run -s <session> --focus=false --interactive -- omp --cwd <repo> "Work on <ISSUE>. Read the brief:" @<brief-path>
   ```

3. Record every allocated block, including failed launches and probes, with its cleanup owner.
4. Count brief consumption only when transcript or tool activity, or a real result, shows it. A PID, a blank shell or a "Working" line alone is not proof.
5. Steer only the bound block: `rex send -s <session> -b <block> "<message>"`, then `rex send-key -s <session> -b <block> Enter`, then confirm consumption.
6. On completion, preserve the verdict, transcript and receipts. Inspect each owned block with `rex block call process -s <session> -b <block>`. Close with `rex block close -s <session> <exact-owned-blocks>`, then verify they are gone.
7. A handoff to another agent names the owned block IDs, completion conditions, transcript preservation and the cleanup owner.

### Pitfalls

- Credential IDs (rex-native, mac-native) are shared authentication, not an agent.
- A copied session reference proves that the session exists, not that it was meant for you.
- Allocators own workspace cleanup. Spot-check commits, digests and logs before accepting a worker's summary.
- A one-off native launch is not proof that a scheduled cron job runs.
