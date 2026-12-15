{
  config,
  lib,
  pkgs,
  inputs ? {},
  ...
}: let
  cfg = config.dev-config.omp;
  pluginsFileSrc =
    if inputs ? dev-config
    then "${inputs.dev-config}/ai/omp/plugins.txt"
    else ../../../ai/omp/plugins.txt;
  rulesFileSrc =
    if inputs ? dev-config
    then "${inputs.dev-config}/ai/omp/RULES.md"
    else ../../../ai/omp/RULES.md;
  applyPluginsScriptSrc =
    if inputs ? dev-config
    then "${inputs.dev-config}/ai/omp/apply-plugins.sh"
    else ../../../ai/omp/apply-plugins.sh;
in {
  options.dev-config.omp = {
    enable = lib.mkEnableOption "Oh My Pi (omp) coding-agent CLI";

    autolearn.enable = lib.mkEnableOption "OMP autolearn, which writes machine-local managed skills (off: lessons land as reviewed repo skills)";

    hindsight = {
      enable = lib.mkEnableOption "Set the writable OMP memory backend to Hindsight at activation";

      apiUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Hindsight API URL written to OMP's config at activation. Null leaves it
          to the environment (the Rex pod sets an in-cluster URL); without either,
          OMP falls back to http://localhost:8888.
        '';
      };
    };

    obsidian = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install pi-obsidian and publish a headless Obsidian vault config for OMP.";
      };

      vaultPath = lib.mkOption {
        type = lib.types.str;
        default = "$HOME/Obsidian/Main";
        description = "Filesystem path exposed to pi-obsidian as the default vault.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.file = {
      ".omp/agent/RULES.md".source = rulesFileSrc;
      ".omp/agent/prompts/plan-reviewable-tasks.md".source = ../../../ai/omp/prompts/plan-reviewable-tasks.md;
      ".omp/agent/prompts/review-task-inbox.md".source = ../../../ai/omp/prompts/review-task-inbox.md;
      ".omp/agent/prompts/triage-open-work.md".source = ../../../ai/omp/prompts/triage-open-work.md;
    };

    # The shared bootstrap owns the standalone CLI; plugins follow only after it succeeds.
    home.activation.installOmpPlugins = lib.hm.dag.entryAfter ["bootstrapNativeTools"] ''
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        PATH="$HOME/.local/bin:${config.home.path}/bin:$PATH" \
          OMP_PLUGINS_FILE=${pluginsFileSrc} \
          OMP_OBSIDIAN_ENABLED=${
        if cfg.obsidian.enable
        then "true"
        else "false"
      } \
          ${pkgs.bash}/bin/bash ${applyPluginsScriptSrc}
      fi
    '';

    home.activation.configureOmpHindsight = lib.mkIf cfg.hindsight.enable (
      lib.hm.dag.entryAfter ["bootstrapNativeTools"] ''
        if [ -z "''${DRY_RUN_CMD:-}" ]; then
          PATH="$HOME/.local/bin:${config.home.path}/bin:$PATH" \
            omp config set memory.backend hindsight
          ${lib.optionalString (cfg.hindsight.apiUrl != null) ''
          PATH="$HOME/.local/bin:${config.home.path}/bin:$PATH" \
            omp config set hindsight.apiUrl ${lib.escapeShellArg cfg.hindsight.apiUrl}
        ''}
        fi
      ''
    );

    home.activation.configureOmpAutolearn = lib.hm.dag.entryAfter ["bootstrapNativeTools"] ''
      if [ -z "''${DRY_RUN_CMD:-}" ]; then
        PATH="$HOME/.local/bin:${config.home.path}/bin:$PATH" \
          omp config set autolearn.enabled ${lib.boolToString cfg.autolearn.enable}
      fi
    '';

    home.activation.configureObsidianVault = lib.mkIf cfg.obsidian.enable (
      lib.hm.dag.entryAfter ["writeBoundary"] ''
        if [ -z "''${DRY_RUN_CMD:-}" ]; then
          VAULT_PATH="${cfg.obsidian.vaultPath}"
          mkdir -p "$HOME/.config/obsidian" "$VAULT_PATH"
          if [ ! -e "$HOME/.config/obsidian/obsidian.json" ]; then
            ${pkgs.jq}/bin/jq -n --arg path "$VAULT_PATH" \
              '{vaults:{main:{path:$path,ts:0,open:true}}}' \
              > "$HOME/.config/obsidian/obsidian.json"
          fi
        fi
      ''
    );
  };
}
