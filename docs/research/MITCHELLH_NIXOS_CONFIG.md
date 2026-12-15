# Mitchell Hashimoto’s development setup: what dev-config can borrow

The [Nix snapshot at baee9904][snapshot] shows packages, host roles, and wiring. Mitchell’s interviews and published sessions show how he actually uses agents. Rex product docs show what we can use, not what he personally enables. This is a source comparison; no configurations were activated and no live host settings were inspected.

## What the upstream configuration consists of

The [README][readme] describes macOS for everyday GUI apps and a graphical NixOS VM for most development. The [flake][flake] also builds native macOS configurations and a WSL image. It manages entire machines; Home Manager is the user layer within them.

| Layer | What it owns |
| --- | --- |
| [Flake outputs and pins][flake] | Six named targets: `vm-aarch64` (VMware Fusion), `vm-aarch64-utm`, `wsl`, `macbook-pro-m1`, `mac-studio`, and `mac-mini`. The base is Nixpkgs, Home Manager, and nix-darwin 26.05; selected packages such as `gh`, Claude Code, and Nushell come from unstable, with separate Jujutsu and Zig overlays and a Neovim nightly package. |
| [System constructor][mksystem] | Chooses `nixosSystem` or `darwinSystem`, combines a machine module with OS-specific user settings, and embeds one [shared Home Manager profile][hm]. Home Manager uses the system’s package set, including its overlays. |
| Linux machines | [Shared VM policy][vm] includes EFI, Docker, Tailscale, fonts, GNOME by default, and [i3][i3], [Plasma][plasma], and [GNOME with IBus][ibus] boot specialisations. [VMware][vmware] adds guest tools and a host filesystem mount; [UTM][utm] uses SPICE and software rendering. [WSL][wsl] is a separate, small host definition. |
| Native Macs | [Shared Darwin policy][darwin] handles shell and Nix settings without taking over the Determinate Nix daemon. The [Darwin user layer][user-darwin] enables Homebrew and shared apps; [laptop][mbp] and [Mac mini][mini] modules add desktop apps. The [headless Mac Studio][studio] adds power and remote-login policy and a [second userspace tailnet][tailnet] accessible via its own CLI, not normal host routing. [Nushell login wiring][nu] is separate from the user’s Chezmoi-managed shell config. |
| [User environment][hm] | Common tools, session variables, aliases, and dotfiles. Configures Bash and Fish, Atuin history, direnv, Git, Neovim, and platform-specific terminal and desktop settings. The [NixOS user layer][user-linux] handles the OS account and `nix-ld`. The [Jujutsu TOML][jj] contains personal signing and aliases; the shared profile enables Jujutsu but does not load that TOML through `programs.jujutsu.settings`. [`omp.json`][prompt] is an **Oh My Posh** theme, not the OMP coding agent. |
| [Operations][make] | `make check` evaluates all six outputs explicitly. Other targets switch or test a host, build the WSL installer, publish a VM closure to Cachix, copy a Darwin closure, or bootstrap a VM. |

## Agentic setup: config versus practice

**In `nixos-config`:** The [Home Manager profile][hm] installs Claude Code and Codex except on the Mac Studio, where the comment says to install them by hand so they can self-update. The checked-in [Nushell config][config-nu] wraps `amp` and `codex` with `op run` for process-scoped credential injection. The Mac [login shell module][nu] points Nushell at a Chezmoi-managed directory, so the checked-in file does not prove those aliases are installed on every host. The [tracked tree][snapshot-tree] does not include his agent prompts, MCP configuration, or dispatcher. The shared profile also delegates Neovim setup to `config.lazy`; it is not a complete editor config.

