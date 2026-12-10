---
name: delivering-pull-requests
description: "Delivers GitHub pull requests and native PR stacks: registers and rebases stacks, merges only on an exact-head green run, reviews a stack, recovers truncated diffs and deletes merged branches. Use when opening, stacking, merging or cleaning up PRs."
---

# Delivering pull requests

## Authorization

- Merging, force-pushing, deleting branches, restructuring stacks and publishing each need the user's explicit approval for that exact scope. A merged PR does not authorize deleting its branch.
- Reading state, stack membership, diffs and runs needs no approval.

## Procedure

1. Read state from the forge, not the local checkout: `gh pr view <n> --repo O/R --json state,mergedAt,mergeCommit,baseRefName,headRefOid`.
2. Stacks: a base-branch chain is not a native stack. Verify with GraphQL `pullRequest { stack { number size baseRefName } stackEntry { position } }`. `null` in both fields means ordinary chained PRs. Adopt, append, refresh and merge per [native stacks](references/stacks-and-merge.md).
3. Single PR: merge only when every required check is present and passed on the head you verified. A missing required check is pending. Pin the merge with `--match-head-commit "$head"`.
4. Exact-green watcher: follow the "Exact-green merge watch" section of [stacks and merge](references/stacks-and-merge.md).
5. Stack review or truncated-diff recovery: follow "Two-axis stack review" and "Recover an omitted or truncated diff body" in [review, recovery and cleanup](references/review-recovery-cleanup.md).
6. Stacks that change schema: follow "Attributing schema changes across a stack" in the same reference.
7. Remote branch cleanup: follow "Remote branch cleanup" in the same reference.

## Pitfalls

- `gh pr merge` refuses stacked PRs, and auto-merge is unsupported for them.
- After a bottom merge, GitHub rebases the remaining layers into new unsigned commits and restarts CI. Re-read each head before the next merge.
- Merged or queued PRs cannot be unstacked. Do not prune Renovate-owned branches as cleanup.
- A `TLS handshake timeout` or `Base branch was modified` message can accompany either outcome. Re-read state, and retry only if the PR is still OPEN.
- Verify each delivered head with `git merge-base --is-ancestor <head> origin/main` and the PR state MERGED. Squash merges fail the ancestry check, so read the merge commit as well.
