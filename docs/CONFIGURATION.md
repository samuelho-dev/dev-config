# Configuration Guide

How to customize and extend your dev-config setup. Dotfiles in `nvim/`,
`zsh/`, `yazi/` are version-controlled and symlinked by Home Manager —
edit them directly and reload the app (no rebuild needed). The `ghostty/`
config is opt-in (`dev-config.ghostty.enable`, default false). Shared system commands
come from `pkgs/default.nix` and are enumerated for checks in
`pkgs/tool-checks.json`; profile-selected writable native coding CLIs come from
`ai/bootstrap.sh`, not Nix packages. `pkgs/Brewfile` holds opt-in Mac host extras
only. Existing `helm@3` may remain installed but is not the fresh-host Helm pin;
held third-party taps/casks require an explicit source-trust decision.

## Machine-Specific Configuration

### `~/.zshrc.local` — Personal, Untracked Config

`~/.zshrc.local` (gitignored) holds machine-specific shell settings that should not be
committed.

```bash
# PATH additions
export PATH="$HOME/custom-bin:$PATH"

# Machine-specific aliases
alias staging="ssh user@staging.example.com"

# Non-secret env vars
export DATABASE_URL="postgresql://localhost:5432/mydb"

# Conda/pyenv init blocks, etc.
```

**Why:** not tracked in Git, machine-local, survives updates to the shared `.zshrc`.

### Secrets / API Keys (1Password)

