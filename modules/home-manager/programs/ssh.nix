{
  config,
  lib,
  pkgs,
  ...
}: {
  options.dev-config.ssh = {
    enable = lib.mkEnableOption "SSH configuration with 1Password agent";

    onePasswordAgent = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true; # Enable 1Password SSH agent
        description = "Use 1Password SSH agent for authentication and signing";
      };

      socketPath = lib.mkOption {
        type = lib.types.str;
        default =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
          else "~/.1password/agent.sock";
        description = ''
          Path to 1Password SSH agent socket.
          macOS: ~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock
          Linux: ~/.1password/agent.sock
        '';
      };

      keys = lib.mkOption {
        type = lib.types.listOf (lib.types.attrsOf lib.types.str);
        default = [];
        example = [
          {
            vault = "Dev";
            item = "GitHub SSH Key";
          }
        ];
        description = ''
          `[[ssh-keys]]` entries for ~/.config/1Password/ssh/agent.toml. Without this file the
          agent only serves keys from the Personal, Private or Employee vault.
          https://www.1password.dev/ssh/agent/config/
        '';
      };
    };
  };

  config = lib.mkIf config.dev-config.ssh.enable {
    xdg.configFile."1Password/ssh/agent.toml" = lib.mkIf (config.dev-config.ssh.onePasswordAgent.enable && config.dev-config.ssh.onePasswordAgent.keys != []) {
      source = (pkgs.formats.toml {}).generate "agent.toml" {ssh-keys = config.dev-config.ssh.onePasswordAgent.keys;};
    };

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;

      # SSH config blocks using the modern `settings` API (home-manager 26.05+).
      # Keys are OpenSSH directive names (HostName, User, ForwardAgent, ...) written
      # directly — no camelCase aliases, no `extraOptions`.
      settings = {
        # Wildcard block: 1Password SSH agent for all connections
        "*" = lib.mkMerge [
          {
            ForwardAgent = false;
          }
          (lib.mkIf config.dev-config.ssh.onePasswordAgent.enable {
            IdentityAgent = ''"${config.dev-config.ssh.onePasswordAgent.socketPath}"'';
          })
        ];

        "github.com" = {
          HostName = "github.com";
          User = "git";
          ForwardAgent = false; # Security best practice: disable agent forwarding
          # Uses 1Password SSH agent from wildcard block (no identitiesOnly restriction)
        };
      };
    };
  };
}
