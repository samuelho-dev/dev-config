# GitHub degradation and deploy recovery

Reruns, empty commits, probes and workflow dispatches need explicit authorization.

## Diagnose

- `gh api rate_limit` shows primary budgets only. Secondary limits return 403 or 429 with retry or reset headers. A 503 suggests degradation but does not exclude throttling, so back off.
- When the jobs endpoint is down, run-level status may still work: `gh run view <id> --json status,conclusion`. `--json jobs` and `gh run view <id>` both call the jobs endpoint and fail together.
- To read a failure with the jobs endpoint down, go in order: `gh api repos/O/R/actions/runs/<id>/jobs?per_page=100` (retry with backoff); `gh api repos/O/R/commits/<sha>/check-suites`; `gh run view --job <id> --log-failed` or `gh api repos/O/R/actions/jobs/<id>/logs`.
- Runner fleet: `gh api repos/O/R/actions/runners --jq '.total_count, ([.runners[]|select(.status=="online")]|length)'`. A changing online count is a fleet clue, not proof that a job was cancelled. Correlate the assigned runner or pod, events and timing.
- githubstatus.com can be green while one repository's Actions backend is degraded. Trust your own probes.
- Production: `curl -sS -o /dev/null -w '%{http_code}' --max-time 15 https://<host>/<route>`. HTTP 200 shows availability only, not the release, image digest or a completed CD. Use the release's deployment receipt for delivery proof.

## Recover

- Do not blindly rerun during a flap; it burns cycles. Autoscaled ephemeral runners removed under `minRunners: 0` are not failures.
- Gate retries on recovery across several consecutive checks (at least 4, about 70 s apart). If the host stays unstable, escalate with node evidence.
- Re-resolve current `main` and the concurrency group before retrying. With `cancel-in-progress: true`, rerunning a superseded run can cancel newer qualification.
- `pull_request` reruns reuse the frozen event payload. To mint a fresh `synchronize` event, push an empty commit (`git commit --allow-empty`).
- A push cancels running jobs only when an applicable concurrency group sets `cancel-in-progress: true`, or another actor cancels. A cancellation mid-schema may leave effects: read the deployment receipt before any rerun.

## Watch

```bash
for i in $(seq 1 40); do
  gh run view "$RUN" --json status,conclusion
  curl -sS -o /dev/null -w '%{http_code}\n' --max-time 15 "https://<host>/<route>"
  gh api repos/O/R/actions/runners --jq '[.runners[]|select(.status=="online")]|length'
  sleep 75
done
```

Stop the loop when the run status is `completed`. A long CD (about 25 to 40 minutes) runs as bounded background observation, not in the foreground.
