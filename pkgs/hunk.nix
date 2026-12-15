{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
}: let
  releases = {
    aarch64-darwin = {
      target = "darwin-arm64";
      sha256 = "a54444e4dafadbe63ef2221a4d91acadd9ff9ff67171bec88a6bd2f67b8d5543";
    };
    aarch64-linux = {
      target = "linux-arm64";
      sha256 = "6319b0120bb9f621ee8ee3d919d20f0f4af382e21ed675c10da59366c5f3b8e3";
    };
    x86_64-linux = {
      target = "linux-x64";
      sha256 = "3ed9ab4b5ad7fa6f29a0d49256b6026968ed54fb756e224ed7dc392ce1ac52c0";
    };
  };
  inherit (releases.${stdenv.hostPlatform.system}) target sha256;
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "hunk";
    version = "0.26.0";

    src = fetchurl {
      url = "https://github.com/modem-dev/hunk/releases/download/v${finalAttrs.version}/hunkdiff-${target}.tar.gz";
      inherit sha256;
    };

    nativeBuildInputs = [makeWrapper] ++ lib.optionals stdenv.hostPlatform.isLinux [autoPatchelfHook];
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true; # The compiled Bun executable embeds the application.

    installPhase = ''
      runHook preInstall
      install -Dm755 hunk "$out/bin/hunk"
      cp -r skills "$out/skills"
      wrapProgram "$out/bin/hunk" --set HUNK_INSTALL_SOURCE nix
      # Hunk's patch flow relaunches the CLI under this alternate name.
      ln -s hunk "$out/bin/hunkdiff"
      runHook postInstall
    '';

    meta = {
      description = "Terminal diff viewer for Git and Jujutsu changes";
      homepage = "https://www.hunk.dev/";
      license = lib.licenses.mit;
      mainProgram = "hunk";
      platforms = builtins.attrNames releases;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
