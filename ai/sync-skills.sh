#!/usr/bin/env bash
# Link the global skills into the two folders every agent reads, without replacing
# physical user directories, edits or unmanaged links. Links this script created for
# a retired skill or folder are removed while they still point where it left them.
set -euo pipefail
source_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/skills" && pwd)
umask 077
state_dir=$HOME/.local/state/dev-config
manifest=$state_dir/skill-links
# OMP, Codex, OpenCode and Pi read ~/.agents/skills; Claude Code reads ~/.claude/skills.
agents_dir=$HOME/.agents/skills
claude_dir=$HOME/.claude/skills

wanted() {
  local name=${1##*/}
  [ -d "$source_dir/$name" ] || return 1
  case ${1%/*} in
    "$agents_dir") return 0 ;;
    # Claude Code bundles its own /code-review; keep ours out of its folder.
    "$claude_dir") [ "$name" != code-review ] ;;
    *) return 1 ;;
  esac
}

# Rewrite the manifest without the entry for $1, then record "$1 -> $2" when $2 is given.
update_manifest() {
  mkdir -p "$state_dir"
  chmod 700 "$state_dir"
  local pending path previous
  pending=$(mktemp "$state_dir/.skill-links.XXXXXXXX")
  if [ -f "$manifest" ]; then
    while IFS=$'\t' read -r path previous || [ -n "$path" ]; do
      [ "$path" = "$1" ] || printf '%s\t%s\n' "$path" "$previous" >> "$pending"
    done < "$manifest"
  fi
  [ -z "${2:-}" ] || printf '%s\t%s\n' "$1" "$2" >> "$pending"
  mv -f "$pending" "$manifest"
}

recorded_target() {
  local path previous
  [ -f "$manifest" ] || return 0
  while IFS=$'\t' read -r path previous || [ -n "$path" ]; do
    [ "$path" != "$1" ] || printf '%s' "$previous"
  done < "$manifest"
}

if [ -f "$manifest" ]; then
  snapshot=$(mktemp "$state_dir/.skill-links-snapshot.XXXXXXXX")
  cp "$manifest" "$snapshot"
  while IFS=$'\t' read -r path previous || [ -n "$path" ]; do
    [ -n "$path" ] || continue
    wanted "$path" && continue
    if [ -L "$path" ] && [ "$(readlink "$path")" = "$previous" ]; then
      rm -f "$path"
    fi
    update_manifest "$path"
  done < "$snapshot"
  rm -f "$snapshot"
fi

for destination in "$agents_dir" "$claude_dir"; do
  [ ! -L "$destination" ] || continue
  mkdir -p "$destination"
  for source in "$source_dir"/*; do
    [ -d "$source" ] || continue
    target=$destination/${source##*/}
    wanted "$target" || continue
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
      ln -s "$source" "$target"
      update_manifest "$target" "$source"
    elif [ -L "$target" ]; then
      old=$(readlink "$target")
      recorded=$(recorded_target "$target")
      if [ -n "$recorded" ] && [ "$old" = "$recorded" ] && [ "$old" != "$source" ]; then
        ln -sfn "$source" "$target"
        update_manifest "$target" "$source"
      fi
    fi
  done
done
