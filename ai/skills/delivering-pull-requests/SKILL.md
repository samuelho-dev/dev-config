---
name: delivering-pull-requests
description: "Traps with GitHub native PR stacks and merging on an exact green head: what gh gets wrong, what one stack merge includes, which checks to trust. Use when creating or merging stacked pull requests, or merging any pull request once it is green."
---

# Delivering pull requests

Merging, force-pushing, restructuring a stack and deleting a remote branch each need the user's approval for that exact scope.

## Native stacks

GitHub's docs own the API: [endpoints](https://docs.github.com/en/rest/pulls/stacks), [merging](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/merging-stacked-pull-requests), [merge-async](https://github.com/github/gh-stack/blob/main/docs/src/content/docs/reference/merge-api.md). What agents get wrong:

- Pull requests chained by base branch are not a stack. Check with GraphQL `pullRequest { stack { number size } stackEntry { position } }`; `null` means not registered.
- A stack's number is not a pull request number: `gh pr view <stack>` answers "Could not resolve to a PullRequest".
- Send `X-GitHub-Api-Version: 2026-03-10`. Create with the numbers from bottom to top:
  ```sh
  gh api --method POST repos/O/R/stacks -H 'X-GitHub-Api-Version: 2026-03-10' -F 'pull_requests[]=<bottom>' -F 'pull_requests[]=<next>'
  ```
- `gh pr merge` refuses a stacked pull request, even the bottom one. Use `merge-async`, which **merges every pull request below the one you name**. For one merge at a time, name the lowest open one:
  ```sh
  gh api --method PUT repos/O/R/pulls/<n>/merge-async -H 'X-GitHub-Api-Version: 2026-03-10' \
    -f sha=<head> -f merge_method=merge -f merge_action=direct_merge
  ```
- `pending` is not merged. Poll `merge-async/<uuid>`: the reason for a failure appears only there, while the pull request just stays open.
- After each merge GitHub rebases the next pull request, so its head changes and CI starts again. Re-read the head before merging it.
- Rebasing a layer by hand needs `git rebase --onto <new bottom> <old bottom head> <branch>`. A plain rebase duplicates the lower commits.

## Merging on green

- Pin the head you checked: `--match-head-commit <sha>`, or `sha` in `merge-async`.
- A required check that is missing is pending, not passed. Cancelled runs keep their entries on the same commit, so take each check from its newest run.
- `TLS handshake timeout` and `Base branch was modified` can follow a merge that worked. Re-read the state before retrying.
- Merge method: dev-config and Creativetoolkits use merge commits; ai-dev-env squashes.
