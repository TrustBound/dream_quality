//// The messages that a full run and `check` give the rules of messages:
//// the commits that the branch adds, the name of the branch, and the
//// title and the text of a pull request from a file. Old commits cannot
//// change, so a run never reads them.

import dream_quality.{
  type Comments, type LineBelowTitle, type Message, type MessageKind,
  type SourceMessage, BranchName, Commit, EmptyLineBelowTitle, FixupCommit,
  MergeCommit, Message, NothingBelowTitle, PullRequest, SourceMessage,
  create_checked_comments, create_comments, create_message, no_comments,
}
import dream_quality/internal/baseline/branch.{
  type BranchStart, type GitFlags, type Repository, GitNotStarted, NoRepository,
  OnBaseBranch, StartedAt, find_branch_start, find_repository, load_repository,
  normalize_line_ends, run_git_query, run_in_repository,
}
import dream_quality/internal/messages/cleanup_flag.{
  CleanupFlagGiven, CleanupUnknown, NoCleanupFlag, load_cleanup_flag,
}
import dream_quality/internal/messages/message_text.{
  type Cleanup, Default, clean_message, get_cleanup, get_comment_lines,
}
import dream_quality/internal/system/failure.{ReadFailed, format_failure}
import gleam/dynamic/decode.{
  type Decoder, field, optional, optional_field, success,
}
import gleam/json.{parse}
import gleam/list.{
  any, append, contains, drop, filter_map, find, flatten, length, map, reverse,
}
import gleam/option.{type Option, None, Some, then, values}
import gleam/result.{map_error, replace_error, try, unwrap}
import gleam/string.{join, slice, split, starts_with, trim_end}
import simplifile.{type FileError, Enoent, describe_error, read}

/// What the command line says about the messages.
pub type MessageFlags {
  MessageFlags(
    /// `--commits=<a>..<b>`: the commits to read in place of those of the
    /// branch.
    commits: Option(String),
    /// `--pull-request=<file>`: a JSON file with the title and the body.
    pull_request: Option(String),
    /// The word `check`, where a rule with no input stops the run. A full
    /// run leaves out the rules of branch names when Git checked out no
    /// branch, and says so.
    check: Bool,
  )
}

/// The messages that the run read, and why it could not read others. Each
/// reason makes the run incomplete.
pub type MessagesRead {
  MessagesRead(
    messages: List(SourceMessage),
    reasons: List(String),
    /// What the run left out, in one line each.
    notes: List(String),
    /// The full names of the commits that the run read, which a `Nolint:`
    /// line can name.
    commits: List(String),
  )
}

/// The title, the body and the labels of a pull request in its file.
/// GitHub gives `null` for a pull request with no body. A file with no
/// `labels` gives `None`.
type PullRequestText {
  PullRequestText(
    title: String,
    body: Option(String),
    labels: Option(List(String)),
  )
}

/// What Git says about a message that it has not committed yet.
type MessageSettings {
  MessageSettings(
    cleanup: Cleanup,
    edited: Bool,
    comment: String,
    /// `core.commentChar` is `auto`: Git picks the sign from the text
    /// before the editor opened, which the hook does not see.
    picked_comment: Bool,
    parents: Int,
    author: String,
  )
}

/// One commit of the log.
type LoggedCommit {
  LoggedCommit(hash: String, message: Message)
}

/// The flags of a run that gives none of them.
pub const no_message_flags =
  MessageFlags(commits: None, pull_request: None, check: False)

/// Reads the messages of the kinds that the rules read. With no kind, it
/// reads nothing, and needs no Git.
pub fn read_messages(
  kinds: List(MessageKind),
  root root: String,
  git git: GitFlags,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  case kinds {
    [] -> MessagesRead(messages: [], reasons: [], notes: [], commits: [])
    _ ->
      read_kinds(
        kinds,
        repository: find_repository(root, given: git, who: "the run")
          |> map_error(create_no_git_reason),
        base_branch:,
        flags:,
      )
  }
}

