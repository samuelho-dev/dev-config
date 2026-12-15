# Package Definitions

Centralized Nix package management for the dev-config ecosystem.

`pkgs/default.nix` owns the cross-platform Nix CLI set consumed by devShells
and Home Manager. `Brewfile` is the opt-in Mac host-extras inventory, not a
Linux incompatibility list; selected third-party-tap tools are held external
until their source is trusted. Native coding CLIs use `ai/bootstrap.sh`.

## Quick Start

```nix
# Import in your flake
let
  devPkgs = import ./pkgs { inherit pkgs; };
in {
  # All packages
  packages = devPkgs.all devPkgs;

  # Or specific categories
  packages = devPkgs.core ++ devPkgs.linting;
}
```

## Categories

There are exactly five categories. Each is a plain list of packages.

| Category | Packages |
|----------|----------|
| **core** | git, gh, jujutsu (`jj`), zsh, fzf, ripgrep, fd, bat, lazygit, hunk |
| **runtimes** | nodejs, pnpm, bun |
| **utilities** | direnv, nix-direnv, Nushell, asciinema, zoxide, jq, yq-go, gnumake, pkg-config, tree-sitter |
| **linting** | biome |
| **cloud** | docker-client, terraform, 1password-cli, stripe-cli, awscli2, cloudflared, kubectl, kubernetes-helm, k9s, argocd, supabase-cli, postgresql (`psql`), talosctl, doctl, hcloud, kubeseal, kubeconform, kustomize, sops, age, cilium-cli |

Notes:
- Editor LSPs (`nixd`, `pyright`, `ts_ls`, `lua_ls`, ...) are **not** here — they
  live in `modules/home-manager/programs/neovim.nix`.
- `tree-sitter` is the CLI used to compile parsers for nvim-treesitter (main branch).
- `all` combines `core`, `utilities`, `linting`, `runtimes`, and `cloud`.
- `omp` is deliberately **not** packaged here: a `/nix/store` copy cannot run
  `omp update`. The shared `ai/omp/install.sh` installs the standalone binary
  into `~/.local/bin` for both Home Manager and the Rex container bootstrap.
- `tool-checks.json` executes the declared shared Nix and enabled Home Manager
  launchers, including Python/pip and Nix/Home Manager; native coding CLIs use
  `ai/bootstrap.sh check`. GUI apps, optional host extras and external auth are
  not implied by this inventory or the historical 84-command runtime sample.

## Mac host ownership

`Brewfile` is the complete opt-in direct Homebrew inventory: listed formulas
are Mac host extras (including the selected development libraries `boost` and
`zlib`), and listed casks are GUI apps. `tailscale` is deliberately both a CLI
formula and a GUI cask; `nx` is an optional host-wide launcher, not the
project-local Nx version. The shared Nix set owns unversioned `helm`; an
existing Mac `helm@3` installation is preserved but superseded, not installed
on fresh hosts or removed from this one. `e1s`, `taws`, and
`hashicorp-vagrant` remain held external rather than trusted Brewfile entries.

## Usage

### In Home Manager

```nix
config = lib.mkIf config.dev-config.enable (let
  devPkgs = import ../../pkgs { inherit pkgs; };
in {
  home.packages = devPkgs.all devPkgs;
});
```

### In devShell

```nix
devShells.default = pkgs.mkShell {
  packages = let
    devPkgs = import ./pkgs { inherit pkgs; };
  in devPkgs.all devPkgs;
};
```

### Selective Import

```nix
let
  devPkgs = import ./pkgs { inherit pkgs; };
in {
  # Only core tools
  packages = devPkgs.core;

  # Core + linting
  packages = devPkgs.core ++ devPkgs.linting;
}
```

## Custom Packages

### Dagu worker

The standalone `packages.x86_64-linux.dagu-worker` output pins the official
Dagu 2.27.0 Linux amd64 release. Its `bin/dagu-worker` runs `dagu worker` with
the output's `bin` on PATH, including `dagu`, `python3`, `zstd`, `git` and
`timeout`, and defaults `SSL_CERT_FILE` to the Nix CA bundle. Existing PATH and
an explicitly configured CA bundle remain available. Rex and credentials are
provided by the execution environment, not this package.

