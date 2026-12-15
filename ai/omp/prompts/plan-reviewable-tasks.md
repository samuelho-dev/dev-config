---
description: Plan independent, reviewable tasks before starting workers
---

Plan this work without editing implementation files or starting workers: $@

Use the originating issue or spec as the plan's home. Give each task a stable ID (`T1`, `T2`, …), goal, prerequisites, workspace/host requirements, and the smallest command or observation that proves acceptance. Name the files or subsystem only as far as they establish ownership. Split by independently reviewable changes, not arbitrary line counts. Mark shared writes as sequential. Prefer a quiet host for measurements.

End with the first tasks ready to dispatch and decisions still requiring review. Workers should return the exact revision, workspace, checks and results, artifacts, and any remaining risk. Keep the plan separate from conversation compaction; the next agent should be able to take one task ID and start without this transcript.