/// Reads the commit message in `path` that the `commit-msg` hook gives,
/// and cleans it as Git will. An empty message gives none: Git makes no
/// commit with it. During a merge, the message is a merge commit.
pub fn read_message_file(
  path: String,
  root root: String,
  git git: GitFlags,
) -> Result(List(SourceMessage), String) {
  use text <- try(read(path) |> map_error(create_file_reason(_, path)))
  use settings <- try(load_message_settings(root, git))
  clean_message(
    text,
    cleanup: settings.cleanup,
    edited: settings.edited,
    comment: settings.comment,
  )
  |> create_written_messages(settings, comments: read_comments(text, settings))
  |> Ok
}

/// The message of a commit from the text of `git log --format=%B`: the
/// first line is the title, and the text after the empty line is the body.
pub fn create_commit_message(
  text: String,
  parents parents: Int,
  author author: String,
) -> Message {
  let message = create_message(kind: Commit, text: trim_end(text))
  Message(..message, kind: get_commit_kind(message.title, parents), author:)
}

/// The lines that the cleanup removes as comments. With `auto`, Git can
/// have picked another sign, so it can keep them. Else Git removes them,
/// unless the command of the commit changed the cleanup, which the tool
/// finds out only when a rule asks.
fn read_comments(text: String, settings: MessageSettings) -> Comments {
  let lines =
    get_comment_lines(
      text,
      cleanup: settings.cleanup,
      edited: settings.edited,
      comment: settings.comment,
    )
  create_read_comments(lines, picked: settings.picked_comment)
}

/// Git removes the comment lines when the tool finds the Git process and
/// no cleanup flag in its arguments. When the tool cannot tell, Git can
/// keep them, so the answer is false, as `is_removed_by_git` states.
fn is_cleanup_certain() -> Bool {
  case load_cleanup_flag() {
    NoCleanupFlag -> True
    CleanupFlagGiven | CleanupUnknown(_) -> False
  }
}

/// The comments of the lines. When the person picked the comment sign,
/// Git can keep them; else the tool checks the cleanup when a rule asks.
fn create_read_comments(lines: List(String), picked picked: Bool) -> Comments {
  case lines, picked {
    [], _ -> no_comments
    _, True -> create_comments(lines, removed: False)
    _, False -> create_checked_comments(lines, check: is_cleanup_certain)
  }
}

/// With no repository, a full run reads only the file of a pull request,
/// and says one time why it read no other message. `check` stops for it.
fn read_kinds(
  kinds: List(MessageKind),
  repository repository: Result(Repository, String),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  case repository, flags.check {
    Error(reason), False ->
      MessagesRead(
        ..combine_reads([
          read_pull_request_kind(kinds, file: flags.pull_request),
        ]),
        notes: create_no_git_notes(kinds, reason),
      )
    Error(reason), True ->
      MessagesRead(
        ..combine_reads([
          read_pull_request_kind(kinds, file: flags.pull_request),
        ]),
        reasons: create_no_git_notes(kinds, reason),
      )
    Ok(found), _ ->
      read_git_kinds(kinds, repository: found, base_branch:, flags:)
  }
}

fn create_no_git_reason(reason: String) -> String {
  "The rules of messages did not read Git: " <> reason <> "."
}

/// The line about a missing repository, only when a kind needs Git.
fn create_no_git_notes(
  kinds: List(MessageKind),
  reason: String,
) -> List(String) {
  case any(kinds, is_git_kind) {
    True -> [reason]
    False -> []
  }
}

fn is_git_kind(kind: MessageKind) -> Bool {
  kind != PullRequest
}

fn read_git_kinds(
  kinds: List(MessageKind),
  repository repository: Repository,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  let #(branch, branch_notes) =
    read_branch_kind(kinds, repository:, base_branch:, check: flags.check)
  let #(commits, commit_notes) =
    read_commit_kinds(kinds, repository: Ok(repository), base_branch:, flags:)
  MessagesRead(
    ..combine_reads([
      result.map(commits, map(_, create_commit_source)),
      branch,
      read_pull_request_kind(kinds, file: flags.pull_request),
    ]),
    notes: append(commit_notes, branch_notes),
    commits: commits |> unwrap([]) |> map(get_hash),
  )
}

