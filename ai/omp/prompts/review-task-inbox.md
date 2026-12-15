---
description: Review numbered tasks against exact worker revisions and acceptance checks
---

Build a review inbox from the existing task plan and worker handoffs: $@

Read the referenced plan, receipts and available Coordinator messages. For each task ID report whether it is waiting, ready for review, verified, or blocked. Include the exact revision, workspace, checks run, and artifact links. A task with no inspectable revision or acceptance result is not verified.

If I supplied a task ID for review, independently review its exact diff against the task's acceptance checks. Prefer an existing read-only reviewer when available; investigate stale evidence rather than trusting a worker summary. Give findings with file and line references before your disposition. Keep this read-only: do not modify the branch, move bookmarks, publish, or merge.
