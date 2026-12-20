//// The messages that a full run and `check` give the rules of messages:
//// the commits that the branch adds, the name of the branch, and the
//// title and the text of a pull request from a file. Old commits cannot
//// change, so a run never reads them.

import dream_quality.{
  type Comments, type LineBelowTitle, type Message, type MessageKind,
  type SourceMessage, BranchName, Commit, EmptyLineBelowTitle, FixupCommit,
  MergeCommit, Message, NothingBelowTitle, PullRequest, SourceMessage,
  create_checked_comments, create_kept_comments, create_message, no_comments,
}
import dream_quality/internal/baseline/branch.{
  type BranchStart, type GitFlags, type Repository, GitNotStarted, NoRepository,
  OnBaseBranch, StartedAt, find_branch_start, find_repository, load_repository,
  omit_carriage_returns, run_git_query, run_in_repository,
}
import dream_quality/internal/messages/cleanup_flag.{
  CleanupFlagGiven, CleanupUnknown, NoCleanupFlag, load_cleanup_flag,
}
import dream_quality/internal/messages/message_text.{
  type Cleanup, Default, apply_message_cleanup, get_cleanup, get_comment_lines,
}
import gleam/dynamic/decode.{
  type Decoder, field, optional, optional_field, success,
}
import gleam/json.{parse}
import gleam/list.{
  any, append, contains, drop, filter_map, find, flatten, length, map, reverse,
}
import gleam/option.{type Option, None, Some, then, values}
import gleam/result.{map_error, partition, replace_error, try, unwrap}
import gleam/string.{join, slice, split, starts_with, trim_end}
import simplifile.{type FileError, Enoent, read}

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
    reasons: List(MessageReadError),
    /// What the run left out, in one line each.
    notes: List(MessageNote),
    /// The full names of the commits that the run read, which a `Nolint:`
    /// line can name.
    commits: List(String),
  )
}

/// Why the run read no message of a kind. The command line writes each one
/// with `format_message_read_error`.
pub type MessageReadError {
  /// The commit message file that the `commit-msg` hook gives.
  MessageFileUnread(path: String, cause: FileError)
  /// The file of `--pull-request`.
  PullRequestUnread(file: String, cause: FileError)
  /// The file of `--pull-request` is not JSON with a title and a body.
  PullRequestNotJson(file: String)
  /// The run found no repository of Git. The reason is the words of the
  /// module that looks for the repository.
  GitUnreadable(reason: String)
  /// Git gave no log of the commits of the range.
  CommitsUnread(range: String, output: String)
  /// The history of the branch stops at this commit, so the run cannot
  /// read each commit of the branch.
  HistoryCut(commit: String)
  /// A command of Git failed. The output is the words that Git, or the
  /// module that runs Git, gave.
  GitFailed(output: String)
  /// A file in the folder of Git exists but does not read.
  GitFileUnread(path: String, cause: FileError)
  /// The check found no branch checked out and no name given.
  NoBranchCheckedOut
}