fn get_hash(commit: LoggedCommit) -> String {
  commit.hash
}

/// With no repository, Git has no settings, and the message is a commit
/// that a person wrote in an editor.
const default_settings =
  MessageSettings(
    cleanup: Default,
    edited: True,
    comment: "#",
    picked_comment: False,
    parents: 1,
    author: "",
  )

fn combine_reads(
  reads: List(Result(List(SourceMessage), String)),
) -> MessagesRead {
  MessagesRead(
    messages: reads |> filter_map(keep_messages) |> flatten,
    reasons: filter_map(reads, keep_reason),
    notes: [],
    commits: [],
  )
}

fn keep_messages(
  read: Result(List(SourceMessage), String),
) -> Result(List(SourceMessage), Nil) {
  replace_error(read, Nil)
}

fn keep_reason(
  read: Result(List(SourceMessage), String),
) -> Result(String, Nil) {
  case read {
    Ok(_messages) -> Error(Nil)
    Error(reason) -> Ok(reason)
  }
}

/// The commits, and the notes of a full run. A full run that finds no
/// start of the branch, such as in a repository with no base branch,
/// reads no commit and says so. `check` stops for it.
fn read_commit_kinds(
  kinds: List(MessageKind),
  repository repository: Result(Repository, String),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), String), List(String)) {
  case any(kinds, is_commit_kind) {
    True -> read_commits(repository, base_branch:, flags:)
    False -> #(Ok([]), [])
  }
}

fn is_commit_kind(kind: MessageKind) -> Bool {
  contains([Commit, MergeCommit, FixupCommit], kind)
}

fn read_commits(
  repository: Result(Repository, String),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), String), List(String)) {
  case repository {
    Ok(repository) -> read_commits_of(repository, base_branch:, flags:)
    Error(reason) -> #(Error(reason), [])
  }
}

fn read_commits_of(
  repository: Repository,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), String), List(String)) {
  case get_range(repository, base_branch:, range: flags.commits), flags.check {
    Ok(range), _ -> #(read_range(repository, range), [])
    Error(reason), True -> #(Error(reason), [])
    Error(reason), False -> #(Ok([]), [create_no_start_note(reason)])
  }
}

fn create_no_start_note(reason: String) -> String {
  "The rules of commits did not run: " <> reason <> "."
}

/// The commits of `--commits`, else those that the branch adds. On the base
/// branch, the branch adds none.
fn get_range(
  repository: Repository,
  base_branch base_branch: String,
  range range: Option(String),
) -> Result(Option(String), String) {
  case range {
    Some(given) -> Ok(Some(given))
    None -> find_range(repository, base_branch)
  }
}

/// A repository with no commit yet, before its first commit, has no
/// commit to read, as on the base branch.
fn find_range(
  repository: Repository,
  base_branch: String,
) -> Result(Option(String), String) {
  find_branch_start(repository, base_branch:, who: "the rules of commits")
  |> result.map(get_start_range)
}

fn get_start_range(start: BranchStart) -> Option(String) {
  case start {
    OnBaseBranch -> None
    StartedAt(commit:, repository:) -> Some(commit <> ".." <> repository.head)
  }
}

fn read_range(
  repository: Repository,
  range: Option(String),
) -> Result(List(LoggedCommit), String) {
  case range {
    None -> Ok([])
    Some(range) -> read_log(repository, range)
  }
}

