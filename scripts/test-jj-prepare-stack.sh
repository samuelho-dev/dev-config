#!/usr/bin/env bash
# Exercise real JJ in a private repository; no remotes or live workspaces.
set -euo pipefail
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
stack=${1:-$root/scripts/jj-prepare-stack.sh}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
unset JJ_CONFIG
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
mkdir -p "$XDG_CONFIG_HOME/jj/conf.d"
cat > "$XDG_CONFIG_HOME/jj/config.toml" <<'EOF'
[user]
name = "Stack fixture"
email = "fixture@example.invalid"
[revset-aliases]
"trunk()" = "latest(present(trunk-tip) | root())"
EOF
cp "$root/jj/dev-config.toml" "$XDG_CONFIG_HOME/jj/conf.d/50-dev-config.toml"

jj --quiet git init "$tmp/repo"
cd "$tmp/repo"
commit_id() { jj --at-operation=@ log --no-graph -r "$1" -T commit_id; }
operation() { jj --at-operation=@ op log --no-graph -n 1 -T id; }
assert_stack_rejected() {
  local expected=$1 before output
  shift
  before=$(operation)
  if output=$("$stack" "$@" 2>&1); then printf 'Unexpected success: %s\n' "$*" >&2; return 1; fi
  [[ $output == *"$expected"* ]] || { printf 'Expected %s, got %s\n' "$expected" "$output" >&2; return 1; }
  [[ $(operation) == "$before" ]]
}

jj --quiet describe -m base
printf 'base\n' > base
jj --quiet new -m feature-one
jj --quiet bookmark create trunk-tip -r @-
printf 'one\n' > one
jj --quiet new -m feature-two
jj --quiet bookmark create feature -r @-
printf 'two\n' > two
jj --quiet new -m 'working copy'
work=$(commit_id @)
jj --quiet new trunk-tip -m 'trunk update'
printf 'upstream\n' > upstream
jj --quiet bookmark set trunk-tip -r @
jj --quiet edit "$work"

before=$(operation)
old_target=$(commit_id feature)
"$stack" --list | jq -e '. == ["feature"]' >/dev/null
plan=$("$stack" --check feature)
[[ $(operation) == "$before" && $(commit_id feature) == "$old_target" ]]
jq -e --arg op "$before" '.rebase and .advance and .operation == $op' <<< "$plan" >/dev/null
assert_stack_rejected 'is not on this task stack' --apply trunk-tip
assert_stack_rejected 'existing, unconflicted local bookmark' --check missing
assert_stack_rejected 'changed after preview' --apply feature invalid-preview

jj --quiet workspace add --revision feature "$tmp/dependent"
assert_stack_rejected 'would rewrite another stack' --apply feature
jj --quiet workspace forget dependent
# Forgetting a workspace leaves its commit visible; remove this fixture’s empty head.
if [[ -n $(jj --at-operation=@ log --no-graph -r 'children(feature) ~ ::@' -T commit_id) ]]; then
  jj --quiet abandon 'children(feature) ~ ::@'
fi
jj --quiet bookmark create other -r feature
assert_stack_rejected 'would also rewrite bookmark other' --apply feature
jj --quiet bookmark delete other

before=$(operation)
"$stack" --apply feature "$before"
[[ $(commit_id feature) == "$(commit_id @-)" && $(commit_id 'trunk() & ::@') == "$(commit_id trunk-tip)" ]]
[[ -f upstream && -f one && -f two ]]
"$stack" --check feature | jq -e '.rebase == false and .advance == false' >/dev/null

# The aliases are loaded from a drop-in; identity and trunk still come from config.toml.
printf 'third\n' > third
jj --quiet new -m 'next change'
jj --quiet tug exact:feature
[[ $(commit_id feature) == "$(commit_id @-)" ]]
jj --quiet retrunk
[[ $(commit_id 'trunk() & ::@') == "$(commit_id trunk-tip)" ]]
printf '%s\n' 'JJ stack: preview, stale preview, named advance, dependent workspace, sibling bookmark, rebase, and aliases passed.'