| Public evidence | What Mitchell actually describes |
| --- | --- |
| [Ghostty feature write-up, October 2025][feature] | Amp’s read-only Oracle helped plan one UI slice at a time. Mitchell saved plans for fresh sessions, used a simulation for happy/error/permission states, did manual cleanup and UI verification, and asked for an independent final review. The [actual review thread][amp-review] also shows him stopping an overbroad change. |
| [AI adoption essay][adoption] and [interview, February 2026][pragmatic] | He used Claude Code, Amp, and Codex for different jobs. He described one or two active agents as typical at that point, used parallel trials for uncertain approaches, and used `gh` for report-only issue and PR triage. For longer work, he replaced desktop interruptions with checking in at natural breaks. |
| [Show Me Your Stack, December 2][stack] | End-of-day research and diagrams; human model selection (stronger for research and planning, workhorse for implementation); saved prompts in Apple Notes; separate, PR-sized handoffs; review on phone or desktop via Rex. He showed Claude Code and described Rex on iOS as a daily tool. That is newer workflow evidence than the VM-centric README, but does not establish that he retired the VMs. |
| [Peterman interview, December 14][peterman] | Now describes dozens of concurrent agents on larger work. An orchestrator, usually Claude, creates a numbered plan of reviewable tasks and dispatches separate worktrees across Mac, Linux, Windows, and FreeBSD. It reserves a quiet host for benchmarks. Completed tasks land in an inbox; accepting a task can trigger an independent review before it sends a branch. Some tightly specified work runs end to end. He [reviews low-level libghostty closely][peterman-review] and relies more on behavioral checks for bindings to it. This is a firsthand account of an internal pipeline, not a published config. |
| [Superlogical team practices, November 10][team] | Machine-aided pre-push review, then human and machine review after landing; a release pause window; cross-platform differences surfaced for quick follow-up. Direct-to-main is their small-team policy. The transferable ideas are earlier review, explicit release controls, and cross-platform checks. |

## Adoption in dev-config

