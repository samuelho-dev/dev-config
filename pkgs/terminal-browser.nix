# Upstream prebuilt Electron bundle (zenbu-labs terminal-browser).
#
# The vendor ships a tarball with a distro glibc/GTK layout; this host has no
# system GTK stack (Nix-only Talos), so the interpreter and every NEEDED
# library get rewritten to store paths by autoPatchelfHook. That replaces the
# manual patchelf repair previously applied by hand to ~/.local/share.
#
# Consequence of installing from the store: `terminal-browser upgrade` and the
# vendor install script no longer own this install (they write to
# ~/.local/share/terminal-browser). Bump `version` here instead.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  makeFontsConf,
  dejavu_fonts,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libpulseaudio,
  libxkbcommon,
  mesa,
  nspr,
  nss,
  pango,
  systemd,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxcb,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "terminal-browser";
  version = "0.16.6";

  src = fetchurl {
    url = "https://terminal-browser.sh/install/dl/stable/v${finalAttrs.version}/terminal-browser-linux-x64.tar.gz";
    hash = "sha256-JEgdW1zglhOWpoC4ZA5qqCUVRO4IMfsq+yHna+rY0NU=";
  };

  # Tarball has one top-level directory holding bin/, electron/, cli/, ...
  sourceRoot = "terminal-browser";

  nativeBuildInputs = [autoPatchelfHook makeWrapper];

  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libGL
    libpulseaudio
    libxkbcommon
    mesa
    nspr
    nss
    pango
    systemd
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxcb
  ];

  dontBuild = true;
  dontStrip = true;

  # chrome-sandbox needs setuid root, which the store cannot express; Chromium
  # then falls back to its unprivileged user-namespace sandbox (what the
  # previous hand-patched install already did).
  installPhase = ''
    runHook preInstall
    cp -r . "$out"
    runHook postInstall
  '';

  # bin/terminal-browser resolves ROOT from its own path and execs
  # $ROOT/electron/pixel, so keeping the tree at $out root keeps it working.
  postFixup = ''
    wrapProgram "$out/bin/terminal-browser" \
      --set FONTCONFIG_FILE "${
      makeFontsConf {fontDirectories = [dejavu_fonts];}
    }"
  '';

  meta = {
    description = "Real Chromium browser rendered inside a terminal pane";
    homepage = "https://terminal-browser.com/";
    license = lib.licenses.unfree;
    platforms = ["x86_64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
})
