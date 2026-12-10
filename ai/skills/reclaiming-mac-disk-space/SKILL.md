---
name: reclaiming-mac-disk-space
description: "Explains Mac disk usage with APFS accounting and safely removes stale worktrees and agent caches without losing work. Use when a Mac is low on disk or folder totals don't add up."
---

# Reclaiming Mac disk space

## Authorization

- Measuring is read-only: no deletion, sudo, TCC bypass, cloud-file hydration or reading file contents.
- Each deletion needs the user's explicit approval for that exact scope.

## Measure

1. Physical: `diskutil apfs list -plist` for the main container. Record container used and free, each volume's `CapacityInUse`, and overhead (container used minus the volume sum). `/bin/df` Used is not container Used.
2. Readable: `/usr/bin/du -x -k -d1 /System/Volumes/Data` under a timeout of about 5 minutes. A root that emits only errors is unknown, not zero. Summarize stderr by category, without filenames.
3. Gap = physical Data minus readable total. Report it as approximate: clones and shared extents distort it.
4. Hidden usage: `diskutil apfs listSnapshots /System/Volumes/Data`, `tmutil listlocalsnapshots /`, `lsof -nP +L1 -FpcfDisn` (dedupe deleted-open files by device and inode), and Docker.raw as `st_blocks * 512`. Full Disk Access belongs to the shell's host app; walk `ps` ancestry to find it.
5. Nothing is cleanup-eligible by name or age. Protected: Photos, Mail, Messages, MobileSync, Trash, Safari, Group Containers, `.Spotlight-V100`, `.DocumentRevisions-V100`, `.fseventsd`, `private/var/db`.

## Clean up worktrees and caches

1. Follow [worktree and cache cleanup](references/worktree-and-cache-cleanup.md) in order. Stop at the first unresolved owner, dependency or state question and report it.
2. Verify removed paths are absent, protected dependencies remain, and checkout status and branches are unchanged.
3. Compare container free bytes before and after. `du` GiB is not physical reclaimed space.
4. Report: scope removed, root sizes, actual free space before and after, retained work, and confirmation that no archive or source was lost.