/// Each commit is a record that ends with the byte 0x1E, and its fields
/// end with the byte 0x1F, so no text of a message can split it.
fn read_log(
  repository: Repository,
  range: String,
) -> Result(List(LoggedCommit), String) {
  use log <- try(
    run_in_repository(repository, [
      "log", "--reverse", "--format=%H%x1f%P%x1f%an <%ae>%x1f%B%x1e",
      "--end-of-options", range, "--",
    ])
    |> map_error(create_log_reason(_, range)),
  )
  let commits = filter_map(split(log, "\u{1e}"), parse_record)
  use Nil <- try(check_whole_history(repository, commits))
  Ok(commits)
}

fn create_log_reason(output: String, range: String) -> String {
  "the rules of commits cannot read the commits " <> range <> ": " <> output
}

fn parse_record(record: String) -> Result(LoggedCommit, Nil) {
  case split(drop_line_break(record), "\u{1f}") {
    [hash, parents, author, text] ->
      Ok(LoggedCommit(
        hash:,
        message: create_commit_message(
          text,
          parents: length(split(parents, " ")),
          author:,
        ),
      ))
    _ -> Error(Nil)
  }
}

/// Git puts a line break between two records.
fn drop_line_break(record: String) -> String {
  case record {
    "\n" <> rest -> rest
    _ -> record
  }
}

fn create_commit_source(commit: LoggedCommit) -> SourceMessage {
  SourceMessage(
    place: "commit " <> slice(commit.hash, 0, 7),
    message: commit.message,
  )
}

/// In a shallow clone, Git lists the commits that it has, with no error.
/// A commit of the range whose parents are cut means that commits are
/// missing.
fn check_whole_history(
  repository: Repository,
  commits: List(LoggedCommit),
) -> Result(Nil, String) {
  use cut <- try(read_shallow_commits(repository))
  case find(commits, is_cut(_, cut)) {
    Ok(commit) ->
      Error(
        "the history of the branch is cut at commit "
        <> slice(commit.hash, 0, 7)
        <> ", so the rules of commits cannot read each commit of the branch: fetch the whole history, such as with fetch-depth: 0",
      )
    Error(Nil) -> Ok(Nil)
  }
}

/// The commits where a shallow clone is cut. A clone with all of its
/// history has no `shallow` file.
fn read_shallow_commits(
  repository: Repository,
) -> Result(List(String), String) {
  use path <- try(git_path(repository, "shallow"))
  use text <- try(read_text_if_there(path))
  Ok(split(option.unwrap(text, ""), "\n"))
}

fn git_path(repository: Repository, name: String) -> Result(String, String) {
  run_in_repository(repository, [
    "rev-parse", "--path-format=absolute", "--git-path", name,
  ])
}

/// The text of a file of Git, or `None` when it is not there.
fn read_text_if_there(path: String) -> Result(Option(String), String) {
  case read(path) {
    Ok(text) -> Ok(Some(text))
    Error(Enoent) -> Ok(None)
    Error(error) -> Error(format_failure(ReadFailed(path, error)))
  }
}

fn is_cut(commit: LoggedCommit, cut: List(String)) -> Bool {
  contains(cut, commit.hash)
}

fn get_commit_kind(title: String, parents: Int) -> MessageKind {
  case parents > 1, is_fixup(title) {
    True, _ -> MergeCommit
    False, True -> FixupCommit
    False, False -> Commit
  }
}

fn is_fixup(title: String) -> Bool {
  any(["fixup!", "squash!", "amend!"], starts_with(title, _))
}

/// A pull request has its title apart from its text, so its text reads as
/// a body after an empty line.
fn get_line_below_title(body: String) -> LineBelowTitle {
  case body {
    "" -> NothingBelowTitle
    _ -> EmptyLineBelowTitle
  }
}

/// The name of the branch, and the note of a full run when Git checked
/// out no branch.
fn read_branch_kind(
  kinds: List(MessageKind),
  repository repository: Repository,
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), String), List(String)) {
  case contains(kinds, BranchName) {
    True ->
      place_read_branch(read_branch_name(repository), base_branch:, check:)
    False -> #(Ok([]), [])
  }
}

