---
name: operating-macs-via-rex
description: "Host names, paths and traps for working on the owner's other machines through Rex: the Mac mini, the MacBook and the Homelab pod. Use when a command, a Home Manager deploy or an agent session must run on another machine, or a Mac looks offline."
---

# Operating the owner's machines through Rex

The `rex` skill explains the CLI. This page holds only what is specific to these machines.

| Host (`rex hosts`) | dev-config checkout | Flake attribute |
|---|---|---|
| Mac (the MacBook, as other machines see it) | `~/Projects/dev-config` | `.#samuelho` |
| Mac Mini | `~/Projects/dev-config` | `.#samuelho` |
| Homelab | `/home/admin/workspace/dev-config` | `.#rex` |

The work laptop (`.#work`) is not reachable through Rex.

## Running a command

```sh
rex -S "Mac Mini" --timeout 600s run -s "DEV CONFIG" --keep-open --wait --focus=false --json --label probe -- /bin/bash -c '<command>'
rex -S "Mac Mini" capture -s "DEV CONFIG" -b <id> --unwrap --trim
```

- Without `--keep-open` the output is gone before you can capture it. The default timeout is 10 seconds, and a timed-out `--wait` leaves the command running.
- Set `PATH` first (`$HOME/.local/bin:/nix/var/nix/profiles/default/bin:/usr/bin:/bin`), or `nix` is not found.
- The remote side gets no stdin. Send a script as `bash -c "echo <base64> | base64 -d | bash"`.
- Never put a token on a `rex run` command line, where the terminal records it. Use the host's own `gh auth token`.
- Capture can lose long lines. For data you rely on, print a line count and checksum and compare them.
- Close only the blocks you opened, by exact ID.

## Deploying dev-config

Needs the user's authorization for that host. Deploy a clean commit from a detached worktree of `origin/main`, not from a dirty checkout:

- Mac: `nix run .#home-manager -- switch --flake path:.#samuelho`
- Homelab: `setsid -w home-manager switch -b hm-bak --flake .#rex < /dev/null`

Don't pipe the switch: a closed pipe can stop activation halfway. Check its exit status, then that `readlink ~/.zshenv` points into the new generation.

On Homelab, `~/store` is `/nix/store`. Its `*-source` folders look like checkouts; never touch them.

## A Mac that looks offline

Try SSH before trusting a status. A successful SSH beats Tailscale's `Active: false`. For a past timeout, look for `Clamshell Sleep` in `pmset -g log` on the Mac. Don't restart Tailscale to investigate.
