---
name: git-and-github
description: Use for shared Git checkouts, history changes, worktree retirement, GitHub reviews, and landing or releasing changes with evidence.
---

# Git and GitHub

Shared checkouts and concurrent changes can make a successful Git command conceal lost work or an untested merge. Use these references to preserve ownership and establish what actually landed.

Use a task-owned linked worktree for edits; keep the primary checkout clean. Reuse an appropriate assigned worktree. Instructions below to isolate, build or review are not permission to create a checkout. Ask the user first for each new worktree, including temporary ones. Create only from the primary checkout, outside every checkout. Never create one while working in a linked worktree, even via a wrapper, `git -C` or a subagent. Report the path and disposition at handoff.

| Task | Reference |
|---|---|
| Reconcile branches, rebases and rewritten history | [Branch history](references/branch-history-and-landing.md) |
| Split commits and diagnose hooks | [Commit splitting and hooks](references/commit-splitting-and-hooks.md) |
| Protect shared checkouts and recover changes | [Shared checkouts](references/shared-checkouts-and-recovery.md) |
| Commit owned changes in a shared file or index | [Isolated index](references/isolated-index-commit.md) |
| Update a dirty checkout | [Dirty checkout update](references/dirty-checkout-update.md) |
| Land and prove PRs or dependent changes | [Landing proof](references/landing-proof.md) |
| Audit and retire worktrees or branches | [Worktree retirement](references/worktree-retirement-and-loss-audit.md) |
| Inspect GitHub feedback and checks | [GitHub reviews and issues](references/github-api-reviews-and-issues.md) |
| Manage stacked or overlapping PRs | [PR stacks](references/pr-stacks-merges-and-reviews.md) |
| Audit a risky conflict resolution for dropped content | [Merge drop audit](references/merge-drop-audit.md) |
| Publish branches, tags and releases | [Release operations](references/release-operations.md) |
