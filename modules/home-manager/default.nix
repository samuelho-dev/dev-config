{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ./programs/neovim.nix
    ./programs/tmux.nix
    ./programs/zsh.nix
    ./programs/git.nix
    ./programs/npm.nix
    ./programs/ssh.nix
    ./programs/ghostty.nix
    ./programs/yazi.nix
    ./programs/claude-code.nix
    ./programs/opencode.nix
    ./programs/omp.nix
    ./programs/pi.nix
    ./programs/codex.nix
    ./programs/vercel.nix
    ./programs/aws.nix
    ./programs/homelab.nix
    ./programs/rex.nix
    ./programs/native-tools.nix
    ./programs/mcp.nix
    ./programs/biome.nix
    ./programs/python.nix
    ./services/direnv.nix
    ./services/session-export.nix
    ./services/sops-env.nix
  ];

  # Global dev-config options for Home Manager
  options.dev-config = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable dev-config Home Manager module";
    };

    # Package list for user-level installation
    packages = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable dev-config user packages";
      };

      extraPackages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
        description = "Additional packages to install for this user";
        example = lib.literalExpression "[ pkgs.kubectl pkgs.k9s ]";
      };
    };
  };

  config = lib.mkIf config.dev-config.enable (let
    devPkgs = import ../../pkgs {inherit pkgs;};
    homePkgs = devPkgs.all devPkgs;
  in {
    # Install packages at user level (merged with any packages defined in home.nix)
    home.packages = lib.mkIf config.dev-config.packages.enable (
      homePkgs
      ++ config.dev-config.packages.extraPackages
    );
    home.file.".local/bin/argocd-core.sh".source = ../../scripts/argocd-core.sh;
    home.file.".local/bin/check-rex-access.py".source = ../../scripts/check-rex-access.py;

    # This module automatically enables (all can be individually disabled):
    # - Neovim with config from dev-config repo
    # - Tmux with config from dev-config repo
    # - Zsh with config from dev-config repo
    # - Ghostty with config from dev-config repo
    # - Git configuration
    # - SSH configuration with 1Password agent
    # - Direnv with nix-direnv integration
    #
    # To disable specific programs:
    # dev-config.neovim.enable = false;
    # dev-config.tmux.enable = false;
    # dev-config.ssh.enable = false;
    # dev-config.ghostty.enable = false;
    #
    # To manage configs separately (e.g., Chezmoi):
    # dev-config.neovim.configSource = null;
    # dev-config.tmux.configSource = null;
    # dev-config.zsh.zshrcSource = null;
    # dev-config.ghostty.configSource = null;
  });
}