Do **not** put real secrets in `.zshrc.local`. AI service keys are 1Password-first:
Home Manager retrieves them from the `Dev` vault during activation and writes
mode-0600 `~/.config/sops-nix/load-env.sh` on disk. Shells source that file
without querying 1Password (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`,
`GOOGLE_AI_API_KEY`, `LITELLM_MASTER_KEY` (admin only), `LITELLM_API_KEY`
(application client), `OPENROUTER_API_KEY`). See the root
`CLAUDE.md` "Secrets Management" section and `docs/nix/07-litellm-proxy-setup.md`.

### Native tools, versions and skills

Enabled Home Manager profile options for OMP, Pi, Claude, OpenCode, Codex,
Vercel and opt-in Rex Worktrees generate `~/.config/dev-config/native-tools`.
Run from the repo:

```bash
bash ai/bootstrap.sh install  # missing enabled CLIs only
bash ai/bootstrap.sh check    # executable availability; not authentication
bash ai/bootstrap.sh update   # deliberate native CLI upgrades
```

Pass tool names to target only those tools (for example,
`bash ai/bootstrap.sh check omp`). Without a manifest all six are selected.
Native CLIs are writable under `~/.local`. Stock macOS Bash
works. Home Manager installs missing selected CLIs and reconciles skill links,
without upgrading working CLIs or plugin packages on startup.
`ai/sync-skills.sh` links each global skill into `~/.agents/skills` and
`~/.claude/skills` (`code-review` is skipped there so Claude Code keeps its
bundled `/code-review`). It never replaces physical directories, edited skills or
unmanaged links, advances only owned links still pointing to their recorded
previous source, and removes owned links for retired skills or folders.

`flake.lock` locks Nix input revisions, not direct native CLI versions or
MCP stdio packages. Explicitly update native CLIs via `ai/bootstrap.sh update`,
plugin sources via their own updater, and system packages via a reviewed
flake/input update; no universal automatic-latest guarantee. Availability from
`check` is not provider sign-in or project authorization.

### Shared jj and OMP workspace guidance

The shared Nix `core` package set includes `jj` on Darwin and Linux; the
current pinned nixpkgs resolves `jj 0.42.0`. This provisions a command, not
a repository conversion, author/signing configuration, or Home Manager
activation. Respect each project's VCS policy.

When `dev-config.omp.enable` is selected, Home Manager links the tracked
`ai/omp/RULES.md` to `~/.omp/agent/RULES.md` for OMP's default user profile.
Standalone and composed imports use the same source. Disabled OMP does not
project this file; custom OMP profile directories must opt in separately.
The rules direct agents to record ownership in existing task/session records,
isolate writers, preserve work before releasing workspaces, and distinguish
completion from release and cleanup. They are instructions, not automatic
workspace cleanup, a new registry, or native jj access control. No Rex or
other agent runtime configuration is changed.

### Rex homelab access (separate identity)

The headless Home Manager output is `homeConfigurations.rex` (the shared
`home.nix` with Linux overrides via `stdenv.hostPlatform`);
the runtime selects `#rex` at startup. It retains the existing native tools
and rewrites both `git@github.com:` and `ssh://git@github.com/` URLs to HTTPS,
using the existing GitHub-scoped `gh auth git-credential` helper without
provisioning service credentials.

The shared Nix toolchain includes `supabase`, `psql`, `kubectl`, and `argocd`
on Darwin and Linux. Rex must use its own projected Kubernetes ServiceAccount
token and CA, with an explicit kubeconfig context in namespace `argocd`;
`KUBECONFIG` points at that config. Do not copy an admin kubeconfig or broker
credential into Rex. On the Mac, `argocd-core.sh --tailnet
https://<kubernetes-proxy> app list -o json` creates private throwaway
Kubernetes/Argo configs with a **nonsecret** bearer placeholder solely to
prevent the tailnet proxy's Basic prompt; it does not grant Kubernetes access.
Inside Rex, `argocd-core.sh --in-cluster app list -o json` uses the projected
`tokenFile` and creates only the private Argo core config. Neither mode edits
`~/.argocd/config` or other kube contexts, and neither logs into Argo API mode.

**Persistent Hermes tab (Mac launcher, homelab execution).**

The personal Mac profile enables `dev-config.rex-hermes.enable`; the headless
Rex profile leaves it disabled. `modules/home-manager/programs/rex.nix` adds
**Open Hermes** (`hermes_open`, category **Homelab**) to the Mac's home-server
palette, with no key binding or startup window. The existing Worktrees shortcut
and registration remain. `rex hosts` must already contain the native `Homelab`
host; the launcher does not change the home server or create another host entry.

The action uses the bundled Mac Rex CLI with `--server Homelab` to run a short
Lua script against the destination. This resolves the existing host registry
even when an installed action request does not supply `rex.server` metadata.
The CLI targets the running Mac's own native client on homelab: the action
reads the single labelled `app` client from the Mac's home server
(`client.list`) and passes its label as `--client` (the MacBook is `Macbook`,
the Mac mini `Samuel’s Mac Mini`). Each label must be unique on homelab. It
does not infer the app's label from `ctx.client_id`, which can identify the
CLI connection for an installed action; a missing or ambiguous native app fails.
It requires exactly one destination session labelled `AI DEV ENV`, attaches to
it, and selects its single `HERMES` tab through the destination connection.
Selection must run inside that CLI script: queuing `session.select` on the Mac
home server instead reports that the homelab session ID was not found.
Missing/ambiguous sessions, clients, or duplicate tabs fail instead of creating
another session or CLI.
An exited `HERMES` tab is still selected; close that tab explicitly before
opening a fresh CLI.

When absent, the tab runs homelab's managed
`/home/admin/.nix-profile/bin/kubectl` directly (`shell = "none"`),
inheriting the destination server's `KUBECONFIG` (`/etc/rex/kubeconfig` in the
deployed runtime). It uses context `rex-owner@homelab`, namespace `hermes`,
`exec -it deployment/hermes -c hermes`, then `/command/s6-setuidgid hermes env
HOME=/opt/data/home HERMES_HOME=/opt/data /opt/hermes/bin/hermes -p default --cli`.
The terminal stays visible after exit. No gateway, restart loop, profile,
credential copy, port exposure, or automatic conversation resume is added.
This is a separate CLI conversation, not the gateway's stdin; the default
profile shares writable memory and does **not** isolate concurrent agents.

