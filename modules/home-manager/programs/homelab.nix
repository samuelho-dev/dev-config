{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dev-config.homelab;

  opServiceAccountTokenPath =
    if (config ? sops) && (config.sops.secrets ? "op/service_account_token")
    then config.sops.secrets."op/service_account_token".path
    else null;

  header = "# Managed by dev-config (dev-config.homelab). Regenerated on every home-manager switch.";

  # homelab-ts authenticates by tailnet identity through the Tailscale operator proxy, so it needs no
  # secret ("unused" is the operator's placeholder). admin@homelab is the Talos-issued admin cert over LAN.
  kubeconfigTemplate = pkgs.writeText "homelab-kubeconfig.tpl" ''
    ${header}
    apiVersion: v1
    kind: Config
    current-context: homelab-ts
    clusters:
      - name: homelab-ts
        cluster:
          server: https://tailscale-operator-homelab.taile99f5b.ts.net
      - name: homelab
        cluster:
          server: https://192.168.1.89:6443
          certificate-authority-data: {{ op://Dev/homelab/BEELINK_CP/caData }}
    users:
      - name: tailscale-auth
        user:
          token: unused
      - name: admin@homelab
        user:
          client-certificate-data: {{ op://Dev/homelab/BEELINK_CP/certData }}
          client-key-data: {{ op://Dev/homelab/BEELINK_CP/keyData }}
    contexts:
      - name: homelab-ts
        context:
          cluster: homelab-ts
          user: tailscale-auth
          # argocd --core reads its namespace from the current kube context.
          namespace: argocd
      - name: admin@homelab
        context:
          cluster: homelab
          user: admin@homelab
  '';

  # What `argocd login --core` writes: the CLI talks to the cluster through the kube context, so it
  # needs no Argo CD server login or token.
  argocdCoreConfig = pkgs.writeText "argocd-core-config" ''
    contexts:
      - name: kubernetes
        server: kubernetes
        user: kubernetes
    current-context: kubernetes
    servers:
      - server: kubernetes
        core: true
    users:
      - name: kubernetes
  '';

  talosconfigTemplate = pkgs.writeText "homelab-talosconfig.tpl" ''
    ${header}
    {{ op://Dev/homelab/BEELINK_CP/talosconfig }}
  '';
in {
  options.dev-config.homelab.enable = lib.mkEnableOption "homelab kubeconfig, talosconfig and argocd core config, with secrets resolved from 1Password at activation";

  config = lib.mkIf cfg.enable {
    # Kept beside ~/.kube/config (which Docker Desktop and `kubectl config` write) rather than replacing it;
    # kubectl merges the list and skips missing files.
    home.sessionVariables.KUBECONFIG = "$HOME/.kube/config:$HOME/.kube/homelab.yaml";

    home.activation.generateHomelabConfig = lib.hm.dag.entryAfter ["sops-nix"] ''
      mkdir -p "$HOME/.kube" "$HOME/.talos" "$HOME/.config/argocd"

      # Seed only: `argocd login` writes this file, so later logins and contexts are kept.
      if [ ! -e "$HOME/.config/argocd/config" ]; then
        install -m 600 ${argocdCoreConfig} "$HOME/.config/argocd/config"
      fi

      # Keep a one-time copy of a hand-made talosconfig before dev-config takes it over.
      TALOSCONFIG_FILE="$HOME/.talos/config"
      if [ -s "$TALOSCONFIG_FILE" ] && ! grep -qF ${lib.escapeShellArg header} "$TALOSCONFIG_FILE" \
         && [ ! -e "$TALOSCONFIG_FILE.pre-dev-config" ]; then
        cp -p "$TALOSCONFIG_FILE" "$TALOSCONFIG_FILE.pre-dev-config"
      fi

      for pair in "${kubeconfigTemplate}:$HOME/.kube/homelab.yaml" "${talosconfigTemplate}:$TALOSCONFIG_FILE"; do
        tpl="''${pair%%:*}"
        dest="''${pair#*:}"
        TMP="$(mktemp "$dest.XXXXXX")"
        if [ -f "${toString opServiceAccountTokenPath}" ] \
           && OP_SERVICE_ACCOUNT_TOKEN="$(cat ${toString opServiceAccountTokenPath})" \
              ${pkgs._1password-cli}/bin/op inject --in-file "$tpl" --out-file "$TMP" --force >/dev/null; then
          chmod 600 "$TMP"
          mv -f "$TMP" "$dest"
        else
          rm -f "$TMP"
          echo "dev-config.homelab: could not resolve $dest from 1Password; left it unchanged" >&2
        fi
      done
    '';
  };
}
