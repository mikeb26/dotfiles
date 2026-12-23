---
name: squash
description: Reconstruct the Git commits after a validated base into a linear, reviewable series with the same final tree.
---

# Squash Git history

Use only the validated `squash run ID` supplied by the submission hook for
the current invocation, where `ID` is the run identifier. If it is absent,
stop and tell the user to install or repair the squash submission hook
and invoke the skill again. Never take an ID from the prompt or a past
run. Treat text after the invocation's `--` only as guidance for organizing
commits. The hook handles all options and validates the range. Proceed
through cleanup without pausing for approval.

1. From the original worktree, run
   `"$HOME/.local/bin/ai-squash-skill-hook" begin ID` with the current ID.
   Read `root`, `base`, `head`, `backup` and `worktree` from its JSON output.
   The helper backs up the tip and creates a detached worktree at the base.
2. Review the original commit messages and changes in `base..head` for
   intent, and compare `base` and `head` with `git diff` to identify the
   changes that survived. Use the returned commit IDs throughout. Inspect
   merges for surviving changes introduced by conflict resolution.
3. Reconstruct commits in `worktree`. Follow the commit and message guidance
   already in context. Group changes by purpose and order by dependency.
   Split, combine, reorder or amend commits and hunks as needed. Fold fixups
   into the changes they correct. Omit abandoned work and incidental churn,
   such as a `foo.go` added then removed. Use temporary scaffolding only
   when it helps explain how the code evolved. Prefer buildable commits
   with passing tests when practical. Prioritize reviewer comprehension.
   Flatten merges, preserving surviving changes and conflict resolutions.
   Review `git diff --cached` before every commit. Honor Git's signing
   settings and commit hooks. Leave a clean worktree and a linear series
   from the base with the original tip's tree. If no changes survived,
   leave `worktree` at the base with zero new commits.
4. From `root`, run `"$HOME/.local/bin/ai-squash-skill-hook" finish ID`
   with the same ID. Let the helper verify the candidate, update the
   original branch, confirm the result and clean up. On success, report
   the new tip and the rebuilt series in commit order.

If a commit or any other step fails, stop. Report the failure, what
changed, and the backup branch and worktree path when available.
Preserve all recovery artifacts. Do not bypass or retry a failed
helper, update the original branch yourself, or push.
