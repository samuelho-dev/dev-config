#!/usr/bin/env sh
# Install the canonical OMP plugin list on workstations and container runtimes.
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
PLUGINS_FILE="${OMP_PLUGINS_FILE:-$SCRIPT_DIR/plugins.txt}"
PLUGIN_DIR="$HOME/.omp/plugins/node_modules"

if ! command -v omp >/dev/null 2>&1; then
  echo "omp-plugins: omp not found; skipping" >&2
  exit 0
fi
if [ ! -f "$PLUGINS_FILE" ]; then
  echo "omp-plugins: no plugin list at $PLUGINS_FILE; skipping" >&2
  exit 0
fi

while IFS= read -r plugin; do
  [ -n "$plugin" ] || continue
  [ "$plugin" != pi-obsidian ] || [ "${OMP_OBSIDIAN_ENABLED:-true}" = true ] || continue
  plugin_name=${plugin%@*}
  [ -n "$plugin_name" ] || plugin_name=$plugin # scoped name without a version (@scope/name)
  wanted=${plugin#"$plugin_name"}; wanted=${wanted#@}
  if [ -f "$PLUGIN_DIR/$plugin_name/package.json" ]; then
    # Unpinned entries stay as installed; pinned ones reinstall when the version differs.
    [ -n "$wanted" ] || continue
    installed=$(grep -o '"version": *"[^"]*"' "$PLUGIN_DIR/$plugin_name/package.json" | head -1 | sed 's/.*"\([^"]*\)"$/\1/')
    [ "$installed" != "$wanted" ] || continue
  fi

  echo "omp-plugins: installing $plugin"
  omp install "$plugin" >/dev/null
done < "$PLUGINS_FILE"
