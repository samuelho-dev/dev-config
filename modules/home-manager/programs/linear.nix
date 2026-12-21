{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dev-config.linear;

  opServiceAccountTokenPath =
    if (config ? sops) && (config.sops.secrets ? "op/service_account_token")
    then config.sops.secrets."op/service_account_token".path
    else null;

  # One plaintext login per Linear workspace (same keys as the linear-* MCP servers), so
  # `linear --workspace <slug>` never touches the Keychain. Slug = workspace URL key.
  credentialsTemplate = pkgs.writeText "linear-credentials.toml.tpl" ''
    default = 'samuelho'
    samuelho = '{{ op://Dev/Linear/MCP_API_KEY }}'
    creativetoolkits = '{{ op://Creativetoolkits/Linear/credential }}'
    audiospacelive = '{{ op://Audiospace/Linear/API_KEY }}'
  '';
in {
  options.dev-config.linear.enable = lib.mkEnableOption "linear CLI logins for every Linear workspace";

  # Token: the sops file on the Macs, else the pod's OP_SERVICE_ACCOUNT_TOKEN (Rex). Neither
  # (Rex's init container): keep the existing file.
  config.home.activation.generateLinearCredentials = lib.mkIf cfg.enable (lib.hm.dag.entryAfter ["sops-nix"] ''
    LINEAR_OP_TOKEN="${lib.optionalString (opServiceAccountTokenPath != null) "$(cat ${opServiceAccountTokenPath} 2>/dev/null || true)"}"
    LINEAR_OP_TOKEN="''${LINEAR_OP_TOKEN:-''${OP_SERVICE_ACCOUNT_TOKEN:-}}"
    if [ -n "$LINEAR_OP_TOKEN" ]; then
      LINEAR_CREDENTIALS="''${XDG_CONFIG_HOME:-$HOME/.config}/linear/credentials.toml"
      mkdir -p "$(dirname "$LINEAR_CREDENTIALS")"
      TMP="$(mktemp "$LINEAR_CREDENTIALS.XXXXXX")"
      if OP_SERVICE_ACCOUNT_TOKEN="$LINEAR_OP_TOKEN" \
         ${pkgs._1password-cli}/bin/op inject --force -i ${credentialsTemplate} -o "$TMP" >/dev/null 2>&1; then
        chmod 600 "$TMP"
        mv -f "$TMP" "$LINEAR_CREDENTIALS"
      else
        rm -f "$TMP"
        echo "dev-config.linear: could not resolve Linear keys; left existing $LINEAR_CREDENTIALS unchanged" >&2
      fi
    fi
    unset LINEAR_OP_TOKEN
  '');
}
