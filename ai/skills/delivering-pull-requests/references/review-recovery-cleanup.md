# Stack review, recovery and cleanup

## Stack review, diff recovery and oversized PRs

### Two-axis stack review

1. Resolve the stack: `gh api repos/O/R/stacks/<N> -H 'X-GitHub-Api-Version: 2026-03-10' --jq '.pull_requests[]'`. `pr://` URLs do not resolve stacks.
2. Pin the fixed point: `git merge-base origin/main <top-head>`. Review immutable SHAs only.
3. Separate hand-written diff from generated bulk with `git diff --numstat`. Skip generated trees such as Prisma `generated/**`, and say so in the report.
4. Fan out by locality: 3 groups × 2 axes (Standards and Spec), using the native delegation tool only. Give the Spec axis the acceptance criteria.
5. Verify every subagent finding before reporting it. Cache each diff with `gh pr diff <n>`, and grep added lines only (a `-` line is a removal). Known false positives: a catch handler that narrows the error; an error type not declared (check the contract's error union first); "missing frontmatter" (read the file).
6. Report `## Standards` and `## Spec` separately, with a refuted-claims list and a `## CI` section. Mass E2E timeouts sharing one symptom are not proven infrastructure causes. Inspect same-SHA reruns.

### Recover an omitted or truncated diff body

1. Keep the supplied pinned diff URL as the assignment and citation. Record which bodies are unavailable and which are only truncated. Do not substitute a local checkout.
2. Establish an immutable revision, preferably a known snapshot SHA. Using a parent or later revision as supplemental context requires proof that the paths were unchanged; label it supplemental. Commit timestamps prove nothing.
3. Read with `xd://github` `file_read` (repo, SHA in `branch`, exact path). Check `details.meta.truncation` before treating `text` as source. Never write omission markers into payloads. Recover complete bytes through `artifactId` or exact `:N-M:raw` ranges, and require the UTF-8 byte count to equal `totalBytes`.
4. The Contents API refuses files over 1 MiB. Fallback: `gh api -H 'Accept: application/vnd.github.raw+json' 'repos/O/R/contents/<path>?ref=<sha>'`. Verify the length and the Git blob SHA1 over `b'blob ' + len + b'\0' + content`.
5. For a small binary `.tgz`, decode the Contents base64, gunzip in memory and enumerate tar headers. Never extract over repo files or execute them.
6. Before publishing, reject omission markers and verify the full body or blob identity. A hash of a truncated payload proves identity, not completeness. Apply surgical changes to the complete source.

### Oversized PR (HTTP 406)

- A 406 on the PR diff is a transport size limit, not a CI or code failure. Do not retry the rejected endpoint.
- Read metadata without the patch: `gh pr view <N> --repo O/R --json changedFiles,additions,deletions,headRefOid,headRefName,baseRefName`.
- Fetch without switching branches: `git fetch origin <base> pull/<N>/head:refs/remotes/origin/pr-<N>`.
- Review locally with `tuicr -r 'origin/<base>...origin/pr-<N>'`. Check `tuicr --help` and `tuicr pr --help` first; `tuicr` is not on the local PATH here, so these flags are unverified.
- Confirm the inventory with `git diff --shortstat origin/<base>...origin/pr-<N>` against the metadata.
- Limits: local review has no PR-mode comment publishing or forge context. Do not split the PR, alter its source, or modify tooling to bypass the limit.

## Attributing schema changes across a stack

Read-only inventory. Do not apply migrations, generate artifacts, reset databases or launch gates.

1. Read current PR heads and immediate bases from the forge. Resolve the chain to its root. Do not infer membership from titles.
2. Refresh the default branch without touching checkouts: `git fetch -q origin refs/heads/<default>:refs/remotes/origin/<default>`. Record the immutable default and head SHAs and their merge base.
3. Compare the merge base with the stack tip. Check default-branch schema changes since that merge base separately, so upstream work is not reported as a stack deletion. Exclude unpublished work unless asked.
4. Compare each published head with its immediate predecessor. The first PR uses its actual comparison base. Inspect the persisted contract and migration paths for each leg.
5. Attribute a table or column introduction to the first adjacent-head delta that contains it. A later edit to a migration does not own everything in it: identify later guard or constraint changes separately. Generated contract snapshots are artifacts, not migrations.
6. Inventory the final tables, columns, nullability, enums, uniqueness, FK delete behaviour, checks, indexes and RLS. Then read the authored operations, including raw SQL: destructive drops versus renames, backfills, prechecks, triggers and functions. Never infer data preservation from an archive-like filename.
7. Report: lead with the domain change and its owning PRs. Separate persistent SQL changes from Effect/TypeScript schemas and JSON validation. Call out destructive fields and data blockers. Distinguish migration presence from deployment proof. Date any observed database counts.

## Remote branch cleanup

Deleting remote branches, force-pushing and removing worktrees are mutations. Run each step only after the user has approved the named branches. Completed work is not permission. Closing issues also needs approval.

### Inventory

- Local: `git worktree list`, `jj workspace list`, `git status`, local branches.
- Remote: `git ls-remote --heads origin` (full output, never truncated with `head`), `gh pr list --repo O/R --state open`, and protected branches.
- Always keep `main`, `deploy/*`, open PR heads, and anything outside the approval.
- A repository with `delete_branch_on_merge=true` should only keep branches from closed-unmerged PRs, or maintenance and Renovate branches without PRs.

### Classify with evidence

- Issue status is not evidence; "In Progress" is often stale.
- A branch is superseded when its work landed through a merged PR, or a cutover replaced the approach. Check `git cherry origin/main <tip>` for patch-equivalent commits, and check commit dates and last update.
- Present genuinely unlanded work to the user to keep or delete.

### Back up first

1. One fetch: `git fetch origin '+refs/heads/*:refs/backup/<label>/remote/*'`. Never assemble per-branch SHAs in `cmd || fallback` loops; a fallback once recorded one wrong SHA for every branch.
2. Assert that each `ls-remote` SHA equals its backup ref.
3. jj workspaces: run `jj st` in each, then `git update-ref refs/backup/<label>/<ws> $(jj log -r '<ws>@' --no-graph -T commit_id)`.
4. Dirty git worktrees: `git stash push -u`, then back up the stash commit.
5. `git bundle create <file> $(git for-each-ref --format='%(refname)' refs/backup/<label>) --not origin/main`, then `git bundle verify -q`. Assert that each tip is a bundle head or an ancestor of main. Save a branch-to-SHA tips list beside the bundle.
6. Record ownership, approval, the keep/delete rule, tips and backup location in the durable task record.

### Delete

- Use one atomic push: `git push --atomic origin` with `--force-with-lease=refs/heads/<BRANCH>:<SHA>` and `:refs/heads/<BRANCH>` for each branch. The SHA comes from the verified backup or `ls-remote`.
- Hard-refuse `main`, `deploy/*` and open PR heads inside the loop. A moved tip or wrong SHA aborts the whole push.
- Local removal: jj with `jj workspace forget`, then remove the directory. git with `git worktree remove`, `git branch -D` only for approved branches, then `git worktree prune`.
- Verify with `git fetch --prune` and `ls-remote`: targets gone, kept refs intact. In jj repositories run `jj git fetch`.
- After the bundle verifies, remove the duplicate local backup refs. Leave tags untouched.

### Restore one branch

```bash
git fetch <bundle> refs/backup/<label>/remote/<branch>:refs/heads/<branch> && git push origin <branch>
```
