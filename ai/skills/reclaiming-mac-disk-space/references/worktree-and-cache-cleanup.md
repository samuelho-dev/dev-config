# Worktree and cache cleanup

1. Roots: `~/.omp/wt`, `~/.codex/worktrees`, `~/Projects/*.worktrees`. `du -xsk` is allocated space, not reclaimable bytes. Never sum nested categories.
2. Each workspace needs a recorded cleanup owner and permitted mutations. One writer per workspace; one integration owner for shared VCS metadata.
3. Reconcile VCS registration, retained branches or bookmarks, staged, unstaged and untracked changes, and owner or retention records. Age, a dead PID, a finished task or a closed tab is not release.
4. Check the own-user cwd and all open file paths with native `lsof`. Protect active source-capture Node and Chrome trees and shared symlink targets.
5. Disposable only in inactive, retained checkouts: native `node_modules`, ignored task caches, `.terraform/providers`. Verify real paths, containment, manifests or lockfiles, and that nothing consumes them. Never dereference shared dependency symlinks. A reused stripped checkout needs reinstall or init.
6. Never remove `.direnv` or `.terraform` wholesale. Keep `.terraform/terraform.tfstate`, modules, `.terraform.lock.hcl`, DNS proof and private recovery data.
7. For jj, read with `--ignore-working-copy`. Guard each deletion against intervening state changes; on a cursor move or another writer, suspend that path and reconcile. Never force or rewind, and never delete branch refs to reclaim space.