/// Why a run that is not a check left out a kind of message.
pub type MessageNote {
  /// The run read no repository of Git.
  GitNotRead(error: MessageReadError)
  /// The run found no start of the branch, so it read no commit.
  CommitsNotStarted(error: MessageReadError)
  /// Git checked out no branch, so the rules of the branch name did not run.
  BranchNotRun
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
pub fn load_messages(
  kinds: List(MessageKind),
  root root: String,
  git git: GitFlags,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  case kinds {
    [] -> MessagesRead(messages: [], reasons: [], notes: [], commits: [])
    _ ->
      load_message_kinds(
        kinds,
        repository: find_repository(root, given: git, who: "the run")
          |> map_error(GitUnreadable),
        base_branch:,
        flags:,
      )
  }
}

/// Reads the commit message in `path` that the `commit-msg` hook gives,
/// and cleans it as Git will. An empty message gives none: Git makes no
/// commit with it. During a merge, the message is a merge commit.
pub fn load_message_file(
  path: String,
  root root: String,
  git git: GitFlags,
) -> Result(List(SourceMessage), MessageReadError) {
  use text <- try(read(path) |> map_error(MessageFileUnread(path:, cause: _)))
  use settings <- try(load_message_settings(root, git))
  apply_message_cleanup(
    text,
    cleanup: settings.cleanup,
    edited: settings.edited,
    comment: settings.comment,
  )
  |> create_written_messages(settings, comments: parse_comments(text, settings))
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
fn parse_comments(text: String, settings: MessageSettings) -> Comments {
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
    _, True -> create_kept_comments(lines)
    _, False -> create_checked_comments(lines, check: is_cleanup_certain)
  }
}

/// With no repository, a full run reads only the file of a pull request,
/// and says one time why it read no other message. `check` stops for it.
fn load_message_kinds(
  kinds: List(MessageKind),
  repository repository: Result(Repository, MessageReadError),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  case repository, flags.check {
    Error(reason), False ->
      MessagesRead(
        ..create_messages_read([
          load_pull_request_kind(kinds, file: flags.pull_request),
        ]),
        notes: create_no_git_notes(kinds, reason),
      )
    Error(reason), True ->
      MessagesRead(
        ..create_messages_read([
          load_pull_request_kind(kinds, file: flags.pull_request),
        ]),
        reasons: create_no_git_reasons(kinds, reason),
      )
    Ok(found), _ ->
      load_git_kinds(kinds, repository: found, base_branch:, flags:)
  }
}

/// The line about a missing repository, only when a kind needs Git.
fn create_no_git_notes(
  kinds: List(MessageKind),
  error: MessageReadError,
) -> List(MessageNote) {
  case any(kinds, is_git_kind) {
    True -> [GitNotRead(error)]
    False -> []
  }
}

fn create_no_git_reasons(
  kinds: List(MessageKind),
  error: MessageReadError,
) -> List(MessageReadError) {
  case any(kinds, is_git_kind) {
    True -> [error]
    False -> []
  }
}

fn is_git_kind(kind: MessageKind) -> Bool {
  kind != PullRequest
}

fn load_git_kinds(
  kinds: List(MessageKind),
  repository repository: Repository,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> MessagesRead {
  let #(branch, branch_notes) =
    load_branch_kind(kinds, repository:, base_branch:, check: flags.check)
  let #(commits, commit_notes) =
    load_commit_kinds(kinds, repository: Ok(repository), base_branch:, flags:)
  MessagesRead(
    ..create_messages_read([
      result.map(commits, map(_, create_commit_source)),
      branch,
      load_pull_request_kind(kinds, file: flags.pull_request),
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

fn create_messages_read(
  reads: List(Result(List(SourceMessage), MessageReadError)),
) -> MessagesRead {
  let #(messages, reasons) = partition(reads)
  MessagesRead(
    messages: messages |> reverse |> flatten,
    reasons: reverse(reasons),
    notes: [],
    commits: [],
  )
}

/// The commits, and the notes of a full run. A full run that finds no
/// start of the branch, such as in a repository with no base branch,
/// reads no commit and says so. `check` stops for it.
fn load_commit_kinds(
  kinds: List(MessageKind),
  repository repository: Result(Repository, MessageReadError),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), MessageReadError), List(MessageNote)) {
  case any(kinds, is_commit_kind) {
    True -> load_commits(repository, base_branch:, flags:)
    False -> #(Ok([]), [])
  }
}

fn is_commit_kind(kind: MessageKind) -> Bool {
  contains([Commit, MergeCommit, FixupCommit], kind)
}

fn load_commits(
  repository: Result(Repository, MessageReadError),
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), MessageReadError), List(MessageNote)) {
  case repository {
    Ok(repository) -> load_repository_commits(repository, base_branch:, flags:)
    Error(reason) -> #(Error(reason), [])
  }
}

fn load_repository_commits(
  repository: Repository,
  base_branch base_branch: String,
  flags flags: MessageFlags,
) -> #(Result(List(LoggedCommit), MessageReadError), List(MessageNote)) {
  case get_range(repository, base_branch:, range: flags.commits), flags.check {
    Ok(range), _ -> #(load_range(repository, range), [])
    Error(reason), True -> #(Error(reason), [])
    Error(reason), False -> #(Ok([]), [CommitsNotStarted(reason)])
  }
}

/// The commits of `--commits`, else those that the branch adds. On the base
/// branch, the branch adds none.
fn get_range(
  repository: Repository,
  base_branch base_branch: String,
  range range: Option(String),
) -> Result(Option(String), MessageReadError) {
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
) -> Result(Option(String), MessageReadError) {
  find_branch_start(repository, base_branch:, who: "the rules of commits")
  |> result.map(get_start_range)
  |> map_error(GitFailed)
}

fn get_start_range(start: BranchStart) -> Option(String) {
  case start {
    OnBaseBranch -> None
    StartedAt(commit:, repository:) -> Some(commit <> ".." <> repository.head)
  }
}

fn load_range(
  repository: Repository,
  range: Option(String),
) -> Result(List(LoggedCommit), MessageReadError) {
  case range {
    None -> Ok([])
    Some(range) -> load_log(repository, range)
  }
}

/// Each commit is a record that ends with the byte 0x1E, and its fields
/// end with the byte 0x1F, so no text of a message can split it.
fn load_log(
  repository: Repository,
  range: String,
) -> Result(List(LoggedCommit), MessageReadError) {
  use log <- try(
    run_in_repository(repository, [
      "log", "--reverse", "--format=%H%x1f%P%x1f%an <%ae>%x1f%B%x1e",
      "--end-of-options", range, "--",
    ])
    |> map_error(CommitsUnread(range:, output: _)),
  )
  let commits = filter_map(split(log, "\u{1e}"), parse_record)
  use Nil <- try(validate_whole_history(repository, commits))
  Ok(commits)
}

fn parse_record(record: String) -> Result(LoggedCommit, Nil) {
  case split(trim_line_break(record), "\u{1f}") {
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
fn trim_line_break(record: String) -> String {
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
fn validate_whole_history(
  repository: Repository,
  commits: List(LoggedCommit),
) -> Result(Nil, MessageReadError) {
  use cut <- try(load_shallow_commits(repository))
  case find(commits, is_cut(_, cut)) {
    Ok(commit) -> Error(HistoryCut(commit.hash))
    Error(Nil) -> Ok(Nil)
  }
}

/// The commits where a shallow clone is cut. A clone with all of its
/// history has no `shallow` file.
fn load_shallow_commits(
  repository: Repository,
) -> Result(List(String), MessageReadError) {
  use path <- try(load_git_path(repository, "shallow"))
  use text <- try(load_text_if_there(path))
  Ok(split(option.unwrap(text, ""), "\n"))
}

fn load_git_path(
  repository: Repository,
  name: String,
) -> Result(String, MessageReadError) {
  run_in_repository(repository, [
    "rev-parse", "--path-format=absolute", "--git-path", name,
  ])
  |> map_error(GitFailed)
}

/// The text of a file of Git, or `None` when it is not there.
fn load_text_if_there(
  path: String,
) -> Result(Option(String), MessageReadError) {
  case read(path) {
    Ok(text) -> Ok(Some(text))
    Error(Enoent) -> Ok(None)
    Error(error) -> Error(GitFileUnread(path:, cause: error))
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
fn load_branch_kind(
  kinds: List(MessageKind),
  repository repository: Repository,
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), MessageReadError), List(MessageNote)) {
  case contains(kinds, BranchName) {
    True ->
      create_read_branch_sources(
        load_branch_name(repository),
        base_branch:,
        check:,
      )
    False -> #(Ok([]), [])
  }
}

fn create_read_branch_sources(
  read: Result(Option(String), MessageReadError),
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), MessageReadError), List(MessageNote)) {
  case read {
    Ok(name) -> create_branch_sources(name, base_branch:, check:)
    Error(reason) -> #(Error(reason), [])
  }
}

fn create_branch_sources(
  name: Option(String),
  base_branch base_branch: String,
  check check: Bool,
) -> #(Result(List(SourceMessage), MessageReadError), List(MessageNote)) {
  case name, check {
    Some(name), _ -> #(Ok(create_branch_messages(name, base_branch)), [])
    None, True -> #(Error(NoBranchCheckedOut), [])
    None, False -> #(Ok([]), [BranchNotRun])
  }
}

/// The name of `--branch`, else the branch that Git checked out, else the
/// branch of a rebase that stopped. `None` when there is none.
fn load_branch_name(
  repository: Repository,
) -> Result(Option(String), MessageReadError) {
  case repository.branch {
    Some(name) -> Ok(Some(name))
    None -> load_checked_out_branch(repository)
  }
}

/// `symbolic-ref --quiet` ends with the exit code 1 when Git checked out
/// no branch.
fn load_checked_out_branch(
  repository: Repository,
) -> Result(Option(String), MessageReadError) {
  use branch <- try(
    run_git_query(repository, ["symbolic-ref", "--quiet", "--short", "HEAD"])
    |> map_error(GitFailed),
  )
  use merge <- try(load_rebase_branch(repository, "rebase-merge"))
  use apply <- try(load_rebase_branch(repository, "rebase-apply"))
  Ok(find_first_name([branch, merge, apply]))
}

fn find_first_name(found: List(Option(String))) -> Option(String) {
  case values(found) {
    [name, ..] -> Some(name)
    [] -> None
  }
}

/// During a rebase, Git keeps the name of the branch in
/// `rebase-merge/head-name` or `rebase-apply/head-name`.
/// No rebase has no such file, and a rebase of a commit that is no
/// branch has no `refs/heads/` there.
fn load_rebase_branch(
  repository: Repository,
  folder: String,
) -> Result(Option(String), MessageReadError) {
  use path <- try(load_git_path(repository, folder <> "/head-name"))
  use text <- try(load_text_if_there(path))
  Ok(then(text, parse_branch_reference))
}

fn parse_branch_reference(reference: String) -> Option(String) {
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

fn load_pull_request_kind(
  kinds: List(MessageKind),
  file file: Option(String),
) -> Result(List(SourceMessage), MessageReadError) {
  case contains(kinds, PullRequest), file {
    True, Some(file) -> load_pull_request(file)
    _, _ -> Ok([])
  }
}

fn load_pull_request(
  file: String,
) -> Result(List(SourceMessage), MessageReadError) {
  use text <- try(
    read(file)
    |> map_error(PullRequestUnread(file:, cause: _)),
  )
  use pull_request <- try(
    parse(text, pull_request_decoder())
    |> replace_error(PullRequestNotJson(file)),
  )
  let body =
    pull_request.body
    |> option.unwrap("")
    |> omit_carriage_returns
    |> trim_end
  Ok([
    SourceMessage(
      place: "pull request",
      message: Message(
        kind: PullRequest,
        title: omit_carriage_returns(pull_request.title),
        body:,
        author: "",
        labels: pull_request.labels,
        comments: no_comments,
        below_title: get_line_below_title(body),
      ),
    ),
  ])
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

/// Git sets `GIT_EDITOR` to `:` when it opens no editor.
/// The settings of Git for the message. A message file needs no Git: with
/// no repository, whatever Git said, it has the settings of Git with no
/// setting. A failure to read a setting of a repository stops the run.
fn load_message_settings(
  root: String,
  git: GitFlags,
) -> Result(MessageSettings, MessageReadError) {
  case load_repository(root, given: git) {
    Ok(repository) -> load_repository_settings(repository)
    Error(GitNotStarted(..)) | Error(NoRepository(..)) -> Ok(default_settings)
  }
}

fn load_repository_settings(
  repository: Repository,
) -> Result(MessageSettings, MessageReadError) {
  use comment_setting <- try(load_git_setting(repository, "core.commentChar"))
  use cleanup <- try(load_git_setting(repository, "commit.cleanup"))
  use editor <- try(
    run_git_query(repository, ["var", "GIT_EDITOR"]) |> map_error(GitFailed),
  )
  use parents <- try(count_parents(repository))
  use author <- try(
    run_in_repository(repository, ["var", "GIT_AUTHOR_IDENT"])
    |> map_error(GitFailed),
  )
  Ok(MessageSettings(
    cleanup: get_cleanup(cleanup),
    edited: is_edited(editor),
    comment: get_comment_sign(comment_setting),
    picked_comment: comment_setting == "auto",
    parents:,
    author: trim_time(author),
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
fn load_git_setting(
  repository: Repository,
  name: String,
) -> Result(String, MessageReadError) {
  run_git_query(repository, ["config", "--get", name])
  |> result.map(option.unwrap(_, ""))
  |> map_error(GitFailed)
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
fn count_parents(repository: Repository) -> Result(Int, MessageReadError) {
  use merge <- try(
    run_git_query(repository, ["rev-parse", "--quiet", "--verify", "MERGE_HEAD"])
    |> map_error(GitFailed),
  )
  case merge {
    Some(_head) -> Ok(2)
    None -> Ok(1)
  }
}

/// `git var GIT_AUTHOR_IDENT` ends with the time and the time zone.
fn trim_time(ident: String) -> String {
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
