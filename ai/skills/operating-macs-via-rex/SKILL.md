---
name: operating-macs-via-rex
description: "Operates the MacBook and Mac mini through the Rex CLI: delegates OMP sessions, runs read-only probes with lossless capture, deploys Home Manager to a Mac, checks a Mac that looks offline. Use when work must happen on a Mac or a Mac seems unreachable, not for the Rex pod itself."
---

# Operating Macs via Rex

## Hosts and sessions

- `rex hosts` lists hosts. "Mac" is the MacBook and "Mac Mini" is the Mac mini. Scope commands with `-S "<host>"` and `-s "<session>"`.
- Read `rex <command> --help` before first use. The flags in these references were checked against `--help` only, not live.
- Block IDs: use the ID that `rex run --json` or `rex block ls` reports. If a full `block:<uuid>` is rejected, use the 6-hex short ID that `rex block ls` shows.
- Use `--timeout` for long probes; the default is 10 s.

## Rules for every action

- Record each block you allocate, including failed launches and probes, with its cleanup owner.
- Close only the blocks you created, by exact ID: `rex block close -s <session> <id...>`. Then verify they are gone. Never close by label, age or dead PID.
- Closing a block is not workspace cleanup.
- Use `--focus=false` for background work.

## Choose a procedure

- Read-only inventory or probe with lossless capture, or delegating an OMP session to a Mac: [probes and delegation](references/probes-and-delegation.md).
- Home Manager deploy, or OMP and Hindsight verification: [mac deploy](references/mac-deploy.md). Deploys need explicit user authorization for that host.

## Diagnose a Mac that looks offline

1. Read the Kubernetes egress Service: its tailnet-FQDN annotation, ExternalName and proxy ownership. Never choose a peer by a similar display name.
2. From the proxy, run a bounded `tailscale status --json`. Note BackendState, Health, peer ID, DNSName, IP, Online and the timestamp.
3. Compare with strict-host-key SSH from the caller. `Active:false`, zero counters or an unsupported ping do not override a successful SSH.
4. After a successful SSH, compare the Mac's Tailscale Self ID and IP with the proxy target. Do not print unrelated peers, credentials or private host configuration.
5. For a historical timeout, read only the relevant proxy log interval and `pmset -g log` on the Mac, converting timezones. `Clamshell Sleep` plus a matching peer failure supports historical sleep. A route timeout alone does not prove power-off.
6. Report current and historical results separately. Do not restart Tailscale, change routing or trust, or resume a deployment just to investigate.
