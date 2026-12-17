//// What a run asks Git: the repository of the package, the commit where
//// the branch began, and a copy of the package at that commit.

import dream_quality/internal/files/root_paths.{join_root}
import glance.{type Definition, type Import, type Module}
import gleam/list.{any, filter, flat_map, flatten, map, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{
  is_ok, map as map_result, map_error, replace_error, try, unwrap,
}
import gleam/set.{type Set, contains, from_list, to_list, union}
import gleam/string.{drop_start, ends_with, length, replace, split, trim}
import simplifile.{delete, get_files, is_file, read}

/// The Git repository of a package, and how to reach it.
pub type Repository {
  Repository(
    /// The Git folder that `--git-dir` gave, or `None` when Git finds the
    /// repository from the folder of the package.
    git_dir: Option(String),
    /// The folder where each Git command runs.
    folder: String,
    /// The folder of the package in the repository, such as
    /// `packages/shop/`, or an empty text when the package is the root.
    prefix: String,
  )
}

/// Where the branch of a run began.
pub type BranchStart {
  /// The current branch is the base branch.
  OnBaseBranch
  /// The branch began at a commit of the base branch.
  StartedAt(
    /// The commit where the branch began.
    commit: String,
    /// The repository of the package.
    repository: Repository,
  )
}

/// Finds the Git repository of the package in `root`. With `given`, the
/// Git folder and the path of the package in the repository come from the
/// command line, as the Git hooks give them, and `root` can be a copy of
/// the package outside the repository. A relative Git folder is relative
/// to the folder where the run started.
///
/// Returns a message that starts with `who` when there is no repository.
pub fn find_repository(
  root: String,
  given given: Option(#(String, String)),
  who who: String,
) -> Result(Repository, String) {
  case given {
    None -> find_work_tree(root, who)
    Some(#(git_dir, package_path)) ->
      find_git_dir(root, git_dir:, package_path:)
  }
}

/// Finds where the current branch began on `base_branch`, or on
/// `origin/<base_branch>` when there is no local branch of that name.
/// During a merge that is not committed yet, it is where the merge commit
/// begins: the merge base of the base branch, `HEAD` and each commit of
/// `MERGE_HEAD`.
///
/// Returns a message that starts with `who` when Git has no commit where
/// the branch began. A check must not pass when it cannot compare.
pub fn find_branch_start(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(BranchStart, String) {
  use current <- try(
    run_in_repository(repository, ["rev-parse", "--abbrev-ref", "HEAD"])
    |> map_error(create_message(_, who <> " cannot read the branch from Git: ")),
  )
  case current == base_branch {
    True -> Ok(OnBaseBranch)
    False -> find_start(repository, base_branch:, who:)
  }
}

/// The text of a file in a commit, such as `HEAD:src/shop.gleam`, with
/// each byte as it is.
pub fn read_commit_file(
  repository: Repository,
  reference: String,
) -> Result(String, Nil) {
  run_bytes(
    "git",
    arguments: get_git_arguments(repository, ["show", reference]),
    folder: repository.folder,
  )
  |> replace_error(Nil)
}

/// Deletes the copy of `copy_commit`.
pub fn delete_copy(folder: String) -> Nil {
  let _deleted = delete(folder)
  Nil
}

/// Whether the branch changed the rules: the `gleam.toml` or the
/// `manifest.toml` of the package, a module in `dev/`, or a module that a
/// module in `dev/` imports, directly or through other modules. It
/// compares the files of the package in `root` with the files of the
/// package at the commit where the branch began, in `start`.
pub fn is_rules_change(root: String, start start: String) -> Bool {
  [
    ["gleam.toml", "manifest.toml"],
    to_list(get_rule_modules(root)),
    to_list(get_rule_modules(start)),
  ]
  |> flatten
  |> unique
  |> any(is_changed_file(_, root:, start:))
}

/// Copies the package at `commit` into the new folder `folder`.
///
/// Returns the root of the package in the copy. Delete the folder after
/// the run with `delete_copy`.
pub fn copy_commit(
  commit: String,
  repository repository: Repository,
  folder folder: String,
  who who: String,
) -> Result(String, String) {
  use _copied <- try(
    run_text(
      "sh",
      arguments: [
        "-c",
        copy_script,
        "sh",
        folder,
        commit,
        option.unwrap(repository.git_dir, ""),
      ],
      folder: repository.folder,
    )
    |> map_error(create_message(
      _,
      who <> " cannot copy the commit where the branch began: ",
    )),
  )
  Ok(folder <> "/" <> repository.prefix)
}

/// Runs one Git command in the repository of the package, and gives its
/// output.
pub fn run_in_repository(
  repository: Repository,
  arguments: List(String),
) -> Result(String, String) {
  run_text(
    "git",
    arguments: get_git_arguments(repository, arguments),
    folder: repository.folder,
  )
}

fn find_work_tree(root: String, who: String) -> Result(Repository, String) {
  use folder <- try(
    run_git(["rev-parse", "--show-toplevel"], root)
    |> map_error(create_message(
      _,
      who
        <> " compares with the base branch in Git, and "
        <> root
        <> " is not in a Git repository: ",
    )),
  )
  use prefix <- try(
    run_git(["rev-parse", "--show-prefix"], root)
    |> map_error(create_message(_, who <> " cannot read the branch from Git: ")),
  )
  Ok(Repository(git_dir: None, folder:, prefix:))
}

fn find_git_dir(
  root: String,
  git_dir git_dir: String,
  package_path package_path: String,
) -> Result(Repository, String) {
  use absolute <- try(
    run_git(["--git-dir=" <> git_dir, "rev-parse", "--absolute-git-dir"], ".")
    |> map_error(create_message(
      _,
      "--git-dir=" <> git_dir <> " does not name a Git folder: ",
    )),
  )
  Ok(Repository(
    git_dir: Some(absolute),
    folder: root,
    prefix: create_prefix(package_path),
  ))
}

/// `packages/shop` and `packages/shop/` give `packages/shop/`, and an
/// empty path gives an empty prefix.
fn create_prefix(package_path: String) -> String {
  case package_path, ends_with(package_path, "/") {
    "", _ -> ""
    _, True -> package_path
    _, False -> package_path <> "/"
  }
}

/// Makes the folder `$1`, and unpacks the files of the commit `$2` into it.
/// `$3` is the Git folder, or empty.
const copy_script =
  "mkdir -p \"$1\" && git ${3:+--git-dir=\"$3\"} archive --format=tar --output=\"$1.tar\" \"$2\" && tar -xf \"$1.tar\" -C \"$1\"; status=$?; rm -f \"$1.tar\"; exit $status"

fn find_start(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(BranchStart, String) {
  use reference <- try(find_base_reference(repository, base_branch:, who:))
  use commit <- try(
    run_in_repository(repository, [
      "merge-base",
      reference,
      "HEAD",
      ..get_merge_heads(repository)
    ])
    |> map_error(create_message(
      _,
      who <> " finds no commit where this branch began on " <> reference <> ": ",
    )),
  )
  Ok(StartedAt(commit:, repository:))
}

/// The commits of a merge that is not committed yet: one line of
/// `MERGE_HEAD` for each, and more than one for an octopus merge.
fn get_merge_heads(repository: Repository) -> List(String) {
  run_in_repository(repository, [
    "rev-parse",
    "--path-format=absolute",
    "--git-path",
    "MERGE_HEAD",
  ])
  |> try(read_text)
  |> map_result(split_lines)
  |> unwrap([])
}

fn read_text(path: String) -> Result(String, String) {
  read(path) |> replace_error("")
}

fn is_changed_file(
  path: String,
  root root: String,
  start start: String,
) -> Bool {
  read(join_root(root, path))
  |> map_result(normalize_line_ends)
  != read(join_root(start, path)) |> map_result(normalize_line_ends)
}

fn normalize_line_ends(text: String) -> String {
  replace(text, "\r\n", "\n")
}

/// The local branch, or else the branch of the remote `origin`.
fn find_base_reference(
  repository: Repository,
  base_branch base_branch: String,
  who who: String,
) -> Result(String, String) {
  case
    is_commit(repository, base_branch),
    is_commit(repository, "origin/" <> base_branch)
  {
    True, _ -> Ok(base_branch)
    False, True -> Ok("origin/" <> base_branch)
    False, False ->
      Error(
        who
        <> " finds no branch "
        <> base_branch
        <> " and no origin/"
        <> base_branch
        <> " to compare with. Fetch it first. In CI, fetch the whole history, such as with fetch-depth: 0",
      )
  }
}

fn is_commit(repository: Repository, reference: String) -> Bool {
  run_in_repository(repository, [
    "rev-parse",
    "--verify",
    "--quiet",
    reference <> "^{commit}",
  ])
  |> is_ok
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

/// The arguments of a Git command, after `--git-dir` when it is given.
fn get_git_arguments(
  repository: Repository,
  arguments: List(String),
) -> List(String) {
  case repository.git_dir {
    Some(git_dir) -> ["--git-dir=" <> git_dir, ..arguments]
    None -> arguments
  }
}

/// Runs a program in the folder. Gives its output without the last new
/// line, or its output as the error when it fails.
fn run_text(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, String) {
  run_bytes(program, arguments:, folder:)
  |> map_both(trim)
}

/// The output of a program with each byte as it is: `Ok` when its exit
/// code is 0.
fn run_bytes(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> Result(String, String) {
  case run_program(program, arguments:, folder:) {
    #(0, output) -> Ok(output)
    #(_status, output) -> Error(output)
  }
}

fn map_both(
  found: Result(String, String),
  change: fn(String) -> String,
) -> Result(String, String) {
  found |> map_result(change) |> map_error(change)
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
