#!/usr/bin/env bash
# Shared bootstrap for Home Manager and container images; do not install Bun shims.
set -euo pipefail
action=${1:-install}
# Fresh-install version only: omp's own update.auto keeps it current afterwards.
# Keep @samuelho-dev/coordinator (ai/omp/plugins.txt) compatible with this major.
omp_version=${OMP_VERSION:-19.4.0}
if [ -e "$HOME/.local/bin/omp" ] || [ -L "$HOME/.local/bin/omp" ]; then
  if [ ! -x "$HOME/.local/bin/omp" ]; then
    echo 'omp launcher exists but cannot execute; refusing to overwrite' >&2
    exit 1
  fi
  # install never replaces a working omp; update moves it to the pinned release.
  [ "$action" = update ] || exit 0
  [ "$("$HOME/.local/bin/omp" --version 2>/dev/null || true)" != "omp/$omp_version" ] || exit 0
fi
umask 077
installer=$(mktemp "${TMPDIR:-/tmp}/omp-bootstrap.XXXXXXXXXX")
trap 'rm -f -- "$installer"' EXIT
curl -fsSL https://omp.sh/install -o "$installer"
PI_INSTALL_DIR="$HOME/.local/bin" bash "$installer" --binary --ref "v$omp_version"
[ -x "$HOME/.local/bin/omp" ] || { echo 'omp standalone binary not installed' >&2; exit 1; }
