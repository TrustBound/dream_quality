<!-- dream_quality:start -->

## Checklist

**Do not tick a box unless you did the check. If you did not do it, do it now, and then tick it.**

The ticks are true for everything in this pull request until it is merged. If a later change touches an item, do that check again. If this change has nothing for an item, the check is done: tick it.

- [ ] **A test gets each scratch project from test/fixtures/projects.gleam.**
  <details><summary>How to check</summary>

  1. In each file under test/ that you changed, find each git init, each gleam.toml that a test writes, and each folder that a test makes for a package or a repository.
  2. For each one, find the helper of test/fixtures/projects.gleam that made the folder of the test.
  3. Find each commit hash that an assertion names as text.

  **Good:** Each folder of a project comes from a helper of test/fixtures/projects.gleam. A test writes only the files that it checks in its own folder. No assertion names a commit hash.

  **If not:** Use a helper of test/fixtures/projects.gleam, or add one there with its state. Read a hash from the repository with read_commit.

  </details>

<!-- dream_quality:end -->
