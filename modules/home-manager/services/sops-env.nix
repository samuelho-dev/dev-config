{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dev-config.sops-env;

  # 1Password item for AI service keys (Dev / "ai").
  onePassAiItemId = cfg.onePasswordItemId;
  onePassAiVault = cfg.onePasswordVault;

  # Get 1Password service account token path from sops (guarded for non-sops configs)
  opServiceAccountTokenPath =
    if (config ? sops) && (config.sops.secrets ? "op/service_account_token")
    then config.sops.secrets."op/service_account_token".path
    else null;

  # Activation-time generator for ~/.config/sops-nix/load-env.sh.
  #
  # Runs AFTER sops-nix decrypts the op service-account token. It resolves the AI keys ONCE here
  # (a single `op` call) and bakes them in as literal exports, so the file that ~/.zshenv sources on
  # every shell does ZERO network/`op` work — sourcing it is ~1ms instead of ~1s. Re-run
  # `home-manager switch` (or `darwin-rebuild switch`) to refresh the keys.
  generateLoadEnvScript = ''
    LOAD_ENV_FILE="$HOME/.config/sops-nix/load-env.sh"
    mkdir -p "$(dirname "$LOAD_ENV_FILE")"

    # Resolve the op CLI: PATH first, then common install locations (op is usually Homebrew's, which
    # may not be on the activation PATH).
    OP_BIN="$(command -v op 2>/dev/null || true)"
    if [ -z "$OP_BIN" ]; then
      for candidate in /opt/homebrew/bin/op /usr/local/bin/op; do
        [ -x "$candidate" ] && { OP_BIN="$candidate"; break; }
      done
    fi

    TMP="$(mktemp "$LOAD_ENV_FILE.XXXXXX")"

    # Static prelude: header + the service-account token (read from its sops file at shell time, so the
    # token itself is never copied into this generated file).
    {
      printf '%s\n' "# AI service API keys for 1Password vault '${onePassAiVault}', item ${onePassAiItemId}."
      printf '%s\n' "# RESOLVED ONCE at Home Manager activation and baked in as literals below."
      printf '%s\n' "# Sourced from ~/.zshenv on EVERY shell, so it stays cheap: no per-shell 'op' calls."
      printf '%s\n' "# Refresh the keys by re-running: home-manager switch (or darwin-rebuild switch)."
      printf '%s\n' ""
      printf '%s\n' 'if [ -f "${opServiceAccountTokenPath}" ]; then'
      printf '%s\n' '  export OP_SERVICE_ACCOUNT_TOKEN="$(cat ${opServiceAccountTokenPath})"'
      printf '%s\n' 'fi'
      printf '%s\n' ""
    } > "$TMP"

    # Resolve AI keys in ONE op call and append only non-empty, non-placeholder exports.
    KEYS_OK=0
    if [ -n "$OP_BIN" ] && [ -f "${opServiceAccountTokenPath}" ]; then
      if OP_SERVICE_ACCOUNT_TOKEN="$(cat ${opServiceAccountTokenPath})" \
         "$OP_BIN" item get ${lib.escapeShellArg onePassAiItemId} --vault ${lib.escapeShellArg onePassAiVault} --format json \
           --fields label=ANTHROPIC_API_KEY,label=OPENAI_API_KEY,label=GOOGLE_AI_STUDIO_KEY,label=LITELLM_KEY,label=LITELLM_CLIENT_KEY,label=OPENROUTER_API_KEY,label=HINDSIGHT_API_TOKEN \
           --reveal 2>/dev/null \
         | ${pkgs.jq}/bin/jq -r '
             def field($label): first(.[] | select(.label == $label).value) // "";
             def export($env; $label):
               field($label) as $value
               | select($value != "" and ($value | startswith("PLACEHOLDER_") | not))
               | "export \($env)=" + ($value | @sh);
             export("ANTHROPIC_API_KEY"; "ANTHROPIC_API_KEY"),
             export("OPENAI_API_KEY"; "OPENAI_API_KEY"),
             export("GOOGLE_AI_API_KEY"; "GOOGLE_AI_STUDIO_KEY"),
             export("LITELLM_MASTER_KEY"; "LITELLM_KEY"),
             export("LITELLM_API_KEY"; "LITELLM_CLIENT_KEY"),
             export("OPENROUTER_API_KEY"; "OPENROUTER_API_KEY"),
             export("HINDSIGHT_API_TOKEN"; "HINDSIGHT_API_TOKEN")
           ' >> "$TMP" 2>/dev/null \
         && grep -q '^export ANTHROPIC_API_KEY=' "$TMP"; then
        KEYS_OK=1
      fi
    fi

    if [ "$KEYS_OK" = 1 ]; then
      chmod 600 "$TMP"
      mv -f "$TMP" "$LOAD_ENV_FILE"
    else
      rm -f "$TMP"
      echo "dev-config.sops-env: could not resolve AI keys at activation (op missing, or vault/item unreachable); left existing $LOAD_ENV_FILE unchanged" >&2
    fi
  '';

  # One plaintext login per Linear workspace (same keys as the linear-* MCP servers), so
  # `linear --workspace <slug>` never touches the Keychain. Slug = workspace URL key.
  linearCredentialsTemplate = pkgs.writeText "linear-credentials.toml.tpl" ''
    default = 'samuelho'
    samuelho = '{{ op://Dev/Linear/MCP_API_KEY }}'
    creativetoolkits = '{{ op://Creativetoolkits/Linear/credential }}'
    audiospacelive = '{{ op://Audiospace/Linear/API_KEY }}'
  '';
  # Token: the sops file on the Macs, else the pod's OP_SERVICE_ACCOUNT_TOKEN (Rex). Neither: skip.
  generateLinearCredentials = ''
    LINEAR_OP_TOKEN="${lib.optionalString (opServiceAccountTokenPath != null) "$(cat ${opServiceAccountTokenPath} 2>/dev/null || true)"}"
    LINEAR_OP_TOKEN="''${LINEAR_OP_TOKEN:-''${OP_SERVICE_ACCOUNT_TOKEN:-}}"
    if [ -n "$LINEAR_OP_TOKEN" ]; then
      LINEAR_CREDENTIALS="''${XDG_CONFIG_HOME:-$HOME/.config}/linear/credentials.toml"
      mkdir -p "$(dirname "$LINEAR_CREDENTIALS")"
      TMP="$(mktemp "$LINEAR_CREDENTIALS.XXXXXX")"
      if OP_SERVICE_ACCOUNT_TOKEN="$LINEAR_OP_TOKEN" \
         ${pkgs._1password-cli}/bin/op inject --force -i ${linearCredentialsTemplate} -o "$TMP" >/dev/null 2>&1; then
        chmod 600 "$TMP"
        mv -f "$TMP" "$LINEAR_CREDENTIALS"
      else
        rm -f "$TMP"
        echo "dev-config.sops-env: could not resolve Linear keys; left existing $LINEAR_CREDENTIALS unchanged" >&2
      fi
    fi
    unset LINEAR_OP_TOKEN
  '';
in {
  options.dev-config.sops-env = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Load the 1Password service-account token from sops-nix and generate a
        mode-0600 shell script with AI service API keys at Home Manager activation.
        Shells source the generated file; they do not fetch keys from 1Password.

        This combines:
        - Encrypted bootstrap token storage: OP_SERVICE_ACCOUNT_TOKEN via sops-nix
        - Centralized AI keys: 1Password Dev vault, item "ai"
        - Activation-time loading: one `op item get` per Home Manager activation
        Environment variables set when their 1Password values are non-empty and non-placeholder:
        - OP_SERVICE_ACCOUNT_TOKEN (from sops-nix for non-interactive op CLI)
        - ANTHROPIC_API_KEY (from 1Password vault)
        - OPENAI_API_KEY (from 1Password vault)
        - GOOGLE_AI_API_KEY (from 1Password vault)
        - LITELLM_MASTER_KEY (from 1Password vault)
        - LITELLM_API_KEY (1Password LITELLM_CLIENT_KEY, application client credential)
        - OPENROUTER_API_KEY (from 1Password vault)
        - HINDSIGHT_API_TOKEN (from 1Password vault)
      '';
    };

    onePasswordItemId = lib.mkOption {
      type = lib.types.str;
      default = "ai";
      description = "1Password item title for AI service keys";
    };

    onePasswordVault = lib.mkOption {
      type = lib.types.str;
      default = "Dev";
      description = ''
        1Password vault holding the AI keys item.
        The service-account `op` CLI requires a vault query for `item get`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.sessionVariables = {
      LITELLM_BASE_URL = "https://litellm.samuelho.space/v1";
      # Homelab Hindsight NodePort on the tailnet (ai-dev-env hindsight chart); omp reads this env.
      HINDSIGHT_API_URL = "http://homelab-cp.taile99f5b.ts.net:31888";
    };
    # Generate load-env.sh at activation time (after sops-nix decrypts secrets)
    home.activation.generateLoadEnv = lib.hm.dag.entryAfter ["sops-nix"] generateLoadEnvScript;
    home.activation.generateLinearCredentials = lib.hm.dag.entryAfter ["sops-nix"] generateLinearCredentials;

    # Source the script in shell initialization
    # Using programs.zsh.envExtra which runs in .zshenv (before .zshrc)
    programs.zsh.envExtra =
      ''
        # Source activation-generated AI keys and the sops-nix bootstrap token
        if [ -f "$HOME/.config/sops-nix/load-env.sh" ]; then
          source "$HOME/.config/sops-nix/load-env.sh"
        fi
      ''
      + lib.optionalString (opServiceAccountTokenPath != null) ''
        # Terminals restore tabs before sops-nix mounts its secrets RAM disk (~30 s after login), so
        # load-env.sh found no token; without it each `op` call in a tty-less agent shell gets its own
        # 1Password prompt. Export it before the first command run once it exists.
        if [ -z "''${OP_SERVICE_ACCOUNT_TOKEN:-}" ]; then
          autoload -Uz add-zsh-hook
          _dev_config_op_token() {
            [ -f "${opServiceAccountTokenPath}" ] || return
            export OP_SERVICE_ACCOUNT_TOKEN="$(<"${opServiceAccountTokenPath}")"
            add-zsh-hook -d preexec _dev_config_op_token
          }
          add-zsh-hook preexec _dev_config_op_token
        fi
      '';

    # Also support bash
    programs.bash.bashrcExtra = ''
      # Source activation-generated AI keys and the sops-nix bootstrap token
      if [ -f "$HOME/.config/sops-nix/load-env.sh" ]; then
        source "$HOME/.config/sops-nix/load-env.sh"
      fi
    '';
  };
}
