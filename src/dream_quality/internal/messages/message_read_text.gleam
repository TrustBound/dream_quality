//// The words of the errors and notes of reading messages. The command line
//// and the `commit-msg` hook are the boundary where they become text.

import dream_quality/internal/baseline/branch.{format_branch_error}
import dream_quality/internal/messages/read_messages.{
  type MessageNote, type MessageReadError, BranchNotRun, CommitsNotStarted,
  CommitsUnread, GitFailed, GitFileUnread, GitNotRead, GitUnreadable, HistoryCut,
  MessageFileUnread, NoBranchCheckedOut, PullRequestNotJson, PullRequestUnread,
}
import dream_quality/internal/system/failure.{ReadFailed, format_failure}
import gleam/string.{slice}
import simplifile.{describe_error}

/// The line that says why the run read no message of a kind.
pub fn format_message_read_error(error: MessageReadError) -> String {
  case error {
    MessageFileUnread(path:, cause:) ->
      "message cannot read " <> path <> ": " <> describe_error(cause)
    PullRequestUnread(file:, cause:) ->
      "--pull-request=" <> file <> " cannot be read: " <> describe_error(cause)
    PullRequestNotJson(file:) ->
      "--pull-request="
      <> file
      <> " is not JSON with a title and a body, such as {\"title\": \"Add the cart\", \"body\": \"Why\"}"
    GitUnreadable(reason:) ->
      "The rules of messages did not read Git: "
      <> format_branch_error(reason)
      <> "."
    CommitsUnread(range:, output:) ->
      "the rules of commits cannot read the commits "
      <> range
      <> ": "
      <> format_branch_error(output)
    HistoryCut(commit:) ->
      "the history of the branch is cut at commit "
      <> slice(commit, 0, 7)
      <> ", so the rules of commits cannot read each commit of the branch: fetch the whole history, such as with fetch-depth: 0"
    GitFailed(output:) -> format_branch_error(output)
    GitFileUnread(path:, cause:) -> format_failure(ReadFailed(path:, cause:))
    NoBranchCheckedOut ->
      "the rules of the branch name have no branch: Git checked out no branch, so give its name with --branch=<name>"
  }
}

/// The line that says what a run that is not a check left out.
pub fn format_message_note(note: MessageNote) -> String {
  case note {
    GitNotRead(error:) -> format_message_read_error(error)
    CommitsNotStarted(error:) ->
      "The rules of commits did not run: "
      <> format_message_read_error(error)
      <> "."
    BranchNotRun ->
      "Git checked out no branch, so the rules of the branch name did not run. Give its name with --branch=<name>."
  }
}