fn place_read_branch(
  read: Result(Option(String), String),
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), String), List(String)) {
  case read {
    Ok(name) -> place_branch(name, base_branch:, check:)
    Error(reason) -> #(Error(reason), [])
  }
}

fn place_branch(
  name: Option(String),
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), String), List(String)) {
  case name, check {
    Some(name), _ -> #(Ok(create_branch_messages(name, base_branch)), [])
    None, True -> #(Error(no_branch_reason), [])
    None, False -> #(Ok([]), [no_branch_note])
  }
}

const no_branch_reason =
  "the rules of the branch name have no branch: Git checked out no branch, so give its name with --branch=<name>"

const no_branch_note =
  "Git checked out no branch, so the rules of the branch name did not run. Give its name with --branch=<name>."

/// The name of `--branch`, else the branch that Git checked out, else the
/// branch of a rebase that stopped. `None` when there is none.
fn read_branch_name(repository: Repository) -> Result(Option(String), String) {
  case repository.branch {
    Some(name) -> Ok(Some(name))
    None -> read_checked_out_branch(repository)
  }
}

/// `symbolic-ref --quiet` ends with the exit code 1 when Git checked out
/// no branch.
fn read_checked_out_branch(
  repository: Repository,
) -> Result(Option(String), String) {
  use branch <- try(
    run_git_query(repository, ["symbolic-ref", "--quiet", "--short", "HEAD"]),
  )
  use merge <- try(read_rebase_branch(repository, "rebase-merge"))
  use apply <- try(read_rebase_branch(repository, "rebase-apply"))
  Ok(first_some([branch, merge, apply]))
}

fn first_some(found: List(Option(String))) -> Option(String) {
  case values(found) {
    [name, ..] -> Some(name)
    [] -> None
  }
}

/// During a rebase, Git keeps the name of the branch in
/// `rebase-merge/head-name` or `rebase-apply/head-name`.
/// No rebase has no such file, and a rebase of a commit that is no
/// branch has no `refs/heads/` there.
fn read_rebase_branch(
  repository: Repository,
  folder: String,
) -> Result(Option(String), String) {
  use path <- try(git_path(repository, folder <> "/head-name"))
  use text <- try(read_text_if_there(path))
  Ok(then(text, drop_heads))
}

fn drop_heads(reference: String) -> Option(String) {
  case trim_end(reference) {
    "refs/heads/" <> name -> Some(name)
    _ -> None
  }
}

/// The base branch is not a branch that somebody proposes, so its name is
/// not checked.
fn create_branch_messages(
  name: String,
  base_branch: String,
) -> List(SourceMessage) {
  case name == base_branch {
    True -> []
    False -> [
      SourceMessage(
        place: "branch " <> name,
        message: Message(
          kind: BranchName,
          title: name,
          body: "",
          author: "",
          labels: None,
          comments: no_comments,
          below_title: NothingBelowTitle,
        ),
      ),
    ]
  }
}

fn read_pull_request_kind(
  kinds: List(MessageKind),
  file file: Option(String),
) -> Result(List(SourceMessage), String) {
  case contains(kinds, PullRequest), file {
    True, Some(file) -> read_pull_request(file)
    _, _ -> Ok([])
  }
}

fn read_pull_request(file: String) -> Result(List(SourceMessage), String) {
  use text <- try(
    read(file)
    |> map_error(create_unread_reason(_, file)),
  )
  use pull_request <- try(
    parse(text, pull_request_decoder())
    |> replace_error(
      "--pull-request="
      <> file
      <> " is not JSON with a title and a body, such as {\"title\": \"Add the cart\", \"body\": \"Why\"}",
    ),
  )
  let body =
    pull_request.body
    |> option.unwrap("")
    |> normalize_line_ends
    |> trim_end
  Ok([
    SourceMessage(
      place: "pull request",
      message: Message(
        kind: PullRequest,
        title: normalize_line_ends(pull_request.title),
        body:,
        author: "",
        labels: pull_request.labels,
        comments: no_comments,
        below_title: get_line_below_title(body),
      ),
    ),
  ])
}

