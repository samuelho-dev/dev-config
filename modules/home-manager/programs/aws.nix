{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dev-config.aws;

  opServiceAccountTokenPath =
    if (config ? sops) && (config.sops.secrets ? "op/service_account_token")
    then config.sops.secrets."op/service_account_token".path
    else null;

  header = "# Managed by dev-config (dev-config.aws). Regenerated on every home-manager switch.";

  # The CLI names non-default profiles "profile <name>" in config, but plain "<name>" in credentials.
  configFile = pkgs.writeText "aws-config" (lib.concatStringsSep "\n" ([header]
    ++ lib.mapAttrsToList (name: p: ''
      [${lib.optionalString (name != "default") "profile "}${name}]
      region = ${p.region}
    '')
    cfg.profiles));

  # op inject template: only 1Password references, never secret values, reach the Nix store.
  credentialsTemplate = pkgs.writeText "aws-credentials.tpl" (lib.concatStringsSep "\n" ([header]
    ++ lib.mapAttrsToList (name: p: ''
      [${name}]
      aws_access_key_id = {{ ${p.accessKeyId} }}
      aws_secret_access_key = {{ ${p.secretAccessKey} }}
    '')
    cfg.profiles));
in {
  options.dev-config.aws = {
    enable = lib.mkEnableOption "AWS CLI profiles resolved from 1Password at activation";

    profiles = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          region = lib.mkOption {type = lib.types.str;};
          accessKeyId = lib.mkOption {
            type = lib.types.str;
            description = "op:// reference to the access key ID.";
          };
          secretAccessKey = lib.mkOption {
            type = lib.types.str;
            description = "op:// reference to the secret access key.";
          };
        };
      });
      default = {};
    };
  };

  config = lib.mkIf cfg.enable {
    # Resolved once per switch like sops-env's load-env.sh; rotate a key in 1Password, then re-switch.
    home.activation.generateAwsConfig = lib.hm.dag.entryAfter ["sops-nix"] ''
      AWS_DIR="$HOME/.aws"
      mkdir -p "$AWS_DIR"

      # Keep a one-time copy of hand-made files before dev-config takes them over.
      for f in config credentials; do
        if [ -f "$AWS_DIR/$f" ] && ! grep -qF ${lib.escapeShellArg header} "$AWS_DIR/$f" \
           && [ ! -e "$AWS_DIR/$f.pre-dev-config" ]; then
          cp -p "$AWS_DIR/$f" "$AWS_DIR/$f.pre-dev-config"
        fi
      done

      install -m 600 ${configFile} "$AWS_DIR/config"

      TMP="$(mktemp "$AWS_DIR/credentials.XXXXXX")"
      if [ -f "${toString opServiceAccountTokenPath}" ] \
         && OP_SERVICE_ACCOUNT_TOKEN="$(cat ${toString opServiceAccountTokenPath})" \
            ${pkgs._1password-cli}/bin/op inject --in-file ${credentialsTemplate} --out-file "$TMP" --force >/dev/null; then
        chmod 600 "$TMP"
        mv -f "$TMP" "$AWS_DIR/credentials"
      else
        rm -f "$TMP"
        echo "dev-config.aws: could not resolve AWS keys from 1Password; left existing $AWS_DIR/credentials unchanged" >&2
      fi
    '';
  };
}