Scoped pre-activation check (does not change the live config):

```bash
candidate=$(nix build --no-link --print-out-paths '.#homeConfigurations.samuelho.config.xdg.configFile."rex/dev-config.lua".source')
rex config check "$candidate"
nvim --headless -u NONE -l scripts/test-rex-hermes.lua "$candidate"
# Run on the Mac; this really opens/focuses the homelab Hermes tab:
rex -C "<this Mac's app label>" do "$candidate" --action hermes_open --json
```

Activate the Mac Home Manager source and run `rex config reload` on the Mac,
not on homelab. Then check the actual Mac command palette (`Cmd+Shift+P`) for
**Open Hermes**. An action registered only on homelab is not evidence that the
Mac's home-server palette contains it. `rex -C "<this Mac's app label>" do hermes_open --json`
checks the installed Mac action's routing; repeat invocation must preserve the
same destination window/block and CLI process. This does not send a model prompt.

The activation hook migrates its exact legacy `dofile(...)` line to
`require("dev-config")`, preserving unrelated init configuration. Rex tracks
required modules in its configuration hash; `dofile` changes can otherwise
leave the hash unchanged and the native palette using a cached action list.

Source validation: the Mac tailnet core helper listed 64 Argo applications,
all Synced. The shared Nix cloud package set evaluated with `supabase-cli` and
`postgresql` on aarch64-darwin and x86_64-linux, without building them.

**Hermes → personal Mac Rex.**

The personal Mac profile manages
`com.superlogical.rex` → `rex.server.tailnet-allow-tailnet-members = true`
through Home Manager's Darwin defaults. Hermes uses `tag:hermes`, not the
owner's Tailscale user, so owner-only Rex rejects it even when DNS and TCP work.
The Tailnet ACL is the authorization boundary: every admitted caller has full
Rex access, including programs running as the Mac account. This explicitly
trusts the existing operator/development grants as well as Hermes.

Apply the reviewed Git revision through Home Manager. A running Rex app may
retain its previous preference until it reloads; verify the server's actual
`tailscale.allow_tailnet_members` and a Hermes-originated `rex -S
https://macbook.taile99f5b.ts.net whoami --json`, not just `defaults read`.
The older Mac's port 8443 is not the Rex endpoint. Linux/headless and work
profiles do not receive this personal Mac preference.

Canonical MCP definitions in `ai/mcp/servers.json` fan out only to enabled
Claude Code, OMP and Codex CLI profiles. The renderer accepts
`DEV_CONFIG_MCP_AUTH_SOURCE=op|env`: macOS Home Manager defaults to `op`,
Linux Home Manager defaults to `env`, and containers explicitly select `env`.
`env` never queries 1Password, even if `op` is installed. Override the
Home Manager `dev-config.mcp.authSource` option or set the environment variable
for a deliberate alternate source; do not rely on PATH-dependent fallback.
Home Manager prepends declared Python, user-local, profile and selected
1Password executables, then retains native host CLI discovery (including
`/opt/homebrew/bin` on macOS) even when activation resets inherited PATH.
Missing required launchers still fail before any managed config replacement.
The MCP stdio launchers are unversioned; existing working CLIs and auth are
not upgraded at activation. Credential sources are:

