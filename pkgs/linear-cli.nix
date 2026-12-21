{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
}: let
  releases = {
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-cy28qPfYiAReyVlbThLM6u/hPdNk0hrvSwbe9TCkHF4=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-KjbHdl1Sa+xqCZIr76kM5R5A/zcm5jHxSY+bsCpYLkk=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-gnu";
      hash = "sha256-4yjIw1o80PHXhDo9AYimiRMwuxyuL3CaodAMFv6e2Do=";
    };
    x86_64-linux = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-XihH3p3fnM8WUHGornsLE+Nmvbw3uhH3awBk9BYNmcQ=";
    };
  };
  inherit (releases.${stdenv.hostPlatform.system}) target hash;
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "linear-cli";
    version = "4.3.0";

    src = fetchurl {
      url = "https://github.com/schpet/linear-cli/releases/download/v${finalAttrs.version}/linear-${target}.tar.xz";
      inherit hash;
    };

    nativeBuildInputs = [makeWrapper] ++ lib.optionals stdenv.hostPlatform.isLinux [autoPatchelfHook];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [stdenv.cc.cc.lib];
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 linear "$out/bin/linear"
      # Rex exports LINEAR_API_KEY (Projects) for its MCP renderer; it would override every
      # workspace login and reject --workspace. ponytail: an explicit LINEAR_API_KEY is
      # ignored too while the credentials file exists; run the unwrapped binary for that.
      wrapProgram "$out/bin/linear" --run 'if [ -f "''${XDG_CONFIG_HOME:-$HOME/.config}/linear/credentials.toml" ]; then unset LINEAR_API_KEY; fi'
      runHook postInstall
    '';

    meta = {
      description = "Linear issue tracker CLI with per-workspace logins";
      homepage = "https://github.com/schpet/linear-cli";
      license = lib.licenses.isc;
      mainProgram = "linear";
      platforms = builtins.attrNames releases;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
