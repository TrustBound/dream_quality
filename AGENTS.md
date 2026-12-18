# Dream Quality: notes for agents

This file is for an agent that changes this repository. Read `CONTRIBUTING.md` first: it says how to run the tests, add a rule, write the code and write the docs. The section between the markers below is written by `gleam run -m our_standards` from the rules of `dev/our_standards.gleam`. Do not change it by hand: change the rules, and run the tool.

## Fixture projects of the tests

Many tests need a package or a Git repository on disk. Each one comes from a helper of `test/fixtures/projects.gleam`. That module is the only place in `test/` that runs `git init` or writes a `gleam.toml` for a new project.

### The helpers

Each helper makes a new folder under `build/` with the name that the test gives, and returns its path. The name must be one that no other test uses.

| Helper | What the test gets |
| --- | --- |
| `create_package_with(name, files)` | the package `<name>` in `build/test-cli-<name>`, with these files |
| `create_package(name)` | the package `<name>` in `build/test-config/<name>`, with an empty `src` |
| `create_config_package(name)`, `create_warn_package(name)` | the packages of the tests of the settings and of `warn_fails` |
| `create_init_folder(name)` and the other `create_*_folder` and `create_*_project` helpers | the packages of the tests of `init` |
| `create_fix_package`, `create_outside_package`, `create_linked_package`, `create_named_link_package`, `create_git_linked_package` | the packages of the tests of `fix`, with path or Git dependencies when the test needs them |
| `start_repository(root)` | the package becomes a Git repository on `main`, with one commit of its files |
| `start_empty_repository(root, branch:)` | the package becomes a Git repository on `branch`, with no commit |
| `commit_package(root)` | the package becomes a Git repository on `main`, with one commit `Start` |
| `create_comment_repository(name, hook:, message:)` | a repository whose commit-msg hook runs the command `message` |
| `create_hooked_repository(name)` | a copy of the hook template, with the hooks and a built private folder |
| `create_project_folder(path)` | an empty folder, for a test that writes a whole repository with packages in folders |
| `create_package_toml(root, name:)` | a `gleam.toml` in `root` with only `name = "<name>"`, for a package in a folder of a repository |
| `create_locked_tree()`, `create_pkgmix()` | the packages with folders that cannot be read, of the tests of the walk |
| the shell functions `create_remote <path>` and `start_empty_repository <branch>` in `run_steps` of the hook tests | a bare repository as a remote, and a repository with no commit |

Inside its own folder, a test may write the files that it checks, and make the commits and branches that it checks. A `gleam.toml` whose content is the thing under test stays in its test.

### The states

`create_project_states` runs one time, in the test main, before the first test. It deletes the folders of an earlier run, then makes the states that the helpers copy. A helper never deletes a folder: when its folder is there, two tests use the same name, and the helper fails the test.

| State | Folder | What it holds | Copied by |
| --- | --- | --- | --- |
| `empty-repository` | `build/projects.noindex/empty-repository` | the `.git` folder that `git init --initial-branch=main` makes, with no settings of this computer and no commit | `start_repository`, `start_empty_repository`, `commit_package` |
| the hook template | `build/hooks.noindex/test-hook-template` | a package with the source of the tool in `dev/`, its dependencies from Hex at the versions of the root `manifest.toml`, the hooks, one commit, and a private folder that the hooks built | `create_hooked_repository` |

The other helpers write their few files directly, because a copy takes as long as the write.

Add a state only when a group of tests needs the same project, the project costs more to make than to copy, and a test cannot make it in its own folder. Make it in `create_project_states` or in the `before_all` of its suite, one time for each run, with no settings of this computer and the fixed author of the tests. Add it to the table above.

### What the tests never do

- **Fetch anything.** The hook template takes each package from Hex at the exact version of the root `manifest.toml`, from the cache of Gleam that the download of the root package filled. A dependency of the root from Git or a path goes into `dev/` of the template. So a new version of a dependency changes only the root `gleam.toml` and `manifest.toml`, and nothing in `test/`.
- **Name a commit hash.** The same steps give another hash with another version of Git. An assertion that needs a hash reads it from the repository, with `read_commit`.
- **Make a scratch project another way.** No `git init`, no new `gleam.toml`, no folder for a project made by hand, outside `test/fixtures/projects.gleam`. Add a helper there instead.

<!-- dream_quality:agents:start dream_quality -->

Follow these rules in each change to the package `dream_quality`. `gleam run -m our_standards` checks the first list.

- `Exceptions.NoReason`: A nolint comment gives its reason after --.
- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.
- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.
- `Exceptions.Unused`: A nolint comment covers a problem of its rule.
- `Lint.NoNestedCase`: Cases are nested at most `max_depth` levels deep. `max_depth` is `1`.
- `Lint.NoErrorDiscard`: A case directly on a call names the reason of each Error.
- `Naming.NoModulePrefix`: A public function name does not start with the module name.
- `Functions.FewParameters`: A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record. `max_unlabelled` is `2`.

No tool checks these rules. Do each check before you commit.
- `Tests.FixtureProjects`: A test gets each scratch project from test/fixtures/projects.gleam. Only in `test/**`.
  1. In each file under test/ that you changed, find each git init, each gleam.toml that a test writes, and each folder that a test makes for a package or a repository.
  2. For each one, find the helper of test/fixtures/projects.gleam that made the folder of the test.
  3. Find each commit hash that an assertion names as text.
  - Good: Each folder of a project comes from a helper of test/fixtures/projects.gleam. A test writes only the files that it checks in its own folder. No assertion names a commit hash.
  - If not: Use a helper of test/fixtures/projects.gleam, or add one there with its state. Read a hash from the repository with read_commit.

The pull request has a box for each check of the second list. Tick each box after you do its check.

<!-- dream_quality:agents:end dream_quality -->
