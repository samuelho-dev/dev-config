# Shared base profile for all dev-config Home Manager configurations.
#
# Holds values duplicated by the personal and work configurations. Wrappers
# import this file alongside ../default.nix and layer machine-specific config.
#
# What lives here:
#   - Common session PATH and editor variables
#   - Public git identity (userName/userEmail/signing.key are not secrets — they
#     appear in every commit and the public SSH key is the signature, not auth)
#   - dev-config feature enables that every profile turns on
#
# What does NOT live here:
#   - sops/secret wiring (only home.nix has sops)
#   - SOPS_AGE_KEY_FILE (sops-only)
#   - MCP server lists (per-profile)
#   - Disable overrides (per-profile)
{lib, ...}: {
  # User-installed CLIs expose their stable launchers here. Package-manager
  # implementation directories (for example ~/.bun/bin) stay off the global
  # PATH so every shell and automation resolves the same executable.
  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    CLAUDE_BASH_MAINTAIN_PROJECT_WORKING_DIR = "1";
    DISABLE_AUTOUPDATER = "1"; # Native Claude upgrades only via explicit bootstrap update.
  };

  dev-config = {
    enable = lib.mkDefault true;

    git = {
      enable = lib.mkDefault true;
      userName = lib.mkDefault "samuelho-dev";
      userEmail = lib.mkDefault "samuelho343@gmail.com";
      signing = {
        enable = lib.mkDefault true;
        # SSH public key from 1Password (visible in every commit, not secret)
        key = lib.mkDefault "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAogjYBaWb3+oWrW1LYqnJVdxjbpRJ/qVSwaGyiznvcX";
      };
    };

    zsh = {
      enable = lib.mkDefault true;
      # Let Home Manager fully manage .zshrc/.zprofile/.p10k for direnv integration.
      # Wrappers can override these to bring in repo-managed sources.
      zshrcSource = lib.mkDefault null;
      zprofileSource = lib.mkDefault null;
      p10kSource = lib.mkDefault null;
    };

    npm.enable = lib.mkDefault true;
    biome.enable = lib.mkDefault true;
    opencode.enable = lib.mkDefault true;
    omp.enable = lib.mkDefault true;
    pi.enable = lib.mkDefault true;
    claude-code.enable = lib.mkDefault true;
    codex.enable = lib.mkDefault true;
    vercel.enable = lib.mkDefault true;
    neovim.enable = lib.mkDefault true;
  };

  # Keep user identity, signing, and any private settings in jj/config.toml.
  xdg.configFile."jj/conf.d/50-dev-config.toml".source = ../../../jj/dev-config.toml;

  programs.home-manager.enable = true;
}
