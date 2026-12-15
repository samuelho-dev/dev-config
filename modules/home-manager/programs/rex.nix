{
  config,
  lib,
  pkgs,
  ...
}: let
  rexBinDir = "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS";
  rexLoader = ''require("dev-config")'';
  legacyRexLoader = "dofile(${builtins.toJSON "${config.xdg.configHome}/rex/dev-config.lua"})";
  resumeDirs = config.dev-config.rex-omp-resume.directories;
  prepareStack = pkgs.writeShellApplication {
    name = "jj-prepare-stack";
    runtimeInputs = [pkgs.jujutsu pkgs.jq];
    text = builtins.readFile ../../../scripts/jj-prepare-stack.sh;
  };
  # Bump the commit and hash together to update the plugin.
  rexWorktrees = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/samuelho-dev/rex-worktrees/b1ea46289c914cee6842523fae6418afbb2cae40/lua/rex-worktrees.lua";
    hash = "sha256-3Ehrj9r2NRd4EpFmMBVVmnkAa7myWhatOov9xvEDQWc=";
  };
in {
  options.dev-config.rex-worktrees.enable = lib.mkEnableOption "Rex Worktrees plugin and JJ stack preparation";
  options.dev-config.rex-hermes.enable = lib.mkEnableOption "Mac palette launcher for homelab Hermes";
  options.dev-config.rex-omp-resume.directories = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [];
    description = "Project roots where Rex may resume the standalone OMP default profile. Empty disables the rule.";
  };

  config = lib.mkIf (config.dev-config.enable && (config.dev-config.rex-worktrees.enable || config.dev-config.rex-hermes.enable || resumeDirs != [])) {
    home.sessionPath = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [rexBinDir];
    home.packages = lib.optionals config.dev-config.rex-worktrees.enable [prepareStack];

    # force: replaces the module the retired native installer wrote in place.
    xdg.configFile."rex/rex-worktrees.lua" = lib.mkIf config.dev-config.rex-worktrees.enable {
      source = rexWorktrees;
      force = true;
    };

    xdg.configFile."rex/dev-config.lua".text = ''
      ${lib.optionalString config.dev-config.rex-worktrees.enable ''
        rex.bind("ctrl+alt+w", "worktrees_open")
        ${builtins.readFile ./rex-prepare-stack.lua}
      ''}
      ${lib.optionalString (resumeDirs != []) ''
        rex.set("resume.trust.dev-config-omp", {
          command = {
            ${builtins.toJSON "${config.home.homeDirectory}/.local/bin/omp"},
            "--restore",
            rex.match.under(${builtins.toJSON "${config.home.homeDirectory}/.omp/agent/sessions"}),
          },
          dir = { ${lib.concatMapStringsSep ", " builtins.toJSON resumeDirs} },
        })
      ''}
      ${lib.optionalString config.dev-config.rex-hermes.enable ''
        rex.action{
          name = "hermes_open",
          title = "Open Hermes",
          category = "Homelab",
          run = function(ctx)
            if not ctx.client_id then error("Open Hermes requires a native client", 0) end
            -- Target this Mac's own native app on homelab (the MacBook is "Macbook", the
            -- Mac mini "Samuel's Mac Mini"), not a label shared by every personal Mac.
            -- ctx.client_id can be the CLI connection, so read the app from the home server.
            local clients, clients_err = rex.call("client.list")
            if clients_err then error(clients_err, 0) end
            local client_label
            for _, client in ipairs(clients.clients or {}) do
              local info = client.info or {}
              if info.kind == "app" and info.label and info.label ~= "" then
                if client_label and client_label ~= info.label then
                  error("Multiple native Rex apps on this Mac; cannot choose the homelab client", 0)
                end
                client_label = info.label
              end
            end
            if not client_label then error("Open Hermes requires a labelled native Rex app on this Mac", 0) end
            -- A CLI script resolves the Mac host registry even when action requests omit servers.
            local result, run_err = rex.exec({
              "${rexBinDir}/rex", "--autostart=false", "--server", "Homelab", "--client", client_label, "do", "-e", [=[
            local sessions, err = rex.call("session.list")
            if err then error(err, 0) end
            local session_id
            for _, session in ipairs(sessions.sessions or {}) do
              if session.label == "AI DEV ENV" then
                if session_id then error("Multiple AI DEV ENV sessions on homelab", 0) end
                session_id = session.session_id
              end
            end
            if not session_id then error("AI DEV ENV session not found on homelab", 0) end
            local _, attach_err = rex.call("session.attach", { session_id = session_id })
            if attach_err then error(attach_err, 0) end
            local view, view_err = rex.call("session.view", { session_id = session_id })
            if view_err then error(view_err, 0) end
            local window_id
            for _, window in ipairs(view.windows or {}) do
              if window.label == "HERMES" then
                if window_id then error("Multiple HERMES windows in AI DEV ENV", 0) end
                window_id = window.window_id
              end
            end
            if not window_id then
              local window, create_err = rex.call("session.new_window", {
                session_id = session_id,
                window_label = "HERMES",
                layout = rex.layout.block{
                  flavor = "com.superlogical.terminal.shell",
                  options = {
                    shell = "none",
                    command = {
                      "/home/admin/.nix-profile/bin/kubectl", "--context", "rex-owner@homelab",
                      "-n", "hermes", "exec", "-it", "deployment/hermes", "-c", "hermes",
                      "--", "/command/s6-setuidgid", "hermes", "env",
                      "HOME=/opt/data/home", "HERMES_HOME=/opt/data",
                      "/opt/hermes/bin/hermes", "-p", "default", "--cli",
                    },
                    exit = { on_completion = false },
                  },
                },
              })
              if create_err then error(create_err, 0) end
              window_id = window.window_id
            end
            local target = { session_id = session_id, window_id = window_id }
            -- Select through homelab: these IDs do not belong to the Mac's home server.
            rex.client.queue("session.select", target)
            return target
              ]=],
            }, { timeout = 20 })
            if run_err then error(run_err, 0) end
            if not result.ok then error(result.stderr or "Homelab Hermes launch failed", 0) end
            local target, decode_err = rex.json.decode(result.stdout)
            if decode_err then error(decode_err, 0) end
            return target
          end,
        }
      ''}
    '';

    # The rex-worktrees block is added once and then left to the user, who may
    # set roots and label in it.
    home.activation.loadRexDevConfig = lib.hm.dag.entryAfter ["linkGeneration" "bootstrapNativeTools"] ''
      init="''${REX_CONFIG:-${config.xdg.configHome}/rex/init.lua}"
      loader=${lib.escapeShellArg rexLoader}
      if [ -L "$init" ] || { [ -e "$init" ] && [ ! -f "$init" ]; }; then
        echo "Refusing to edit non-regular Rex init: $init" >&2
        exit 1
      fi
      if [ -n "''${DRY_RUN_CMD:-}" ]; then
        echo "Would add the rex-worktrees setup block and dev-config loader to $init"
      else
        ${lib.optionalString config.dev-config.rex-worktrees.enable ''
        if ! [ -f "$init" ] || ! ${pkgs.gnugrep}/bin/grep -Fxq -- '-- BEGIN rex-worktrees' "$init"; then
          mkdir -p "$(dirname "$init")"
          printf '%s\n' '-- BEGIN rex-worktrees' 'require("rex-worktrees").setup{}' '-- END rex-worktrees' >> "$init"
        fi
      ''}
        if [ -f "$init" ]; then
          ${pkgs.gnused}/bin/sed -E -i ${lib.escapeShellArg "s|^${lib.escapeRegex legacyRexLoader}$|${rexLoader}|"} "$init"
        fi
        if ! [ -f "$init" ] || ! ${pkgs.gnugrep}/bin/grep -Fxq "$loader" "$init"; then
          mkdir -p "$(dirname "$init")"
          printf '\n%s\n' "$loader" >> "$init"
        fi
      fi
    '';
  };
}
