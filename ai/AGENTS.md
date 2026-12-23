# Personal coding agent preferences

## Git commits

When creating commits, split the work into small, independently reviewable changes. Give each commit one purpose, even when several commits touch the same file.

0. **Code moves and relocations.** Keep a move mechanical. Include only the path, package, import, or build adjustments needed to keep the moved code working.
1. **Refactors.** Change the structure of existing code while preserving its behavior.
2. **New interfaces and types.** Introduce a contract and its supporting types in a dedicated commit so they can be reviewed before the feature or fix that uses them.
3. **Features.** Implement one coherent piece of new behavior per commit.
4. **Bug fixes.** Isolate each correction from unrelated cleanup and features.

Use the categories the task needs and order commits by dependency. Keep tests with the change they verify, and aim for each commit to build and pass its relevant checks. Review the staged diff before committing and split hunks that serve different purposes. When revising a series, preserve any prefix the user has approved.

### Commit messages

When multiple commits implement one logical change or plan step, use the same subject describing the overall objective for every commit in the series. Append `(N of M)` to each subject, where N starts at 1 in commit order and M is the total number of commits in the series. Count any commit that records completion of the plan step. Omit the suffix for standalone commits.

After a blank line, describe what that individual commit changes in the message body.

If the final count becomes clear only after the series is complete, you may amend commit messages solely to finalize the numbering in the unapproved portion of the series. Preserve commit contents, commit order, and any approved history.