| Server | 1Password reference | Rex environment | Required authorization |
|--------|---------------------|-----------------|------------------------|
| Linear `linear-projects` | `op://Dev/Linear/MCP_API_KEY` | `LINEAR_API_KEY` | Projects workspace (`samuelho343@gmail.com`): INFRA, PKG |
| Linear `linear-ctk` (optional) | `op://Creativetoolkits/Linear/credential` | `LINEAR_CTK_API_KEY` | Creativetoolkits workspace (`samuel@creativetoolkits.com`) |
| Linear `linear-audiospace` (optional) | `op://Audiospace/Linear/API_KEY` | `LINEAR_AUDIOSPACE_API_KEY` | Audiospace workspace (`samuel@audiospace.live`) |
| Vercel community | `op://Dev/Vercel/TOKEN` | `VERCEL_MCP_TOKEN`, rendered as child `VERCEL_TOKEN` | Existing Creativetoolkits MCP account; stdio package, no second official-MCP OAuth grant required |
| Sentry | `op://Dev/creativetoolkits/SENTRY_MCP_TOKEN` | `SENTRY_MCP_KEY` | `Sentry-Bearer` access to the intended project |

On Rex, `LINEAR_CTK_API_KEY` and `LINEAR_AUDIOSPACE_API_KEY` are not set; optional servers whose environment key is missing are read from 1Password instead when `OP_SERVICE_ACCOUNT_TOKEN` is set (Rex's pod carries one with access to all three vaults).

The `linear` CLI uses the same three Linear keys: activation writes them to `~/.config/linear/credentials.toml` (mode 0600) as workspaces `samuelho` (default), `creativetoolkits` and `audiospacelive`, using the sops token on the Mac or `OP_SERVICE_ACCOUNT_TOKEN` on Rex. Pick one per command with `linear --workspace creativetoolkits issue mine`, or per repo with `workspace = "creativetoolkits"` in its `.linear.toml`. While that file exists, the `linear` wrapper ignores `LINEAR_API_KEY`, which would otherwise override these logins and reject `--workspace`.

Vercel has **two deliberate identities**: the existing
`Dev/Vercel/TOKEN`/rendered MCP child is the Creativetoolkits integration
(`samuelho-dev`, team `samuelho-dev`); Rex's native Vercel CLI is the owner's
`samuelho` account scoped to team `samuelho`. Enroll that CLI with native
Vercel OAuth in Rex's own persisted private home; it does not consume the
Creativetoolkits MCP token separately as `VERCEL_MCP_TOKEN`; the renderer
injects `VERCEL_TOKEN` only into the MCP child environment, never globally
and never from native Vercel OAuth. No new token or official Vercel MCP OAuth
grant is required, and neither Mac identity is overwritten.
The doctor reads the actual rendered `~/.omp/agent/mcp.json` stdio command,
arguments and child environment rather than assuming its launcher/token.

The renderer fails visibly if a required credential, launcher or enabled CLI
target is missing. It validates all targets before replacing configuration;
failed validation leaves existing working configuration intact. An intentionally
empty server list (`mcpServers: {}`) is valid, and a disabled CLI target is not
written. Managed credential-bearing files are mode 0600; unrelated user
configuration is preserved and resolved secrets are not subprocess arguments.
These references are credential *sources*, not credentials to commit. Supabase
CLI needs a **valid Management API PAT** via its native
`SUPABASE_ACCESS_TOKEN` environment source (or the user's authorized CLI
keychain enrollment on macOS). The existing legacy Mac
`Supabase CLI/access-token` value was rejected by the API; do not reuse it.
Rex currently projects `PGUSER=postgres` against database `supabase` with
the existing owner-operated PostgreSQL profile. A read-only capability probe
confirmed `current_user=session_user=postgres`, with superuser, role/database
creation, replication and BYPASSRLS authority, plus CONNECT and public
schema USAGE/CREATE. This is **elevated owner authority**, not a scoped role
and not a credential to share. `check-rex-access.py` checks current
user/database identity but does not repeat those capability checks.
Keep this distinct from Supabase Management API access; do not infer a
least-privilege guarantee, invent roles/grants, or change credentials here.
Never put the password in a command argument or tracked config.

Backblaze B2's `us-east-005` region and S3 endpoint belong only to B2
commands and backends; do not overwrite the default profile used by
backup and Terraform callers. Rex also retains its Garage and B2 profiles.

`check-rex-access.py` is a read-only, fail-closed smoke entrypoint once
credentials are enrolled. Supply expected nonsecret
`REX_EXPECTED_KUBE_IDENTITY`, `REX_EXPECTED_POSTGRES_IDENTITY` (`user|database`),
`REX_EXPECTED_SUPABASE_PROJECT_ID`, `REX_EXPECTED_SENTRY_PROJECT`,
`REX_EXPECTED_VERCEL_USER`, `REX_EXPECTED_VERCEL_TEAM` (native owner scope),
and `REX_EXPECTED_VERCEL_MCP_TEAM` (configured community MCP integration).
It checks actual CLI
identities, an anonymous Kubernetes secret denial via an owner-submitted
SubjectAccessReview for `system:anonymous` in `system:unauthenticated`, MCP
read-only project/team calls, and invalid MCP credentials. The access review
fails closed on API errors or an allowed decision; it does not require the
anonymous identity to create an access review or the owner to impersonate it.
Missing required credentials/targets fail the check. Do not report enrollment
complete from package presence or an MCP
tools list alone; optional profile integrations may remain unconfigured.

Local OMP uses its built-in LiteLLM provider with `LITELLM_API_KEY` from
1Password `Dev/ai/LITELLM_CLIENT_KEY` and static
`LITELLM_BASE_URL=https://litellm.samuelho.space/v1`; this does not change
OMP's `openai-codex/gpt-6.1-sol:high` global default or enroll new OAuth.
After Home Manager activation, open a fresh login shell and restart OMP and
Neovim so their processes inherit the new environment. The installed native
`~/.local/bin/omp` binary reports `omp/18.14.0`; the separate Bun global
`@oh-my-pi/pi-coding-agent@17.1.3` is not the standalone executable.

## Editing Configs

| Config | Path | Reload |
|--------|------|--------|
| Neovim | `nvim/lua/config/*.lua`, `nvim/lua/plugins/*.lua` | Restart Neovim |
| Zsh | `zsh/.zshrc`, `zsh/.zprofile` | `source ~/.zshrc` or `exec zsh` |
| Yazi | `yazi/` | Restart Yazi |

After editing tracked files, commit and push, then `home-manager switch --flake .` on
other machines.

## Review Notes (Neovim)

Local diff review and feedback export live in Neovim via review.nvim:
`<leader>gr` opens a review, `<leader>gn` adds a note on the current line or
selection, and `<leader>gx` exports Markdown feedback. See `nvim/README.md`.

## Neovim Customization

Neovim is fully modular — there is no monolithic `init.lua`. Entry point is
`nvim/init.lua` (loads `nvim/lua/config/`), and plugins are grouped by concern.

- **Options / keymaps / autocmds:** `nvim/lua/config/options.lua`,
  `keymaps.lua`, `autocmds.lua`
- **Plugins:** `nvim/lua/plugins/*.lua` (`lsp.lua`, `completion.lua`, `editor.lua`,
  `git.lua`, `ui.lua`, `ai.lua`, `markdown.lua`, `treesitter.lua`, `tools.lua`)
- **Your own plugins:** add a file under `nvim/lua/plugins/custom/`

### Adding a Plugin

Create or edit a file in `nvim/lua/plugins/`:

```lua
return {
  'author/plugin-name',
  config = function()
    require('plugin-name').setup({})
  end,
}
```

Restart Neovim; lazy.nvim auto-installs missing plugins. Home Manager runs daily
plugin updates on macOS and Linux; `update-neovim-plugins` runs them manually.
The writable local lock is `$XDG_STATE_HOME/nvim/lazy-lock.json` (normally
`~/.local/state/nvim/lazy-lock.json`), not in Git. Updates are logged to
`$XDG_STATE_HOME/nvim/update-plugins.log`; configured version and branch bounds
still apply. The updater does not activate Home Manager or update Nix tools.
Linux scheduling requires a running user systemd manager; run manually in
headless containers without one.

### Adding an LSP Server

LSP servers and formatters are Nix-managed (declared once in
`modules/home-manager/programs/neovim.nix`) and supplied through Neovim's
wrapper independently of the launching shell's PATH. The same packages remain
available in the shell. To add one: add the package in `neovim.nix`, then
register the server in the `servers` table in `nvim/lua/plugins/lsp.lua`,
and activate the relevant shared flake profile. Standalone users must provide
their own executables.

## Tools: LSP, Formatters, Colorscheme

Neovim LSPs/formatters are **not** installed by Mason at
runtime — Nix provisions the binaries; Lazy.nvim manages Neovim plugins.

Neovim uses the Rex Cathode Amber palette through existing Kanagawa Dragon
highlighting; no extra plugin is needed. After `home-manager switch --flake .`,
the matching takes effect on the next Neovim launch because installed files are
Nix-store symlinks.

| Tool | Language | Role | Source |
|------|----------|------|--------|
| nixd | Nix | LSP (formats via alejandra) | `neovim.nix` / `lsp.lua` |
| pyright | Python | LSP | `neovim.nix` / `lsp.lua` |
| biome | JS/TS/JSON/JSONC | LSP + formatter | `neovim.nix` / `lsp.lua` |
| lua_ls | Lua | LSP | `lsp.lua` |
| stylua | Lua | formatter | `neovim.nix` |
| ruff | Python | formatter + linter (`ruff_format`) | `neovim.nix` |
| prettier | YAML/Markdown | formatter | `neovim.nix` |
| alejandra | Nix | formatter (matches `nix fmt`) | `neovim.nix` |

Formatter routing lives in the `conform.nvim` config in `nvim/lua/plugins/lsp.lua`.

## Zsh Customization

Add aliases/functions/PATH to `~/.zshrc.local` (machine-specific) or `zsh/.zshrc`
(shared across machines):

```bash
alias gs="git status"
alias dotfiles="cd ~/Projects/dev-config"

mkcd() { mkdir -p "$1" && cd "$1"; }

export GOPATH="$HOME/go"
export PATH="$GOPATH/bin:$PATH"
```

## Powerlevel10k Theme

```bash
p10k configure
```

Interactive wizard; output saved to `~/.p10k.zsh` (managed by Home Manager via the
zsh module).

## Git Integration (GitHub CLI)

`gh` is provided by Home Manager (`pkgs/default.nix` core). Authenticate once:

```bash
gh auth login
```

Then use the git plugin keybindings in Neovim (see `docs/KEYBINDINGS_NEOVIM.md`).

## Platform Detection

`zsh/.zprofile` detects the OS for Homebrew shellenv (Apple Silicon, Intel, Linuxbrew)
with no hardcoded paths, so the same config works across machines.

## Rex Worktrees configuration

The personal Mac and headless Rex profiles enable `dev-config.rex-worktrees`.
Home Manager links `~/.config/rex/rex-worktrees.lua` to the single Lua file
pinned by commit and hash in `modules/home-manager/programs/rex.nix`, replacing
any module the retired native installer wrote. When `REX_CONFIG` (or the
profile's XDG Rex `init.lua`) has no `-- BEGIN rex-worktrees` block, activation
appends one with `require("rex-worktrees").setup{}`; after that the block is
the user's, for settings such as `roots` and `label`. Home Manager also adds an
exact-once loader for `~/.config/rex/dev-config.lua`, which binds `ctrl+alt+w`
to `worktrees_open`. Both steps preserve unrelated init entries and refuse
symlink or non-regular init files. Install the profile on every machine Open
Worktree… should reach; the popup needs a Rex server with control API revision
17 or newer.

The upstream Git flow requires Git >= 2.42; JJ workspaces additionally need
JJ >= 0.46, which the current locked nixpkgs provides. The optional headless
JJ flow shares the lock's JJ on every configuration.

## JJ Stack Preparation

All profiles install `jj/conf.d/50-dev-config.toml` without replacing
`jj/config.toml`. `jj tug` advances the closest local bookmark(s) to `@-`;
`jj tug exact:<bookmark>` advances just the named bookmark. `jj retrunk`
rebases the current branch onto locally known `trunk()`. Neither fetches nor
pushes. Log timestamps are relative; repo settings and later drop-ins can
override them.

The personal Mac and Rex profiles add **Prepare JJ Stack…** to the Rex
palette. It uses the focused block’s workspace on the session host. Choose a
bookmark and confirm the preview. It refuses a stale preview, pre-existing
conflicts, or a rebase that would also rewrite another branch or workspace.
If a rebase introduces conflicts, it stops before advancing the bookmark.
It requires Rex Server 1.0.2-preview.1 or later on the action/session path.

```bash
jj-prepare-stack --check feature/name
jj-prepare-stack --apply feature/name
rex do jj_prepare_stack bookmark=feature/name --json
rex do jj_prepare_stack bookmark=feature/name apply=true --json
```

The check is read-only and returns JSON. An opt-in hook can use the same
command with the exact task bookmark; pass the preview’s `operation` as the
final `--apply` argument to reject a changed repository. Run mutation only
after the workspace owner has released any concurrent writer. Fetching and
publishing remain separate.

## Agent Task Handoffs

The default OMP profile gets `/plan-reviewable-tasks`, `/triage-open-work`,
and `/review-task-inbox`. Use a spec or existing issue for numbered work.
Give independent workers separate Rex worktrees; a worker reports its exact
revision, checks, results, and artifact links through the existing handoff.
Review the task by ID and revision rather than re-reading the session.
The triage and review templates do not publish or change tracker state.

Use named Rex tabs for background work. OMP sends native status updates
(OSC 7501); no second notifier is installed. Rex’s resume rule is separate
(OSC 7577): only the standalone `~/.local/bin/omp --restore` in the default
session directory is trusted, under `~/Projects` and `~/.omp/wt` on personal
Macs or `~/workspace` on Rex. The rule does not trust additional arguments,
alternate profiles, or other executable paths. To turn it off, set
`dev-config.rex-omp-resume.directories = [];`. Check
`rex block call -b "$REX_BLOCK" program_resume_records` from a disposable
OMP tab before testing a server restart. A resumed conversation is not the
old process or its environment.

## Shell Tools and Pilots

Nushell (`nu`) and `asciinema` are available in the shared toolchain. Zsh
remains the login shell. For structured inspection, try
`nu -c 'gh issue list --json number,title | from json'`; use
`asciinema rec demo.cast` and `asciinema play demo.cast` for a local,
reviewable terminal fixture.

On the personal and Rex profiles, Atuin provides local `Ctrl+R`,
without sync, output capture, or up-arrow replacement. The separate
`atuin-omp-trial` command installs the official Bash-tool history hook only
in the `atuin-trial` OMP profile, then launches it. It has its own Atuin
state directory and no MCP installation. `atuin-omp-trial --setup` only
installs the hook; `atuin-omp-trial --history` reads that profile’s command
history. Sign into the named profile separately if needed. Use a test
workspace and avoid commands containing credentials.

The managed Zsh hook stays synchronous by default. From this checkout,
try the Rex-capable `direnv-instant` pilot in one terminal:

```bash
nix shell .#direnv-instant-pilot -c env DEV_CONFIG_DIRENV_INSTANT=1 zsh -il
```

Exit that shell to leave the pilot. The pilot uses only fresh exports for
that shell. Wait for the environment before running the first command
after entering a project. Neither hook auto-approves `.envrc`. After
reviewing and explicitly allowing a file, use `direnv exec . <command>`
when a noninteractive agent or script needs the project environment.