Building the output does not switch Home Manager or start a worker.

### monorepo-library-generator (mlg)

Effect-based library scaffolding for Nx monorepos, defined in
`pkgs/monorepo-library-generator/`:

```bash
mlg                      # Interactive mode
mlg create my-lib        # Create library
mlg-mcp                  # MCP server mode
```

### terminal-browser

`pkgs/terminal-browser.nix` packages the vendor's prebuilt Electron bundle
(`terminal-browser.sh/install/dl/stable/v<version>/terminal-browser-linux-x64.tar.gz`).
The tarball assumes a distro glibc/GTK layout; this host has none, so
`autoPatchelfHook` rewrites the interpreter and every `NEEDED` entry to store
paths and `makeWrapper` sets `FONTCONFIG_FILE`, because there is no
`/etc/fonts`. That replaces the manual `patchelf` repair that the vendor
auto-update used to erase.

Enable with `dev-config.terminal-browser.enable` (Linux only in `home.nix`);
the module installs the package and re-runs `terminal-browser setup` at
activation so `~/.agents/skills/terminal-browser` follows the current store
path instead of dangling after a version bump.

Two consequences of installing from the store:

- Never run `terminal-browser upgrade`. It pipes
  `https://terminal-browser.sh/install` into bash, which re-creates
  `~/.local/share/terminal-browser/app` and a `~/.local/bin/terminal-browser`
  launcher that shadows the profile. Bump `version` and `hash` in the
  derivation, then switch.
- Browser state is keyed by a hash of the install root, so the store install
  uses `~/.config/terminal-browser-<hash>`, `~/.local/share/terminal-browser-<hash>`
  and `~/.local/state/terminal-browser-<hash>` rather than the vendor paths.
  Copy an existing profile over once when migrating:

  ```bash
  old=~/.config/terminal-browser-8aae09e0   # vendor install hash
  new=~/.config/terminal-browser-07061272  # hash of the store path
  cp -a "$old/." "$new/"
  cp ~/.local/share/terminal-browser-8aae09e0/terminal-browser.db \
     ~/.local/share/terminal-browser-07061272/terminal-browser.db
  ```

  The store-path suffix changes with every version bump; move the directories
  again after a bump if the saved logins matter.

`chrome-sandbox` cannot be setuid in the store, so Chromium uses its
unprivileged user-namespace sandbox (`unshare --user` must work; it does here).
`libdrm` is not a direct `NEEDED` entry — it is listed for Electron's optional
GPU path.

## Directory Structure

```
pkgs/
+-- default.nix                  # Central package definitions (6 categories + `all`)
+-- monorepo-library-generator/  # Custom package: library scaffolding tool
    +-- default.nix
```

## Project Initialization

For workspace initialization (`biome.json`, editor configs), use
`lib.devShellHook` from the flake — not a package:

```nix
# In your project's flake.nix
inputs.dev-config.url = "github:samuelho-dev/dev-config";

devShells.default = pkgs.mkShell {
  shellHook = dev-config.lib.devShellHook;
};
```

On `nix develop`, this links `.zed/` and generates `biome.json` if missing.
Claude Code and OMP configs live globally under `~/.claude/` and `~/.agents/`
via Home Manager.

## Adding Packages

### From nixpkgs

Add the package to the appropriate category list in `default.nix`:

```nix
core = [
  pkgs.git
  pkgs.gh
  pkgs.newpackage  # Add here
];
```

### New Category

```nix
# 1. Define the category
newcategory = [ pkgs.tool1 pkgs.tool2 ];

# 2. Add it to the `all` function
all = self:
  self.core
  ++ self.runtimes
  ++ self.utilities
  ++ self.newcategory  # Add here
  ++ self.linting;
```

### Custom Package

```nix
# 1. Create pkgs/my-tool/default.nix
{ pkgs, ... }: pkgs.writeShellScriptBin "my-tool" ''
  echo "Hello"
''

# 2. Reference it in default.nix (e.g. under utilities)
utilities = [
  # ...
  (pkgs.callPackage ./my-tool {})
];
```

## Related Documentation

- [flake.nix](../flake.nix) - Flake integration
