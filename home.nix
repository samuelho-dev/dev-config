{
  config,
  lib,
  pkgs,
  username,
  homeDirectory,
  ...
}: let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
in {
  imports = [
    ./modules/home-manager
    ./modules/home-manager/profiles/base.nix
  ];

  # Identity comes from the flake attribute (auto-detection only applies
  # below Home Manager stateVersion 20.09; this repo is 24.05).
  home = {
    username = username;
    homeDirectory = homeDirectory;
    stateVersion = "24.05"; # Don't change this
  };

  # Configure sops-nix for secrets management (personal Mac only: the
  # headless Rex pod has no 1Password/sops access; the sops-nix module is
  # imported everywhere but stays inert with no secrets).
  sops = lib.mkIf isDarwin {
    defaultSopsFile = ./secrets/default.yaml;
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";

    # macOS-compatible paths (Home Manager handles these automatically on macOS)
    # On macOS, secrets are placed in XDG_RUNTIME_DIR or Nix store
    defaultSymlinkPath = "${config.home.homeDirectory}/.local/share/sops-nix/secrets";
    defaultSecretsMountPoint = "${config.home.homeDirectory}/.local/share/sops-nix/secrets.d";

    # Note: keySeparator option removed in newer sops-nix (/ is now default)

    # Define secrets (matches structure in secrets/default.yaml)
    # NOTE: Only OP service account token is stored in sops-nix
    # All other secrets (git config, AI keys) are fetched from 1Password at runtime
    secrets = {
      # 1Password service account token (enables prompt-free `op` CLI)
      # Used by activation scripts to fetch git config and AI keys from 1Password
      "op/service_account_token" = {};
    };
  };

  # sops-nix's Darwin activation bootstraps ~/Library/LaunchAgents/org.nix-community.home.sops-nix.plist
  # with no DAG ordering, so it runs before Home Manager's setupLaunchAgents has written that plist.
  # On a fresh Mac the first switch then aborts ("Bootstrap failed: 5: Input/output error").
  # Ordered after the plist exists. setupLaunchAgents usually loads it already, and bootout returns
  # before teardown finishes, so bootout+bootstrap raced into the same error; restart in place instead.
  home.activation.sops-nix = lib.mkIf isDarwin (lib.mkForce (lib.hm.dag.entryAfter ["setupLaunchAgents"] ''
    sopsDomain="gui/$(id -u ${config.home.username})"
    if /bin/launchctl print "$sopsDomain/org.nix-community.home.sops-nix" >/dev/null 2>&1; then
      /bin/launchctl kickstart -k "$sopsDomain/org.nix-community.home.sops-nix"
    else
      /bin/launchctl bootstrap "$sopsDomain" ${lib.escapeShellArg "${config.home.homeDirectory}/Library/LaunchAgents/org.nix-community.home.sops-nix.plist"}
    fi
  ''));

  home.packages =
    [
      (pkgs.writeShellApplication {
        name = "atuin-omp-trial";
        runtimeInputs = [pkgs.atuin];
        text = builtins.readFile ./scripts/atuin-omp-trial.sh;
      })
    ]
    ++ lib.optionals isDarwin [pkgs.sops pkgs.age];

  home.sessionVariables =
    {
      ATUIN_CONFIG_DIR = "${config.xdg.configHome}/atuin";
    }
    // lib.optionalAttrs isDarwin {
      SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    };

  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    flags = ["--disable-up-arrow"];
    settings = {
      auto_sync = false;
      enter_accept = false;
      secrets_filter = true;
      output.enabled = false;
    };
  };

  # Hermes is tagged; Rex must trust callers admitted by the Tailnet ACL.
  targets.darwin.defaults = lib.mkIf isDarwin {
    "com.superlogical.rex"."rex.server.tailnet-allow-tailnet-members" = true;
  };

  # Our Tangled git server. Its public name goes through Cloudflare, which carries no SSH, so
  # connect over the tailnet. The pinned host key saves the question on first use.
  programs.ssh.settings."knot.samuelho.space" = {
    HostName = "knot.taile99f5b.ts.net";
    UserKnownHostsFile = "${pkgs.writeText "knot-host-key" ''
      knot.taile99f5b.ts.net ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKJ8ad3DpDnwy5anTKmjP82zuI70VL868gO/uo3miQVw
    ''}";
  };

  # Machine-specific dev-config overrides (base.nix handles common enables)
  dev-config = {
    session-export.enable = isDarwin; # The homelab reads its own session directories directly.
    git = {
      enable = true;
      # 1Password SSH signing only where the agent exists.
      signing.enable = isDarwin;
      # Headless GitHub access uses the projected token, never SSH URLs.
      preferSSH = isDarwin;
      extraConfig = lib.mkIf isLinux {
        credential."https://github.com".helper = "!gh auth git-credential";
        url."https://github.com/".insteadOf = ["git@github.com:" "ssh://git@github.com/"];
      };
    };

    # Single repo-managed Nerd Font theme for every profile.
    zsh = {
      enable = true;
      p10kSource = ./zsh/.p10k.zsh;
    };

    mcp = {
      enable = true;
      targets.claude = true;
    };

    # 1Password-backed SSH agent and sops loading only on the personal Mac.
    ssh = {
      enable = isDarwin;
      # The signing/auth key lives in Dev, which the agent does not serve by default.
      onePasswordAgent.keys = [
        {
          vault = "Dev";
          item = "GitHub SSH Key";
        }
        # A custom agent.toml replaces 1Password's defaults, so keep serving Personal.
        {vault = "Personal";}
      ];
    };
    sops-env.enable = isDarwin;
    linear.enable = true;

    # Homelab kubeconfig (~/.kube/homelab.yaml) and talosconfig from 1Password Dev/homelab.
    # Rex uses its in-cluster kubeconfig from the pod instead.
    homelab.enable = isDarwin;

    # Backblaze credentials from 1Password Dev on the personal Macs. Rex gets its
    # Garage and Backblaze profiles from its pod.
    aws = {
      enable = isDarwin;
      profiles = {
        # Backblaze B2 Terraform-state key; backup/Terraform callers rely on it being `default`.
        default = {
          region = "us-east-005";
          accessKeyId = "op://Dev/Backblaze/TFSTATE_ACCESS_KEY_ID";
          secretAccessKey = "op://Dev/Backblaze/TFSTATE_ACCESS_KEY_SECRET";
        };
      };
    };

    yazi.enable = true;
    omp.hindsight = {
      enable = true;
      # GUI-launched OMP never sources .zshenv, so bake the Mac's tailnet URL into
      # its config; Rex keeps its in-cluster URL from the pod environment.
      apiUrl =
        if isDarwin
        then config.home.sessionVariables.HINDSIGHT_API_URL
        else null;
    };
    omp.autolearn.enable = true;
    rex-worktrees.enable = true;
    rex-hermes.enable = isDarwin;
    rex-omp-resume.directories =
      if isDarwin
      then ["~/Projects" "~/.omp/wt"]
      else ["~/workspace"];
    # Linux bundle is the only platform built here; Macs install it themselves.
    terminal-browser.enable = isLinux;

    # Optional: Add extra packages
    # packages.extraPackages = with pkgs; [ kubectl k9s ];
  };
}
