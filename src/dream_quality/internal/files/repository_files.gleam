//// Reads the files that Git holds for a package: the files that it
//// tracks, the files that the commits of the branch added, and which of
//// some paths it ignores. Each path is relative to the root of the
//// package.

import dream_quality.{
  type AddedFile, type RepositoryFiles, AddedFile, create_repository_files,
}
import dream_quality/internal/baseline/branch.{
  type BranchStart, type Repository, OnBaseBranch, StartedAt,
}
import gleam/list.{
  all, any, contains, filter, filter_map, flat_map, fold, map, reverse,
}
import gleam/option.{None, Some}
import gleam/result.{try}
import gleam/string.{
  drop_start, repeat, split, split_once, starts_with, to_utf_codepoints,
  utf_codepoint_to_int,
}

/// A failed Git operation during the repository scan.
pub type RepositoryFilesError {
  /// Git failed while listing tracked paths or additions.
  ListingFailed(arguments: List(String), exit_code: Int, output: String)
  /// Git could not check the supplied paths against ignore rules.
  IgnoreCheckFailed(paths: List(String), exit_code: Int, output: String)
}

/// Preserve the original Git output for the command line.
pub fn format_repository_files_error(error: RepositoryFilesError) -> String {
  case error {
    ListingFailed(output:, ..) | IgnoreCheckFailed(output:, ..) -> output
  }
}

/// Reads the files of Git for the package of the repository. `start` says
/// where the branch began, and `ignore_paths` holds the paths to ask Git
/// about.
///
/// Returns the output of Git as the error when a command of Git fails.
pub fn load_repository_files(
  repository: Repository,
  start start: BranchStart,
  ignore_paths ignore_paths: List(String),
) -> Result(RepositoryFiles, RepositoryFilesError) {
  use tracked <- try(load_tracked_files(repository))
  use added <- try(load_added_files(repository, start:, tracked:))
  use ignored <- try(load_ignored_paths(repository, ignore_paths))
  Ok(create_repository_files(tracked:, added:, ignored:))
}

/// The staged files when the run judges `HEAD`, or the files of the commit
/// that it judges. A submodule, with the mode 160000, is not a file.
fn load_tracked_files(
  repository: Repository,
) -> Result(List(String), RepositoryFilesError) {
  let arguments = case repository.head {
    "HEAD" -> ["ls-files", "-s", "-z", "--full-name"]
    head -> ["ls-tree", "-r", "-z", "--full-tree", head]
  }
  use output <- try(run_git(repository, arguments))
  Ok(
    split(output, "\u{0}")
    |> filter_map(parse_tracked_entry)
    |> filter_map(trim_strict_prefix(_, repository.prefix)),
  )
}

/// `100644 <id> 0\tpath`, or `100644 blob <id>\tpath`.
fn parse_tracked_entry(entry: String) -> Result(String, Nil) {
  use #(meta, path) <- try(split_once(entry, "\t"))
  case starts_with(meta, "160000 ") {
    True -> Error(Nil)
    False -> Ok(path)
  }
}

/// The files that each commit of the branch added, with `--first-parent`
/// and `-m`, so that a merge counts the files that it brings in. With
/// `--no-renames`, a moved file counts as added. When a file was added more
/// than once, the last commit that added it counts.
fn load_added_files(
  repository: Repository,
  start start: BranchStart,
  tracked tracked: List(String),
) -> Result(List(AddedFile), RepositoryFilesError) {
  case start {
    OnBaseBranch -> Ok([])
    StartedAt(commit:, ..) -> {
      use output <- try(
        run_git(repository, [
          "log",
          "--no-renames",
          "-m",
          "--first-parent",
          "--diff-filter=A",
          "--name-only",
          "-z",
          "--format=%x01%h",
          commit <> ".." <> repository.head,
        ]),
      )
      Ok(
        split(output, "\u{1}")
        |> flat_map(parse_added_commit(_, repository.prefix))
        |> fold([], add_first_add)
        |> reverse
        |> map(set_kept(_, tracked)),
      )
    }
  }
}

