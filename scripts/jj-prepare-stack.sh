#!/usr/bin/env bash
set -euo pipefail

fail() { printf '%s\n' "$*" >&2; exit 1; }
usage() {
  printf '%s\n' 'Usage: jj-prepare-stack --list | --check BOOKMARK | --apply BOOKMARK [PREVIEW_OPERATION]'
}
read_jj() { jj --at-operation=@ --color never --no-pager "$@"; }
ids() { read_jj log --no-graph -r "$1" -T 'commit_id ++ "\n"'; }
operation() { read_jj op log --no-graph --limit 1 -T id; }
local_names='if(!remote, name ++ "\n")'

case "${1-}" in
  --help|-h) usage; exit ;;
  --list)
    [[ $# == 1 ]] || fail "$(usage)"
    read_jj bookmark list -r 'trunk()..@-' -T 'if(!remote && !conflict, name ++ "\n")' |
      jq -Rn '[inputs | select(length > 0)]'
    exit ;;
  --check) [[ $# == 2 ]] || fail "$(usage)" ;;
  --apply) [[ $# == 2 || $# == 3 ]] || fail "$(usage)" ;;
  *) fail "$(usage)" ;;
esac

bookmark=$2
[[ -n $bookmark ]] || fail 'Choose a named task bookmark.'
root=$(read_jj root)
start_op=$(operation)
[[ -n $start_op ]] || fail 'No current JJ operation.'
[[ -z ${3-} || $start_op == "$3" ]] || fail 'The repository changed after preview; check the stack again.'
trunk=$(ids 'trunk() ~ root()')
[[ -n $trunk && $trunk != *$'\n'* ]] || fail 'Configure a single non-root trunk() before preparing a stack.'
parent=$(ids '@-')
[[ -n $parent && $parent != *$'\n'* ]] || fail 'The working copy must have exactly one parent.'

# Ignore remote rows and reject a conflicted or missing local bookmark.
tip=$(read_jj bookmark list -T 'if(!remote && !conflict, normal_target.commit_id() ++ "\n")' -- "exact:$bookmark")
[[ -n $tip && $tip != *$'\n'* ]] || fail "Choose an existing, unconflicted local bookmark: $bookmark"
on_stack=$(ids "($trunk..$parent) & $tip")
[[ -n $on_stack ]] || fail "Bookmark $bookmark is not on this task stack ahead of trunk."
conflicts=$(ids "($trunk..@) & conflicts()")
[[ -z $conflicts ]] || fail 'Resolve conflicts on the stack before preparing it.'

rebase=false
at_trunk=$(ids "$trunk & ::@")
if [[ -z $at_trunk ]]; then
  rebase=true
  # The branch rebase also carries descendants. Refuse to include another stack.
  rewrite="($trunk..@)::"
  off_stack=$(ids "$rewrite ~ ::@")
  [[ -z $off_stack ]] || fail 'The rebase would rewrite another stack or dependent workspace.'
  touched=$(ids "$rewrite")
  other_workspaces=$(read_jj workspace list -T 'if(!current_workspace, target.commit_id() ++ "\n")')
  while IFS= read -r target; do
    [[ -z $target || $'\n'$touched$'\n' != *$'\n'"$target"$'\n'* ]] ||
      fail 'The rebase would rewrite the working copy of another workspace.'
  done <<< "$other_workspaces"
  refs=$(read_jj bookmark list -r "$rewrite" -T "$local_names")
  while IFS= read -r ref; do
    [[ -z $ref || $ref == "$bookmark" ]] || fail "The rebase would also rewrite bookmark $ref."
  done <<< "$refs"
fi

[[ $(operation) == "$start_op" ]] || fail 'The repository changed while checking; check the stack again.'
advance=false
if [[ $tip != "$parent" ]]; then advance=true; fi
if [[ $1 == --check ]]; then
  jq -cn --arg cwd "$root" --arg bookmark "$bookmark" --arg op "$start_op" \
    --arg trunk "$trunk" --argjson rebase "$rebase" --argjson advance "$advance" \
    '{cwd: $cwd, bookmark: $bookmark, operation: $op, trunk: $trunk, rebase: $rebase, advance: $advance}'
  exit
fi

if [[ $rebase == true ]]; then
  jj --no-pager rebase --branch @ --onto "$trunk"
  conflicts=$(ids "($trunk..@) & conflicts()")
  [[ -z $conflicts ]] || fail 'Rebase produced conflicts. Resolve them before advancing the bookmark.'
fi
if [[ $advance == true ]]; then
  jj --no-pager bookmark advance --to @- -- "exact:$bookmark"
fi
printf 'Stack ready: %s\n' "$bookmark"
