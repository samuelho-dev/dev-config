#!/usr/bin/env bash
# Shared bootstrap for Home Manager and container images; do not install Bun shims.
set -euo pipefail
action=${1:-install}
# Pinned: @samuelho-dev/coordinator@0.3.0-beta.17 (ai/omp/plugins.txt) is built against
# omp 18.x, and omp 19.0.0 removed the component API it imports, so a fresh install of
# the latest omp fails installOmpPlugins. Bump together with a compatible coordinator.
omp_version=${OMP_VERSION:-18.22.2}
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