/// `<id>\u{0}\n<path>\u{0}<path>\u{0}`. The text before the first record
/// is empty, so it has no id and no file.
fn parse_added_commit(record: String, prefix: String) -> List(AddedFile) {
  case split_once(record, "\u{0}") {
    Ok(#(commit, paths)) ->
      split(paths, "\u{0}")
      |> map(trim_line_break)
      |> filter_map(trim_strict_prefix(_, prefix))
      |> map(create_added_file(_, commit))
    Error(Nil) -> []
  }
}

fn trim_line_break(path: String) -> String {
  case starts_with(path, "\n") {
    True -> drop_start(path, 1)
    False -> path
  }
}

fn create_added_file(path: String, commit: String) -> AddedFile {
  AddedFile(path:, commit:, kept: True)
}

fn add_first_add(kept: List(AddedFile), file: AddedFile) -> List(AddedFile) {
  case any(kept, has_path(_, file.path)) {
    True -> kept
    False -> [file, ..kept]
  }
}

fn has_path(file: AddedFile, path: String) -> Bool {
  file.path == path
}

fn set_kept(file: AddedFile, tracked: List(String)) -> AddedFile {
  AddedFile(..file, kept: contains(tracked, file.path))
}

/// Asks `git check-ignore --no-index`, so that a tracked path is judged by
/// the patterns too. A path with a character that Git would quote in its
/// answer, such as `"` or a control character, is not asked, so it is
/// never reported as not ignored.
fn load_ignored_paths(
  repository: Repository,
  paths: List(String),
) -> Result(List(String), RepositoryFilesError) {
  case filter(paths, is_plain_path) {
    [] -> Ok([])
    asked ->
      run_check_ignore(
        repository,
        map(asked, join_repository_path(_, repository)),
      )
  }
}

/// Exit code 0: Git ignores some of the paths, and names them. Exit code
/// 1: Git ignores none. Any other exit code is a failure of Git.
fn run_check_ignore(
  repository: Repository,
  given: List(String),
) -> Result(List(String), RepositoryFilesError) {
  case
    run_program(
      "git",
      arguments: get_git_arguments(repository, [
        "-c",
        "core.quotePath=false",
        "check-ignore",
        "--no-index",
        "--",
        ..given
      ]),
      folder: repository.folder,
    )
  {
    #(0, output) ->
      Ok(
        split(output, "\n")
        |> filter(contains(given, _))
        |> map(trim_repository_prefix(_, repository)),
      )
    #(1, _) -> Ok([])
    #(code, output) -> Error(IgnoreCheckFailed(given, code, output))
  }
}

fn is_plain_path(path: String) -> Bool {
  to_utf_codepoints(path) |> all(is_plain_codepoint)
}

fn is_plain_codepoint(codepoint: UtfCodepoint) -> Bool {
  let number = utf_codepoint_to_int(codepoint)
  number >= 32 && is_printed_plain(number)
}

/// Whether the number is not DEL, a quote or a backslash.
fn is_printed_plain(number: Int) -> Bool {
  number != 127 && is_unquoted(number)
}

fn is_unquoted(number: Int) -> Bool {
  number != 34 && number != 92
}

/// Git reads a path from the folder where it runs: the root of the
/// repository, or the package itself when the run names the Git folder.
fn join_repository_path(path: String, repository: Repository) -> String {
  case repository.git_folder {
    Some(_) -> path
    None -> repository.prefix <> path
  }
}

fn trim_repository_prefix(path: String, repository: Repository) -> String {
  case repository.git_folder {
    Some(_) -> path
    None -> drop_start(path, string.length(repository.prefix))
  }
}

/// Whether the path starts with the prefix, and is longer.
fn is_strict_prefix(prefix: String, of path: String) -> Bool {
  starts_with(path, prefix) && path != prefix
}

fn trim_strict_prefix(path: String, prefix: String) -> Result(String, Nil) {
  case is_strict_prefix(prefix, of: path) {
    True -> Ok(drop_start(path, string.length(prefix)))
    False -> Error(Nil)
  }
}

fn run_git(
  repository: Repository,
  arguments: List(String),
) -> Result(String, RepositoryFilesError) {
  case
    run_program(
      "git",
      arguments: get_git_arguments(repository, arguments),
      folder: repository.folder,
    )
  {
    #(0, output) -> Ok(output)
    #(code, output) -> Error(ListingFailed(arguments, code, output))
  }
}

/// With a Git folder, the run is in a copy of the package, and the root of
/// the copy of the repository is above it: one folder up for each folder of
/// the prefix. Git runs in the folder of the package and reads a relative
/// work tree from there, so the work tree is only the climb.
fn get_git_arguments(
  repository: Repository,
  arguments: List(String),
) -> List(String) {
  case repository.git_folder {
    Some(git_folder) -> [
      "--git-dir=" <> git_folder,
      "--work-tree=./" <> get_climb(repository.prefix),
      ..arguments
    ]
    None -> arguments
  }
}

fn get_climb(prefix: String) -> String {
  repeat("../", list.length(split(prefix, "/")) - 1)
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
