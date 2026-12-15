{pkgs}: let
  source = builtins.fetchTree {
    type = "github";
    owner = "Mic92";
    repo = "direnv-instant";
    rev = "ff0abd82a56c116c11e1b06e6064ac1df3a673f8";
    narHash = "sha256-HsTja5jzl1SkEKfqIkVJvqJwVLOHR1ItbIO4CTGLbhw=";
  };
in
  (pkgs.callPackage (source.outPath + "/default.nix") {}).overrideAttrs (old: {
    pname = "direnv-instant-pilot";
    patches = (old.patches or []) ++ [./direnv-instant-fresh-exports.patch];
    postInstall =
      old.postInstall
      + ''
        mv "$out/bin/direnv-instant" "$out/bin/direnv-instant-pilot"
      '';
    meta = old.meta // {mainProgram = "direnv-instant-pilot";};
  })
