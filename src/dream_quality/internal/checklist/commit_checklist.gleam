//// The checklist at each commit. When the standards ask for it, the word
//// `message` shows the items that fit the staged files, and the message
//// needs the line `Checklist: done`.

import dream_quality.{type Rule, type SourceMessage}
import dream_quality/internal/baseline/branch.{
  type BranchError, type GitFlags, type Repository, find_repository,
  format_branch_error, run_git_query, run_in_repository,
}
import dream_quality/internal/checklist/checklist_place.{is_asked_at_each_commit}
import dream_quality/internal/checklist/checklist_text.{
  create_commit_text, get_items,
}
import dream_quality/internal/files/rule_files.{is_skipped}
import dream_quality/standards.{type Standards, get_rules}
import gleam/list.{any, filter, filter_map, flat_map}
import gleam/option.{type Option, None, Some}
import gleam/result.{map, map_error, try}
import gleam/string.{drop_start, length, split, starts_with, trim_end}

/// What stopped the commit checklist before it could evaluate the paths.
pub type ChecklistError {
  /// The repository or its tree could not be read.
  TreeFailed(cause: BranchError)
  /// The staged diff failed.
  StagedPathsFailed(cause: BranchError)
}

/// The line that says that the author did the checks.
pub const done_line = "Checklist: done"

/// Describe a checklist failure for the commit command.
pub fn format_checklist_error(error: ChecklistError) -> String {
  case error {
    TreeFailed(cause:) -> format_branch_error(cause)
    StagedPathsFailed(cause:) -> add_staged_reason(format_branch_error(cause))
  }
}

/// The checklist for the same messages the command already checked: the
/// items that fit the staged files, and what to do. `None` when the
/// standards ask for no checklist at each commit, when no item fits, or
/// when the message has the line `Checklist: done`.
///
/// With `tree`, the staged files are those of that tree, as the
/// `commit-msg` hook gives it: Git commits from another index for
/// `git commit -a` and `git commit <path>`.
///
/// A failure keeps its cause and identifies the Git tree or the staged
/// files. The command renders the diagnostic.
pub fn run_commit_checklist(
  standards: Standards,
  messages messages: List(SourceMessage),
  root root: String,
  git git: GitFlags,
  tree tree: Option(String),
) -> Result(Option(String), ChecklistError) {
  case is_asked_at_each_commit(standards) {
    False -> Ok(None)
    True -> find_open_items(standards, messages:, root:, git:, tree:)
  }
}

fn find_open_items(
  standards: Standards,
  messages messages: List(SourceMessage),
  root root: String,
  git git: GitFlags,
  tree tree: Option(String),
) -> Result(Option(String), ChecklistError) {
  case any(flat_map(messages, get_lines), is_done_line) {
    True -> Ok(None)
    False -> find_fitting_items(standards, root:, git:, tree:)
  }
}

fn get_lines(source: SourceMessage) -> List(String) {
  [source.message.title, ..split(source.message.body, "\n")]
}

fn is_done_line(line: String) -> Bool {
  trim_end(line) == done_line
}

fn find_fitting_items(
  standards: Standards,
  root root: String,
  git git: GitFlags,
  tree tree: Option(String),
) -> Result(Option(String), ChecklistError) {
  use repository <- try(
    find_repository(root, given: git, who: "the checklist")
    |> map_error(TreeFailed),
  )
  use paths <- map(load_staged_paths(repository, tree))
  get_items(get_rules(standards))
  |> filter(has_fitting_path(_, paths))
  |> create_needed_text
}

/// The staged paths of the package, from the root of the package.
fn load_staged_paths(
  repository: Repository,
  tree: Option(String),
) -> Result(List(String), ChecklistError) {
  use arguments <- try(get_diff_arguments(repository, tree))
  run_in_repository(repository, arguments)
  |> map(split(_, "\n"))
  |> map(filter_map(_, trim_repository_prefix(_, repository.prefix)))
  |> map_error(StagedPathsFailed)
}

/// The index against `HEAD`, or the tree of `--tree` against the tree of
/// `HEAD`. Before the first commit, the tree is against an empty tree.
fn get_diff_arguments(
  repository: Repository,
  tree: Option(String),
) -> Result(List(String), ChecklistError) {
  case tree {
    None -> Ok(["diff", "--cached", "--name-only", "--no-renames"])
    Some(tree) -> {
      use head <- try(get_head_tree(repository))
      Ok(["diff-tree", "-r", "--name-only", "--no-renames", head, tree])
    }
  }
}

/// The tree of `HEAD`, or the empty tree before the first commit.
fn get_head_tree(repository: Repository) -> Result(String, ChecklistError) {
  use head <- try(
    run_git_query(repository, ["rev-parse", "-q", "--verify", "HEAD^{tree}"])
    |> map_error(TreeFailed),
  )
  case head {
    Some(tree) -> Ok(tree)
    None ->
      run_in_repository(repository, ["hash-object", "-t", "tree", "/dev/null"])
      |> map_error(TreeFailed)
  }
}

fn trim_repository_prefix(path: String, prefix: String) -> Result(String, Nil) {
  case path, starts_with(path, prefix) {
    "", _ -> Error(Nil)
    _, True -> Ok(drop_start(path, length(prefix)))
    _, False -> Error(Nil)
  }
}

fn add_staged_reason(reason: String) -> String {
  "the checklist cannot read the staged files from Git: " <> reason
}

fn has_fitting_path(rule: Rule, paths: List(String)) -> Bool {
  any(paths, fits(rule, _))
}

fn fits(rule: Rule, path: String) -> Bool {
  !is_skipped(rule, path)
}

fn create_needed_text(items: List(Rule)) -> Option(String) {
  case items {
    [] -> None
    [_, ..] ->
      Some(
        create_commit_text(items)
        <> "\n\nDo these checks. Then add the line "
        <> done_line
        <> " to the message.",
      )
  }
}