fn create_unread_reason(error: FileError, file: String) -> String {
  "--pull-request=" <> file <> " cannot be read: " <> describe_error(error)
}

fn pull_request_decoder() -> Decoder(PullRequestText) {
  use title <- field("title", decode.string)
  use body <- field("body", optional(decode.string))
  use labels <- optional_field(
    "labels",
    None,
    optional(decode.list(label_decoder())),
  )
  success(PullRequestText(title:, body:, labels:))
}

fn label_decoder() -> Decoder(String) {
  use name <- field("name", decode.string)
  success(name)
}

fn create_file_reason(error: FileError, path: String) -> String {
  "message cannot read " <> path <> ": " <> describe_error(error)
}

/// Git sets `GIT_EDITOR` to `:` when it opens no editor.
/// The settings of Git for the message. A message file needs no Git: with
/// no repository, whatever Git said, it has the settings of Git with no
/// setting. A failure to read a setting of a repository stops the run.
fn load_message_settings(
  root: String,
  git: GitFlags,
) -> Result(MessageSettings, String) {
  case load_repository(root, given: git) {
    Ok(repository) -> read_message_settings(repository)
    Error(GitNotStarted(..)) | Error(NoRepository(..)) -> Ok(default_settings)
  }
}

fn read_message_settings(
  repository: Repository,
) -> Result(MessageSettings, String) {
  use comment_setting <- try(read_setting(repository, "core.commentChar"))
  use cleanup <- try(read_setting(repository, "commit.cleanup"))
  use editor <- try(run_git_query(repository, ["var", "GIT_EDITOR"]))
  use parents <- try(count_parents(repository))
  use author <- try(run_in_repository(repository, ["var", "GIT_AUTHOR_IDENT"]))
  Ok(MessageSettings(
    cleanup: get_cleanup(cleanup),
    edited: is_edited(editor),
    comment: get_comment_sign(comment_setting),
    picked_comment: comment_setting == "auto",
    parents:,
    author: drop_time(author),
  ))
}

/// Git sets `GIT_EDITOR` to `:` when it opens no editor. With no editor
/// at all, `git var` ends with the exit code 1: Git then commits only a
/// message that it is given, and does not edit it.
fn is_edited(editor: Option(String)) -> Bool {
  case editor {
    Some(":") | None -> False
    Some(_) -> True
  }
}

/// A setting that is not set is an empty text: each reader of a setting
/// gives the default of Git for it.
fn read_setting(
  repository: Repository,
  name: String,
) -> Result(String, String) {
  run_git_query(repository, ["config", "--get", name])
  |> result.map(option.unwrap(_, ""))
}

/// With `auto`, Git picks a sign that no line of the message starts with,
/// before the editor opens. The tool cleans with `#` then, and does not
/// take the lines for removed.
fn get_comment_sign(setting: String) -> String {
  case setting {
    "" | "auto" -> "#"
    sign -> sign
  }
}

/// A merge that is not committed yet has `MERGE_HEAD`.
fn count_parents(repository: Repository) -> Result(Int, String) {
  use merge <- try(
    run_git_query(repository, ["rev-parse", "--quiet", "--verify", "MERGE_HEAD"]),
  )
  case merge {
    Some(_head) -> Ok(2)
    None -> Ok(1)
  }
}

/// `git var GIT_AUTHOR_IDENT` ends with the time and the time zone.
fn drop_time(ident: String) -> String {
  split(ident, " ") |> reverse |> drop(2) |> reverse |> join(" ")
}

fn create_written_messages(
  text: String,
  settings: MessageSettings,
  comments comments: Comments,
) -> List(SourceMessage) {
  case text {
    "" -> []
    _ -> [
      SourceMessage(
        place: "commit message",
        message: Message(
          ..create_commit_message(
            text,
            parents: settings.parents,
            author: settings.author,
          ),
          comments:,
        ),
      ),
    ]
  }
}