The [configuration guide](../CONFIGURATION.md#jj-stack-preparation) covers the managed aliases, stack action, OMP prompts, and scoped pilots. The reasoning below distinguishes adopted mechanisms from further experiments; it does not describe what has been activated on any host.

1. **Add the JJ conveniences and a `Prepare JJ Stack…` action.** Take [the upstream relative timestamps and aliases][jj], using the native command from our [Nixpkgs-pinned JJ 0.47.1][jj-pin] instead of maintaining a duplicate revset for `tug`:
   - `tug`: `jj bookmark advance --to @-`. With no bookmark supplied, [JJ can advance more than one nearest bookmark][advance]. Have the action take the **named task bookmark** instead.
   - `retrunk`: `jj rebase --branch @ --onto 'trunk()'`. The [branch scope][rebase] is deliberate; `trunk()` is local knowledge, so fetching is a separate decision.
   - Use the [existing Rex action module](../../modules/home-manager/programs/rex.nix) and [Worktrees integration](../CONFIGURATION.md#rex-worktrees-configuration). A [Rex picker][rex-ui] can show the worktree and bookmark, then the same action can be called from the palette or CLI. Resolve the session host and pass arguments as argv rather than typing shell text into a focused pane. An opt-in hook can run this with an explicit task context; a check-only variant can report the drift when that context is absent. No push in the stack-preparation action. [Vouch’s preview/write tests][vouch-preview] are a good model for testing both paths.
2. **Use a numbered task plan and a review inbox.** Start with an existing issue or Markdown spec, not another queue database. Each task needs its target workspace, acceptance check, and reviewable change. A worker returns the exact revision, checks it ran, and relevant artifacts; point the independent reviewer at that revision. Use [Rex Worktrees](../CONFIGURATION.md#rex-worktrees-configuration), the existing [OMP workspace rules](../../ai/omp/RULES.md), and [Coordinator](../../ai/omp/plugins.txt). Concurrency follows the independent tasks and available hosts; the useful change is that each result is reviewable without reading the whole session.
3. **Bring the saved prompts and model split into OMP.** [Prompt templates][omp-prompts] fit the Apple Notes pattern: start with a plan-to-task template and a report-only triage template. For an independent answer, use an explicit [read-only scout/reviewer][omp-agents] or [Advisor][omp-advisor]; for diff findings there is already [OMP review][omp-review]. [Prewalk][omp-prewalk] is a built-in planning-to-implementation model switch; it triggers around the first edit, so use a durable spec and a fresh worker when a human needs to accept the plan first. OMP’s built-in [`/handoff`][omp-handoff] compacts in place; it is not the PR-sized task document. Try Amp as a comparison on one identical review or planning task if its result or workflow is better, not as a prerequisite.
4. **Use Rex’s existing status and resume capabilities as the UI for background work.** [OSC 7501][status] distinguishes working, blocked, done, and error and already appears in Rex tabs and the session picker. [The OMP bootstrap tag emits it][omp-status]; verify it before adding another notifier. A named research tab can persist and be checked from mobile, following the [Rex demo][stack-rex] and our [Open Hermes precedent](../../modules/home-manager/programs/rex.nix). [OSC 7577][resume] is separate: it reopens a supported session after a **server** restart under a trust rule; it is not live process checkpointing. [OMP’s bootstrap tag reports resume][omp-resume], but a [later fix][omp-resume-fix] addresses launches with flags, and the [Rex docs][rex-restore] do not list OMP as a built-in rule. Test the actual standalone executable, profile, and launch flags in a disposable session before relying on it. Rex also ships [session-start context hooks for Claude and Codex][rex-agent]; check what is already present before adding custom hooks.
5. **Give agents fast checks at the point of work.** Mitchell asked for [same-prompt, same-model evidence before adding global rules][ghostty-guide-pr]. His [Inspector guide][ghostty-inspector] gives the exact generated header and build flag, and the [current Ghostty guide][ghostty-guide] gives filtered commands. The [branch-review recipe][ghostty-review] is a small read-only Nushell command that takes issue context from `gh`. Use the same split here: brief scope-specific guidance, deterministic checks in scripts, and a separate review step. We already have [Claude lint hooks](../../.claude/settings.json), [Nix pre-commit checks](../../.pre-commit-config.yaml), and [focused Neovim checks](../../nvim/README.md). Add the missing CI check by evaluating `homeConfigurations.<name>.activationPackage.drvPath` for `samuelho`, `rex`, and `work` on changes to their inputs. The [existing Nix workflow](../../.github/workflows/nix-worker.yml) checks `dagu-worker`, not all profiles. For UI work, take the case-study pattern of deterministic state fixtures and drive the real surface; our [terminal-browser package](../../pkgs/README.md) is already available on headless Linux.

## Other tools worth a trial

| Tool or pattern | Concrete use here |
| --- | --- |
| **Atuin** | Mitchell [enables it][hm]. Try local, directory-aware `Ctrl+R` on a personal shell. Atuin also publishes [shell-command history hooks for OMP, Claude, and Codex][atuin-hooks]; that is a feature we could test, not evidence he uses it. Our [pin contains Atuin 18.24.8][atuin-pin], so check its [versioned setup instructions][atuin-version] before following current docs. Use a test profile; keep history sync, output capture, and MCP access separate. [Secret filters][atuin-privacy] are not an audit guarantee. |
| **Nushell** | More than a prompt theme: Ghostty’s [review recipe][ghostty-review] parses `gh` JSON into a report; its [macOS build helper][ghostty-build] isolates `xcodebuild` from Nix compiler/linker variables, and explicitly skips UI tests. [Vouch][vouch] is a real CLI and CI integration implemented in Nu. Try Nu as an on-demand structured-data tool, or a secondary login shell if useful; existing Zsh and `jq` can coexist. |
| **direnv-instant** | Give one busy Rex terminal the [asynchronous hook][instant] while keeping [nix-direnv](../../modules/home-manager/services/direnv.nix). Compare cold entry, first command, cached re-entry, leaving the project, and runs with no supported multiplexer ([sync fallback][instant-sync]). Keep `.envrc` approval explicit: our [flake hook](../../flake.nix) and [noninteractive Zsh code](../../modules/home-manager/programs/zsh.nix) can already approve existing files; [`direnv export` then loads them][export]. Mitchell’s [whitelists][hm] also bypass content approval ([direnv docs][trust]). Fix our approval paths separately from the latency trial. |
| **asciinema** | It is in his [package list][hm]. Use a [local `.cast`][asciinema] for a replayable Rex/OMP TUI walkthrough to attach to the existing review artifact. Record a clean session; don’t upload live terminal output by default. |
| **Shell and terminal ergonomics** | His [Ghostty config][ghostty-linux] gives the VM the Mac’s muscle memory. The [Kitty config][kitty] adds prompt jumping and last-command output; look for the native Rex equivalent before changing emulators. The [Home Manager profile][hm] uses `bat` as a cross-platform man pager; we [already ship `bat`](../../pkgs/default.nix). [Readline][inputrc] completion and [GDB][gdb] display settings are small optional wins; don’t copy GDB’s unrestricted auto-load path. Go tooling, Neovim/Lazy, and clipboard integration overlap with [our editor config](../../nvim/README.md). His Zig overlay makes more sense in a Zig project shell than in every profile. |
| **Mac desktop automation** | The [laptop][mbp] and [mini][mini] install Hammerspoon, Raycast, and Rectangle. [Fish][fish-config] exposes the Hammerspoon CLI; [Home Manager][hm] exports Rectangle’s layout settings for manual import. There are no checked-in Hammerspoon scripts to port. Use the Rex palette for terminal actions, and consider a desktop tool when an action needs to manage native windows outside Rex. |

## Whole-machine options

- The [shared Home Manager base](../../modules/home-manager/profiles/base.nix), [`home.nix`](../../home.nix), [`work.nix`](../../work.nix), and [project dev shells](../../flake.nix) already separate user tools from machine policy. Add nix-darwin narrowly if the Mac mini needs reproducible power or pre-login service settings. An ARM NixOS VM is useful for offline Linux or desktop testing alongside Rex; a [Rosetta builder][rosetta] is useful specifically for local Linux Nix builds and requires a Linux builder to bootstrap.
- Keep native agents [writable](../ARCHITECTURE.md). His Mac Studio exception agrees with us. The `op run` examples are worth borrowing for a new CLI that needs one credential, without replacing the [existing 1Password and headless auth split](../INSTALLATION.md#1password-ssh--commit-signing).
- Use a second [userspace tailnet][tailnet] for simultaneous access to a second network, not as a default. Keep the useful build/test/switch separation from the [Makefile][make]; do not transplant the fixed-disk bootstrap, its SSH trust settings, or the VM’s password SSH and firewall settings.

[snapshot]: https://github.com/mitchellh/nixos-config/commit/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc
[snapshot-tree]: https://api.github.com/repos/mitchellh/nixos-config/git/trees/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc?recursive=1
[readme]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/README.md
[flake]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/flake.nix
[mksystem]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/lib/mksystem.nix
[hm]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/home-manager.nix
[vm]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/vm-shared.nix
[vmware]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/vm-aarch64.nix
[utm]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/vm-aarch64-utm.nix
[wsl]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/wsl.nix
[i3]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/modules/specialization/i3.nix
[plasma]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/modules/specialization/plasma.nix
[ibus]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/modules/specialization/gnome-ibus.nix
[darwin]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/darwin-shared.nix
[user-darwin]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/darwin.nix
[mbp]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/macbook-pro-m1.nix
[mini]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/mac-mini.nix
[studio]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/mac-studio.nix
[tailnet]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/darwin-tailscale-superlogical.nix
[user-linux]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/nixos.nix
[nu]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/machines/darwin-nushell.nix
[jj]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/jujutsu.toml
[prompt]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/omp.json
[make]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/Makefile
[instant]: https://github.com/Mic92/direnv-instant
[instant-sync]: https://github.com/Mic92/direnv-instant/blob/main/tests/no_tmux_runs_synchronously.rs
[trust]: https://direnv.net/man/direnv.toml.1.html#whitelist
[export]: https://direnv.net/man/direnv.1.html#commands
[rebase]: https://docs.jj-vcs.dev/latest/cli-reference/#jj-rebase
[rosetta]: https://github.com/cpick/nix-rosetta-builder
[config-nu]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/config.nu
[fish-config]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/config.fish
[ghostty-linux]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/ghostty.linux
[kitty]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/kitty
[inputrc]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/inputrc
[gdb]: https://github.com/mitchellh/nixos-config/blob/baee99049d86d1b4ceb634b6d26d7c1bd8f4b9dc/users/mitchellh/gdbinit
[feature]: https://mitchellh.com/writing/non-trivial-vibing
[amp-review]: https://ampcode.com/threads/T-e4cc70f0-d222-4c40-a1e7-745025e3dc9c
[adoption]: https://mitchellh.com/writing/my-ai-adoption-journey
[pragmatic]: https://www.youtube.com/watch?v=WjckELpzLOU&t=4753s
[stack]: https://www.youtube.com/watch?v=rF50NzSIpik&t=467s
[stack-rex]: https://www.youtube.com/watch?v=rF50NzSIpik&t=804s
[peterman]: https://www.developing.dev/i/229045451/2406-his-current-ai-workflow
[peterman-review]: https://www.youtube.com/watch?v=qHrXR1KYVjg&t=112s
[team]: https://x.com/mitchellh/status/2120221244478083249
[jj-pin]: https://github.com/NixOS/nixpkgs/blob/0239e8531fa85b5e6c75eb4bac462c20a9aae230/pkgs/by-name/ju/jujutsu/package.nix
[advance]: https://github.com/jj-vcs/jj/blob/v0.47.1/cli/src/commands/bookmark/advance.rs
[rex-ui]: https://www.superlogical.com/rex/docs/customize/custom-ui
[omp-prompts]: https://omp.sh/docs/prompt-templates
[omp-agents]: https://omp.sh/docs/subagents
[omp-advisor]: https://omp.sh/docs/advisor
[omp-review]: https://omp.sh/docs/review
[omp-prewalk]: https://github.com/can1357/oh-my-pi/blob/v19.4.0/docs/prewalk.md
[omp-handoff]: https://github.com/can1357/oh-my-pi/blob/v19.4.0/docs/handoff-generation-pipeline.md
[status]: https://www.superlogical.com/rex/docs/build/program-status
[resume]: https://www.superlogical.com/rex/docs/build/program-resume
[rex-restore]: https://www.superlogical.com/rex/docs/features/session-restore
[rex-agent]: https://www.superlogical.com/rex/docs/automate/agent-skill
[omp-status]: https://github.com/can1357/oh-my-pi/blob/v19.4.0/packages/coding-agent/src/utils/run-status.ts
[omp-resume]: https://github.com/can1357/oh-my-pi/blob/v19.4.0/packages/coding-agent/src/utils/program-resume.ts
[omp-resume-fix]: https://github.com/can1357/oh-my-pi/pull/21787
[ghostty-guide-pr]: https://github.com/ghostty-org/ghostty/pull/8507
[ghostty-guide]: https://github.com/ghostty-org/ghostty/blob/c390e717dcda5a6ea85895c5bb3de9b768de85f2/AGENTS.md
[ghostty-inspector]: https://github.com/ghostty-org/ghostty/blob/ca07f8c3f775fe437d46722db80a755c2b6e6399/src/inspector/AGENTS.md
[ghostty-review]: https://github.com/ghostty-org/ghostty/blob/c390e717dcda5a6ea85895c5bb3de9b768de85f2/.agents/commands/review-branch
[ghostty-build]: https://github.com/ghostty-org/ghostty/blob/c390e717dcda5a6ea85895c5bb3de9b768de85f2/macos/build.nu
[vouch]: https://github.com/mitchellh/vouch/blob/d66fa29a64600490892131ad87597c30c91fcac4/README.md
[vouch-preview]: https://github.com/mitchellh/vouch/blob/d66fa29a64600490892131ad87597c30c91fcac4/tests/cli.nu#L24-L40
[atuin-pin]: https://github.com/NixOS/nixpkgs/blob/0239e8531fa85b5e6c75eb4bac462c20a9aae230/pkgs/by-name/at/atuin/package.nix
[atuin-hooks]: https://docs.atuin.sh/latest/guide/agent-hooks/
[atuin-version]: https://github.com/atuinsh/atuin/blob/v18.24.8/docs/docs/guide/agent-hooks.md
[atuin-privacy]: https://docs.atuin.sh/latest/guide/excluding-commands/
[asciinema]: https://docs.asciinema.org/getting-started/#recording
