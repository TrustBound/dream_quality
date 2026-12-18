//// The checklist at each commit. When the standards ask for it, the word
//// `message` shows the items that fit the staged files, and the message
//// needs the line `Checklist: done`.

import dream_quality.{type Rule, type SourceMessage}
import dream_quality/internal/baseline/branch.{
  type GitFlags, type Repository, find_repository, run_in_repository,
}
import dream_quality/internal/checklist/checklist_place.{is_asked_at_each_commit}
import dream_quality/internal/checklist/checklist_text.{
  create_commit_text, get_items,
}
import dream_quality/internal/files/rule_files.{is_skipped}
import dream_quality/internal/messages/read_messages.{read_message_file}
import dream_quality/standards.{type Standards, get_rules}
import gleam/list.{any, filter, filter_map, first, flat_map}
import gleam/option.{type Option, None, Some}
import gleam/result.{map, map_error, try, unwrap, values}
import gleam/string.{drop_start, length, split, starts_with, trim_end}

/// The line that says that the author did the checks.
pub const done_line = "Checklist: done"

/// The text of the checklist that the commit in `file` still needs: the
/// items that fit the staged files, and what to do. `None` when the
/// standards ask for no checklist at each commit, when no item fits, or
/// when the message has the line `Checklist: done`.
///
/// With `tree`, the staged files are those of that tree, as the
/// `commit-msg` hook gives it: Git commits from another index for
/// `git commit -a` and `git commit <path>`.
///
/// Returns a message when the message cannot be read, or when Git cannot
/// list the staged files.
pub fn check_commit_checklist(
  standards: Standards,
  file file: String,
  root root: String,
  git git: GitFlags,
  tree tree: Option(String),
) -> Result(Option(String), String) {
  case is_asked_at_each_commit(standards) {
    True -> check_message(standards, file:, root:, git:, tree:)
    False -> Ok(None)
  }
}

fn check_message(
  standards: Standards,
  file file: String,
  root root: String,
  git git: GitFlags,
  tree tree: Option(String),
) -> Result(Option(String), String) {
  use messages <- try(read_message_file(file, root:, git:))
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
) -> Result(Option(String), String) {
  use repository <- try(find_repository(root, given: git, who: "the checklist"))
  use paths <- map(read_staged_paths(repository, tree))
  get_items(get_rules(standards))
  |> filter(fits_any(_, paths))
  |> create_needed_text
}

/// The staged paths of the package, from the root of the package.
fn read_staged_paths(
  repository: Repository,
  tree: Option(String),
) -> Result(List(String), String) {
  run_in_repository(repository, get_diff_arguments(repository, tree))
  |> map(split(_, "\n"))
  |> map(filter_map(_, drop_prefix(_, repository.prefix)))
  |> map_error(add_staged_reason)
}

/// The index against `HEAD`, or the tree of `--tree` against the tree of
/// `HEAD`. Before the first commit, the tree is against an empty tree.
fn get_diff_arguments(
  repository: Repository,
  tree: Option(String),
) -> List(String) {
  case tree {
    None -> ["diff", "--cached", "--name-only", "--no-renames"]
    Some(tree) -> [
      "diff-tree",
      "-r",
      "--name-only",
      "--no-renames",
      get_head_tree(repository),
      tree,
    ]
  }
}

fn get_head_tree(repository: Repository) -> String {
  [
    run_in_repository(repository, ["rev-parse", "-q", "--verify", "HEAD^{tree}"]),
    run_in_repository(repository, ["hash-object", "-t", "tree", "/dev/null"]),
  ]
  |> values
  |> first
  |> unwrap("")
}

fn drop_prefix(path: String, prefix: String) -> Result(String, Nil) {
  case path, starts_with(path, prefix) {
    "", _ -> Error(Nil)
    _, True -> Ok(drop_start(path, length(prefix)))
    _, False -> Error(Nil)
  }
}

fn add_staged_reason(reason: String) -> String {
  "the checklist cannot read the staged files from Git: " <> reason
}

fn fits_any(rule: Rule, paths: List(String)) -> Bool {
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
