//// What `check` asks Git: the commit where the branch began, the files
//// that the branch changed, and a copy of the package at that commit.

import dream_quality/internal/files/root_paths.{join_root}
import glance.{type Definition, type Import, type Module}
import gleam/list.{any, append, filter, filter_map, flat_map, map, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{is_ok, map_error, try, unwrap}
import gleam/set.{type Set, contains, from_list, union}
import gleam/string.{drop_start, ends_with, length, split, starts_with, trim}
import simplifile.{delete, get_files, is_file, read}

/// Where the branch of a check began.
pub type BranchStart {
  /// The current branch is the base branch.
  OnBaseBranch
  /// The branch began at a commit of the base branch.
  StartedAt(
    /// The commit where the branch began.
    commit: String,
    /// The path of each file of the package that differs from that commit,
    /// from the root of the package. A new file that Git does not ignore
    /// is in it too.
    changed: List(String),
    /// The root folder of the Git repository.
    repository: String,
    /// The folder of the package in the repository, such as `packages/shop/`,
    /// or an empty text when the package is the root.
    prefix: String,
  )
}

/// Finds where the current branch began on `base_branch`, or on
/// `origin/<base_branch>` when there is no local branch of that name.
///
/// Returns a message when `root` is not in a Git repository, or when Git
/// has no commit where the branch began. A check must not pass when it
/// cannot compare.
pub fn find_branch_start(
  root: String,
  base_branch: String,
) -> Result(BranchStart, String) {
  use repository <- try(
    run_git(["rev-parse", "--show-toplevel"], root)
    |> map_error(create_message(
      _,
      "check compares with the base branch in Git, and "
        <> root
        <> " is not in a Git repository: ",
    )),
  )
  use current <- try(
    run_git(["rev-parse", "--abbrev-ref", "HEAD"], root)
    |> map_error(create_message(_, "check cannot read the branch from Git: ")),
  )
  case current == base_branch {
    True -> Ok(OnBaseBranch)
    False -> find_start(root, repository:, base_branch:)
  }
}

/// The root folder of the Git repository of the package, and the folder
/// of the package in it, such as `packages/shop/`.
///
/// Returns `None` when the package is not in a Git repository. Then the
/// run has no old file, and no move has a proof.
pub fn find_repository(root: String) -> Option(#(String, String)) {
  case
    run_git(["rev-parse", "--show-toplevel"], root),
    run_git(["rev-parse", "--show-prefix"], root)
  {
    Ok(repository), Ok(prefix) -> Some(#(repository, prefix))
    _, _ -> None
  }
}

/// The text of a file in a commit, such as `HEAD:src/shop.gleam`, with
/// each byte as it is.
pub fn read_commit_file(
  repository: String,
  reference: String,
) -> Result(String, Nil) {
  case run_program("git", arguments: ["show", reference], folder: repository) {
    #(0, text) -> Ok(text)
    _ -> Error(Nil)
  }
}

/// Deletes the copy of `copy_commit`.
pub fn delete_copy(folder: String) -> Nil {
  let _deleted = delete(folder)
  Nil
}

/// Whether the branch changed the rules: the `gleam.toml` or the
/// `manifest.toml` of the package, a module in `dev/`, or a module that a
/// module in `dev/` imports, directly or through other modules.
pub fn is_rules_change(changed: List(String), root: String) -> Bool {
  let modules = get_rule_modules(root)
  any(changed, is_rules_file(_, modules))
}

/// Copies the package at `commit` into the new folder `folder`.
///
/// Returns the root of the package in the copy. Delete the folder after
/// the run with `delete_copy`.
pub fn copy_commit(
  commit: String,
  repository repository: String,
  prefix prefix: String,
  folder folder: String,
) -> Result(String, String) {
  use _copied <- try(
    run_text(
      "sh",
      arguments: ["-c", copy_script, "sh", folder, commit],
      folder: repository,
    )
    |> map_error(create_message(
      _,
      "check cannot copy the commit where the branch began: ",
    )),
  )
  Ok(folder <> "/" <> prefix)
}

/// Makes the folder `$1`, and unpacks the files of the commit `$2` into it.
const copy_script =
  "mkdir -p \"$1\" && git archive --format=tar --output=\"$1.tar\" \"$2\" && tar -xf \"$1.tar\" -C \"$1\"; status=$?; rm -f \"$1.tar\"; exit $status"

fn find_start(
  root: String,
  repository repository: String,
  base_branch base_branch: String,
) -> Result(BranchStart, String) {
  use reference <- try(find_base_reference(root, base_branch))
  use commit <- try(
    run_git(["merge-base", "HEAD", reference], root)
    |> map_error(create_message(
      _,
      "check finds no commit where this branch began on " <> reference <> ": ",
    )),
  )
  use prefix <- try(
    run_git(["rev-parse", "--show-prefix"], root)
    |> map_error(create_message(_, "check cannot read the branch from Git: ")),
  )
  use changed <- try(
    run_git(["diff", "--name-only", commit], repository)
    |> map_error(create_message(_, "check cannot read the branch from Git: ")),
  )
  use added <- try(
    run_git(
      ["ls-files", "--others", "--exclude-standard", "--full-name"],
      repository,
    )
    |> map_error(create_message(_, "check cannot read the branch from Git: ")),
  )
  Ok(StartedAt(
    commit:,
    changed: append(split_lines(changed), split_lines(added))
      |> filter_map(get_package_path(_, prefix))
      |> unique,
    repository:,
    prefix:,
  ))
}

/// The local branch, or else the branch of the remote `origin`.
fn find_base_reference(
  root: String,
  base_branch: String,
) -> Result(String, String) {
  case is_commit(base_branch, root), is_commit("origin/" <> base_branch, root) {
    True, _ -> Ok(base_branch)
    False, True -> Ok("origin/" <> base_branch)
    False, False ->
      Error(
        "check finds no branch "
        <> base_branch
        <> " and no origin/"
        <> base_branch
        <> " to compare with. Fetch it first. In CI, fetch the whole history, such as with fetch-depth: 0",
      )
  }
}

fn is_commit(reference: String, root: String) -> Bool {
  run_git(["rev-parse", "--verify", "--quiet", reference <> "^{commit}"], root)
  |> is_ok
}

fn is_rules_file(path: String, modules: Set(String)) -> Bool {
  is_package_rules_file(path) || contains(modules, path)
}

/// The files of the package that hold rules or their versions.
fn is_package_rules_file(path: String) -> Bool {
  case path {
    "gleam.toml" | "manifest.toml" -> True
    _ -> starts_with(path, "dev/")
  }
}

/// The modules that the modules in `dev/` import, by their path from the
/// root of the package.
fn get_rule_modules(root: String) -> Set(String) {
  get_files(root <> "/dev")
  |> unwrap([])
  |> filter(ends_with(_, ".gleam"))
  |> map(drop_start(_, length(root) + 1))
  |> add_imported(set.new(), paths: _, root:)
}

fn add_imported(
  seen: Set(String),
  paths paths: List(String),
  root root: String,
) -> Set(String) {
  case filter(unique(paths), is_new(_, seen)) {
    [] -> seen
    new ->
      add_imported(
        union(seen, from_list(new)),
        paths: flat_map(new, get_imported_paths(_, root)),
        root:,
      )
  }
}

fn is_new(path: String, seen: Set(String)) -> Bool {
  !contains(seen, path)
}

/// The files of the package that one module imports. A module that does
/// not parse imports nothing.
fn get_imported_paths(path: String, root: String) -> List(String) {
  read(join_root(root, path))
  |> unwrap("")
  |> glance.module
  |> result.map(get_import_modules)
  |> unwrap([])
  |> flat_map(get_module_paths(_, root))
}

fn get_import_modules(parsed: Module) -> List(String) {
  map(parsed.imports, get_import_module)
}

fn get_import_module(definition: Definition(Import)) -> String {
  definition.definition.module
}

fn get_module_paths(module: String, root: String) -> List(String) {
  ["src/", "dev/", "test/"]
  |> map(append_module(_, module))
  |> filter(is_package_file(_, root))
}

fn append_module(folder: String, module: String) -> String {
  folder <> module <> ".gleam"
}

fn is_package_file(path: String, root: String) -> Bool {
  is_file(join_root(root, path)) == Ok(True)
}

/// The path from the root of the package, for a file in the package.
fn get_package_path(path: String, prefix: String) -> Result(String, Nil) {
  case starts_with(path, prefix) {
    True -> Ok(drop_start(path, length(prefix)))
    False -> Error(Nil)
  }
}

fn split_lines(output: String) -> List(String) {
  split(output, "\n")
  |> filter(is_line)
}

fn is_line(line: String) -> Bool {
  line != ""
}

fn run_git(arguments: List(String), folder: String) -> Result(String, String) {
  run_text("git", arguments:, folder:)
}

/// Runs a program in the folder. Gives its output without the last new
/// line, or its output as the error when it fails.
fn run_text(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, String) {
  case run_program(program, arguments:, folder:) {
    #(0, output) -> Ok(trim(output))
    #(_status, output) -> Error(trim(output))
  }
}

/// The message of a failed Git command: what `check` could not do, then
/// what Git said.
fn create_message(output: String, intro: String) -> String {
  intro <> output
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
