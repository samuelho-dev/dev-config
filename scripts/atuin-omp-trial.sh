#!/usr/bin/env bash
set -euo pipefail
umask 077

# The trial never uses the ordinary shell’s Atuin config, database, key, or daemon.
for name in "${!ATUIN_@}"; do unset "$name"; done
unset PI_CODING_AGENT_DIR PI_CONFIG_DIR OMP_PROFILE
export ATUIN_HOME="${XDG_STATE_HOME:-$HOME/.local/state}/dev-config/atuin-omp-trial"
[[ $ATUIN_HOME == /* ]] || { printf '%s\n' 'The Atuin trial needs an absolute state directory.' >&2; exit 1; }
export ATUIN_AUTO_SYNC=false ATUIN_DAEMON__ENABLED=false ATUIN_OUTPUT__ENABLED=false ATUIN_SECRETS_FILTER=true
ATUIN_SESSION=$(atuin uuid)
export ATUIN_SESSION

case "${1-}" in
  --history)
    [[ $# -le 2 ]] || exit 2
    exec atuin search --author omp -- "${2-}" ;;
  --setup) [[ $# == 1 ]] || exit 2 ;;
  '') [[ $# == 0 ]] || exit 2 ;;
  *) printf '%s\n' 'Usage: atuin-omp-trial [--setup | --history [QUERY]]' >&2; exit 2 ;;
esac

agent_dir="$HOME/.omp/profiles/atuin-trial/agent"
hook="$agent_dir/extensions/atuin.ts"
if [[ ! -e $hook && ! -L $hook ]]; then
  PI_CODING_AGENT_DIR="$agent_dir" atuin hook install omp
fi
if [[ $# == 0 ]]; then
  exec "$HOME/.local/bin/omp" --profile atuin-trial
fi
