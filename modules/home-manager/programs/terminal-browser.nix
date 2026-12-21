# terminal-browser: upstream prebuilt Chromium-in-a-terminal bundle.
#
# Installed from Nix rather than the vendor script because Rex has no system
# GTK/glib stack: autoPatchelfHook rewrites the Electron interpreter and every
# NEEDED library to store paths, and makeWrapper sets FONTCONFIG_FILE (the host
# has no /etc/fonts). The vendor script installs a distro-layout copy into
# ~/.local/share that cannot start here, and every vendor upgrade silently
# discards that hand-patched state.
#
# Consequence: do not run `terminal-browser upgrade` on this install — it
# downloads and runs the vendor script, recreating ~/.local/share/terminal-browser.
# Bump `version` + `hash` in pkgs/terminal-browser.nix instead.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.dev-config.terminal-browser;
in {
  options.dev-config.terminal-browser = {
    enable = lib.mkEnableOption "terminal-browser (real Chromium rendered in a terminal pane)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../../pkgs/terminal-browser.nix {};
      description = "terminal-browser package to install";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [cfg.package];

    # `terminal-browser setup` links agent skills straight into the package's
    # store path, so a version bump leaves the links dangling. Re-link them on
    # every activation: with no /dev/tty the skill prompt defaults to yes, and
    # apparmor/editor steps only warn on this host. The prompt reads /dev/tty,
    # not stdin, so a switch run in a terminal (a Rex block) waited on it with
    # its output hidden; setsid drops the controlling terminal.
    home.activation.terminal-browser-skills = lib.hm.dag.entryAfter ["writeBoundary"] ''
      run ${pkgs.util-linux}/bin/setsid -w ${cfg.package}/bin/terminal-browser setup </dev/null >/dev/null 2>&1 || true
    '';
  };
}
