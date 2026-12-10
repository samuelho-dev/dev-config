# Native stacks and exact-green merge

## Native PR stacks

Commands for GitHub native stacks. Stack endpoints take `X-GitHub-Api-Version: 2026-03-10`. Stacks cover same-repository PRs only.

### Membership

- GraphQL: `pullRequest { stack { number size baseRefName } stackEntry { position } }`.
- REST: `gh api repos/O/R/stacks/<N> -H 'X-GitHub-Api-Version: 2026-03-10'`.

### Adopt existing PRs

Adopt bottom to top. Each PR's base ref must equal the previous PR's head ref. On failure, read the 422 body; it names the mismatch.

```bash
gh api --method POST repos/O/R/stacks \
  -H 'X-GitHub-Api-Version: 2026-03-10' \
  -F 'pull_requests[]=<bottom>' -F 'pull_requests[]=<top>'
```

### Linearity

```bash
gh api repos/O/R/compare/main...<bottom-head> --jq '{status,ahead_by,behind_by}'
```

`behind_by > 0` means the bottom is behind main; rebase before merging. The website or server-side Rebase stack creates unsigned commits, so use it only where signatures are not required. There is no REST rebase endpoint.

### Local rewrite (requires approval)

- Work in a clean, isolated worktree with local signing. Keep every old head as a backup ref first.
- Rebase the top layer onto the new bottom: `git rebase --onto <bottom-branch> <OLD-bottom-head> <top-branch>`. Plain `git rebase <bottom>` duplicates commits.
- Push each branch with `git push --force-with-lease=refs/heads/<branch>:<OLD-head> origin <branch>`. `gh stack push` is per-branch and not atomic.
- `gh stack rebase` works in such a worktree.

### Merge

Merge bottom-up, pinning each head:

```bash
gh api --method PUT repos/O/R/pulls/<PR>/merge-async \
  -H 'X-GitHub-Api-Version: 2026-03-10' \
  -f sha=<head> -f merge_method=merge -f merge_action=direct_merge
```

- `202` with `pending` means queued. `409` means one is already enqueued for that PR.
- Poll `repos/O/R/pulls/<PR>/merge-async/<uuid>`.
- `gh pr merge` refuses stacked PRs, so use this endpoint.
- The endpoint's behaviour for lower layers is unverified here. Confirm each PR's state after its step.

### Verify

```bash
gh pr view <n> --repo O/R --json state,mergedAt,mergeCommit,baseRefName
git merge-base --is-ancestor <head> origin/main
```

Every included PR must be MERGED.

### Traps

- Cancelled runs keep CANCELLED entries on the same SHA. Group checks by name and take SUCCESS from the newest run.
- After a bottom merge, compare the rebased head's `commit.tree.sha` with the CI-qualified head. Tree equality is evidence; merging on it is the owner's policy decision.

## Exact-green merge watch

Use for one PR, or an ordered set of PRs, in one repository. Keep the watcher script in a durable location: `/tmp` is wiped, and background watchers die with the session.

### Watch loop

1. Capture the head: `head=$(gh pr view N --repo O/R --json headRefOid --jq .headRefOid)`.
2. Wait up to 60 s for checks to register.
3. Each poll, list the checks with `gh pr checks N --repo O/R`. A failure stops the watcher and reports; never merge past a failure. A cancelled check is reported loudly and never resolves alone: re-run only that cancelled run.
4. Stop waiting when every check is pass or skipping and every required check exists. A moved head aborts the watch.
5. Merge with the head pinned, using the repository's merge method:
   - dev-config (merge commits): `gh pr merge N -R O/R --merge --match-head-commit "$head"`
   - ai-dev-env (squash): `gh pr merge N -R samuelho-dev/ai-dev-env --squash --match-head-commit "$head" --subject "<title> (#N)"`
   - CTK (merge commits): `gh pr merge N -R O/R --merge --match-head-commit "$head"`
6. A `TLS handshake timeout` or `Base branch was modified` message can accompany either outcome. Re-read state, and retry only if the PR is still OPEN.
7. Verify with the two commands in [Verify](#verify).

### Lifecycle

- Run the watcher with no deadline (`timeout: 0`). CTK CI can exceed an hour under saturated runners.
- One watcher may merge several PRs in order. A red PR stops the loop; put it last or give it its own watcher.

### Repository gates

- dev-config: `.github/workflows/nix-worker.yml` runs on pull requests only when `flake.nix`, `flake.lock` or the workflow changes, and only for same-repository PRs. CodeRabbit and GitGuardian also report. Do not treat dev-config as having no PR CI.
- ai-dev-env: required check names come from its branch protection settings. They are not verified here.
- CTK (unverified here; read its branch protection and workflows): never merge while a production release is pending. Prod `workflow_dispatch` and main-push CD share the `CD-prod` concurrency group. Block only on dispatched CD runs: `gh run list --workflow cd.yaml --event workflow_dispatch --status queued`, then `--status in_progress`. Main-push CD runs do not block, and treating them as blockers stalls merges for 40+ minutes.

### If a PR merged without green CI

1. Check githubstatus for a Pull Requests or Actions incident.
2. Qualify the merged commit: `gh workflow run ci.yml --ref main` (CTK workflow_dispatch support is unverified here).
3. Revert through its own PR if qualification fails. Record the incident on the owning issue.
