# Neovim Configuration

Modular Neovim configuration (originally based on Kickstart.nvim) managed by lazy.nvim,
with LSP, completion, git tooling, markdown/Obsidian support, and AI assistance.

**Leader key:** `<space>` (spacebar). Full keybinding reference: `docs/KEYBINDINGS_NEOVIM.md`.

## Quick start

Plugins install automatically when Neovim first loads the configuration. Manual install: `:Lazy install`.

| Command | Purpose |
|---------|---------|
| `:Lazy` | Manage plugins |
| `:checkhealth` | Diagnose issues |
| `:LspInfo` | Check LSP status |

## Plugin inventory

One file per category under `lua/plugins/`. The list below matches the source exactly.

### editor.lua — files, search, navigation
- **guess-indent.nvim** — auto-detect tabstop/shiftwidth
- **neo-tree.nvim** — file explorer (`\` or `<leader>e`); auto-refresh, follows current file, shows hidden/gitignored
- **nvim-lsp-file-operations** — updates imports on file move/rename
- **yazi.nvim** — terminal file manager (`<leader>fy`, `<leader>fw`, `<leader>fY`)
- **telescope.nvim** — fuzzy finder (+ fzf-native, ui-select)
- **nvim-spectre** — project-wide search/replace (ripgrep + sed)
- **harpoon** (harpoon2) — mark/jump to frequent files

### lsp.lua — language servers + formatting
- **nvim-lspconfig** with **fidget.nvim**; Neovim's native LSP API enables servers
- **conform.nvim** — formatter runner
- **lazydev.nvim** — Neovim Lua API completion (ft=lua)
- Servers: native tsgo/TypeScript 7 LSP (sole TypeScript/JavaScript server, installed by Home Manager as `tsc`; project-local `effect-tsgo get-exe-path` → project-local `tsgo` → shared `tsc`, with no `ts_ls` fallback), `biome`, `pyright`, `gopls`, `lua_ls`, `nixd`
- Formatters: stylua (lua), ruff (python), **biome** (js/ts/jsx/tsx/json/jsonc), prettier (yaml/markdown), alejandra (nix), gofumpt (go/gomod)

### completion.lua — autocompletion
- **blink.cmp** — completion engine (super-tab preset, Lua fuzzy matcher)
- **LuaSnip** — snippet engine

### dap.lua — debugging (DAP)
- **nvim-dap** — generic DAP client (breakpoints, stepping, REPL)
- **nvim-dap-go** — Delve adapter + Go launch/test configs (needs `dlv` from Home Manager)

### ai.lua — AI assistance
- **minuet-ai.nvim** — inline completion (requires a configured provider key)
- **codecompanion.nvim** — chat/inline (requires a configured provider key)
- **avante.nvim** — Cursor-like assistant via LiteLLM Responses API (`LITELLM_API_KEY`)
- **yarepl.nvim** — manually selected REPL integration; external commands are optional

### git.lua — git integration
- **gitsigns.nvim** — gutter signs
- **lazygit.nvim** — lazygit TUI (`<leader>gg`, `<leader>gf`)
- **octo.nvim** — GitHub PRs/issues (`<leader>gp`, `<leader>gi`; needs `gh`)
- **diffview.nvim** — diffs & history (`<leader>gd`, `<leader>gh`, `<leader>gH`)
- **review.nvim** + **codediff.nvim** — local diff annotations and Markdown export for agent feedback (`<leader>gr`, `<leader>gn`, `<leader>gx`); reuses **nui.nvim**
- **git-conflict.nvim** — merge conflict resolution (`<leader>gc*`)

### markdown.lua — markdown & notes
- **obsidian.nvim** — auto-detects vault by searching upward for `.obsidian`; `<leader>ch` toggle checkbox
- **render-markdown.nvim** — in-buffer rendering
- **markdown-preview.nvim** — browser preview (`<leader>mp`)
- **bullets.vim** — list/task auto-formatting
- **outline.nvim** — document outline (`<leader>o`)

### ui.lua — interface
- **which-key.nvim** — keybinding hints
- **gruvbox-material** — upstream dark `material` syntax/semantic palette; transparent editor background inherits Rex's theme
- **rainbow-delimiters.nvim** — upstream language queries color nested brackets and JSX tags using the active theme's integration
- **todo-comments.nvim** — highlight TODO/FIXME/NOTE
- **mini.nvim** — mini.ai, mini.surround, mini.statusline
- **vim-visual-multi** — multiple cursors (`<leader>m`, remapped off `<C-n>` to avoid blink conflict)
- **indent-blankline.nvim** — indent guides with scope highlighting

### treesitter.lua — syntax
- **nvim-treesitter** (`main` branch) — compiles parsers locally; needs `tree-sitter` CLI + C compiler
- Parsers: bash, c, diff, html, lua, luadoc, markdown, markdown_inline, query, vim, vimdoc, javascript, typescript, tsx, jsdoc, python, go, gomod, json, yaml, toml, css
- Additional supported parsers installed with `:TSInstall <language>` activate highlighting automatically when reopening the buffer; language servers are installed separately.
- Theme/nesting smoke: `nvim --headless -u NONE -l scripts/test-neovim-highlighting.lua` from the repo root (installs missing plugins and the Nix parser; needs network/build tools on first run).

### tools.lua / training.lua
- **csvview.nvim** — virtual-text CSV viewer (border mode; needs CSV filetype autocmd in `config/autocmds.lua`)
- **vim-be-good** — Vim motion practice games (`<leader>tv`)

## Key features

### LSP & code intelligence
`grd` definition · `grr` references · `gri` implementation · `grt` type · `grD` declaration ·
`grn` rename · `gra` code action · `gO` document symbols · `gW` workspace symbols ·
`<leader>th` toggle inlay hints · `<leader>f` format · auto-format on save (except C/C++).

### Debugging (DAP)
`<leader>db` breakpoint · `<leader>dc` continue · `<leader>do` step over · `<leader>di` step into ·
`<leader>du` step out · `<leader>dr` REPL · `<leader>dt` debug nearest test · `<leader>dT` rerun last test.
Go only, via Delve (`dlv` from Home Manager); nvim-dap-go provides the launch configs.

### Fuzzy finding (Telescope)
`<leader>sf` files · `<leader>sg` grep · `<leader>sw` word · `<leader>sh` help ·
`<leader>sk` keymaps · `<leader>sd` diagnostics · `<leader>sr` resume · `<leader>sn` nvim config ·
`<leader><leader>` buffers · `<leader>/` current buffer.

### Search & replace (Spectre)
`<leader>rr` project search/replace · `<leader>rw` word (also visual) · `<leader>rf` current file.
In the Spectre UI: `dd` toggle a match, `<leader>R` replace all, `ti`/`th` toggle ignore-case/hidden.

### Git
`<leader>gg`/`<leader>gf` lazygit · `<leader>gp`/`<leader>gi` GitHub PRs/issues ·
`<leader>gd`/`<leader>gh`/`<leader>gH` diff/file/branch history ·
`<leader>gco/gct/gcb/gc0` conflict choose · `<leader>gcn`/`<leader>gcp` next/prev conflict.

#### Local review notes
`<leader>gr` opens a review of local changes. `<leader>gn` adds a note to the current
line or visual selection, even outside a diff. `<leader>gx` exports feedback to the
clipboard. `<leader>rr` remains Spectre search/replace.

In a review's code pane: `i` adds a comment, `e` edits it, `d` deletes it, `t` switches
inline/side-by-side, and `C` copies Markdown with file paths and line ranges. Use
`:Review branch` for a branch comparison or `:Review commits` for specific commits.
`:Review preview` shows the Markdown in a split; `:write /path/to/feedback.md` there
saves it for an agent when terminal clipboard access is unavailable.

Notes live in Neovim's data directory, not source files or GitHub. Closing with `q`
exports, archives and clears the current review; exporting alone keeps the notes.
CodeDiff inherits the existing theme and downloads its native diff library/watcher
on first use (network access required).

### Markdown & Obsidian
Vault auto-detection works from any directory (searches upward for `.obsidian`, handles symlinks,
zero hardcoded paths). `<leader>ch` toggle checkbox in notes, `<leader>mp` browser preview,
`<leader>o` outline. In-buffer rendering via render-markdown.nvim.
Non-vault Markdown uses its real parent directory; virtual buffers (including Diffview) and
files without an existing parent use Neovim's working directory. Symlinks resolve before vault discovery.
Check workspace detection with `nvim --headless -u NONE -l scripts/test-neovim-obsidian.lua` from the repo root.

### File navigation
- Neo-tree: `\` or `<leader>e` toggle.
- Yazi: `<leader>fy` open, `<leader>fw` in cwd, `<leader>fY` resume.
- Harpoon: `<leader>ha` add, `<leader>hm` menu, `<leader>h1`–`<leader>h4` jump, `<leader>hp`/`<leader>hn` prev/next.

### Multiple cursors (vim-visual-multi)
`<leader>m` start / select next occurrence · `<C-Down>`/`<C-Up>` add cursor · `n`/`N` next/prev ·
`q` skip · `Q` remove · `Tab` cursor/extend · `<Esc>` exit.

### AI assistance
Each tool activates only when its API key/env var is exported before launching Neovim:
- **minuet** — streaming inline completions (`OPENROUTER_API_KEY`/`ZHIPUAI_API_KEY`/`OPENAI_API_KEY`); accept with super-tab `<Tab>`/`<S-Tab>`.
- **codecompanion** — `:CodeCompanionChat` and visual-select `:CodeCompanion` (above keys or `ANTHROPIC_API_KEY`).
- **avante** — `:AvanteAsk` / `:AvanteEdit` / `:AvanteToggle` via `LITELLM_BASE_URL` (`https://litellm.samuelho.space/v1`) and application `LITELLM_API_KEY`; default `coding-default`. To use an explicit proxy model for this Neovim session: `:lua require('avante.providers').litellm.model = 'MODEL_ID'`. Avante's selector does not dynamically list inherited-provider models.
- **yarepl** — `:REPLStart claude` (or `aider`, `aichat`, `observability`, `ipython`, `radian`, `python`, `R`, `bash`, `zsh`); `:REPLSendLine` / `:REPLSendVisual`, `:REPLFocus` / `:REPLHide`. The selected command must already be on `PATH`; `claude` is supplied by the native CLI bootstrap, while `aider`, `aichat`, `ipython`, `radian`, and `R` are optional external tools. `claude`, `aider`, and `observability` also require `CLAUDE_AGENT_ROOT` (default `~/Projects/claude-code-agent`) to exist; `observability` executes that project's `scripts/start-system.sh`. None starts until explicitly selected.

### Productivity utilities
- **Diagnostic copy** (Claude Code) — `<leader>ce` errors only, `<leader>cd` all diagnostics; output has file paths, line numbers, severity grouping.
- **Quick save** — `<C-s>` in normal/insert/visual; handles read-only/special buffers and runs format-on-save.
- **TypeScript return-type stripper** — runs automatically on save for ts/tsx/js/jsx; debug via `:TSStripPreview`, `:TSStripTest`, `:TSStripNow`, `:TSStripDebug`.
- **Path copy** — `<leader>crp` relative path, `<leader>cp` absolute path.
- **Reload config** — `<leader>Rc`.
- **CSV** — automatic virtual-text column view on opening `.csv`/`.tsv`.

## Configuration

- **Add an LSP server:** add its package to `modules/home-manager/programs/neovim.nix` and register it in `lua/plugins/lsp.lua` (`servers` table).
- **Add a formatter:** add its package to `neovim.nix` and configure `formatters_by_ft` in `lua/plugins/lsp.lua`.
- **Add a debugger:** add its package to `neovim.nix` and register the adapter in `lua/plugins/dap.lua`.
- **Add a plugin:** append to the relevant `lua/plugins/*.lua`, or create a new category file and import it at `init.lua:46-57`.

## Maintenance

After Home Manager activation, `update-neovim-plugins` updates all configured
plugins manually. The `update-neovim-plugins` launchd agent on macOS or user
systemd timer on Linux runs it daily; logs go to
`$XDG_STATE_HOME/nvim/update-plugins.log`. Lazy keeps its writable local lock
at `$XDG_STATE_HOME/nvim/lazy-lock.json`, not in Git. Credential-gated plugins
also update without their keys; update/build failures exit nonzero, and plugin
branch/version constraints still apply. `:Lazy update` remains available
interactively; `:Lazy restore` restores the local lock, not a shared baseline.

Avante tracks upstream `main`; its `make` build compiles native libraries with
Cargo and the platform's C/C++ compiler. Home Manager supplies Cargo, Rust,
and the native compiler through Neovim's wrapper for both interactive Lazy
builds and scheduled headless updates. On Darwin the wrapper prepends Nix
libiconv to `LIBRARY_PATH` without replacing existing library paths. Each build
starts with `cargo clean`, because Cargo reuses incompatible artifacts when Nix
rebuilds the same Rust version. The Avante
build alone sets `CARGO_NET_GIT_FETCH_WITH_CLI=true` so Cargo's Git dependencies
use the existing SSH-authenticated Git client. The upstream `build.sh` downloads
the latest tagged release, not libraries for the checked-out `main` revision.

The updater does not activate Home Manager or update Nix-managed Neovim, LSPs
or formatters. Run `home-manager switch --flake .` after changing managed source.
Headless Linux containers without a user systemd manager need a manual run or
their own scheduler. Plugin specs follow upstream by default; `version = '*'`
selects the latest stable release when updated; branch choices such as
`harpoon2` and `v3.x` select compatible APIs. Blink uses its Lua fuzzy matcher.

**Troubleshooting:** `:LspInfo` / `:checkhealth lsp` for LSP; check the wrapped Neovim's
PATH for missing executables. The shared flake provides editor tools on Mac, headless
Linux and Rex; standalone users supply their own binaries. Lazy.nvim manages plugins.
Use `:checkhealth blink` for completion. The `blink_cmp_fuzzy lib is not downloaded/built`
warning is expected (Lua fuzzy matcher is intentional). For auto-reload, confirm
`:set autoread?` shows `autoread`.

## Resources

- Keybindings: `docs/KEYBINDINGS_NEOVIM.md`
- Kickstart.nvim: https://github.com/nvim-lua/kickstart.nvim
- lazy.nvim: https://github.com/folke/lazy.nvim
