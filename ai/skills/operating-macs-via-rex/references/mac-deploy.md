# Home Manager deploy and verification on a Mac

A switch mutates the host. Run it only with the user's explicit authorization for that host.

## Probe a host

```bash
rex -S "Mac Mini" -s "DEV CONFIG" run --keep-open --wait --label probe -- /bin/bash -c 'cmd'
rex -S "Mac Mini" -s "DEV CONFIG" block ls
rex -S "Mac Mini" -s "DEV CONFIG" capture -b <id>
```

Use the block ID as reported (see the block-ID rule in SKILL.md).

## Environment

Set the remote PATH first. Without it, commands fail with exit 127 and `nix: command not found`:

```bash
export PATH="$HOME/.local/bin:/nix/var/nix/profiles/default/bin:/usr/bin:/bin"
```

Flake attributes: `.#samuelho` for personal Macs (the Mac mini uses it too), `.#rex` for the Linux pod, `.#work` for the work laptop.

## Switch

Switch from a clean checkout of the exact commit you mean to deploy. If `~/Projects/dev-config` is dirty or on another branch, use a detached worktree of `origin/main` instead of pulling into it.

```bash
cd "$HOME/Projects/dev-config" && git fetch -q origin
git worktree add --detach "$HOME/Projects/dev-config.worktrees/deploy" origin/main
cd "$HOME/Projects/dev-config.worktrees/deploy"
nix run .#home-manager -- switch --flake path:.#samuelho
```

Run it unpiped and check the exit status; a switch takes about 2 minutes. Remove the deploy worktree afterwards.

## Verify OMP

```bash
O="$HOME/.local/bin/omp"
env -u HINDSIGHT_API_URL "$O" config get memory.backend   # expect: hindsight
"$O" config get hindsight.apiUrl                            # must not be localhost:8888
grep -c apiToken "$HOME/.omp/agent/config.yml"              # expect: 0
```

The Hindsight token lives in `~/.config/sops-nix/load-env.sh` (mode 0600), not in OMP config. Do not write test memories to prove the write path unless the user asks; if you do, remove only the memories you created.
