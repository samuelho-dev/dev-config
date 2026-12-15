#!/usr/bin/env bash
set -euo pipefail

flake=${1:-.}
for profile in samuelho rex work; do
  drv=$(nix eval --no-write-lock-file --raw "$flake#homeConfigurations.$profile.activationPackage.drvPath")
  printf '%s: %s\n' "$profile" "$drv"
done
