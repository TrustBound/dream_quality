//// Rules of messages for the tests: a form for the title of a commit or a
//// pull request, and one for the name of a branch.

import dream_quality.{
  type Message, type MessageFinding, type Problem, type Rule, type Settings,
  BranchName, Commit, FixupCommit, MergeCommit, OnMessages, PullRequest,
  create_message_finding, create_rule,
}
import gleam/list.{any, filter_map, index_map}
import gleam/string.{split, starts_with}

/// A title starts with `feat`, `fix` or `docs`, then `(` or `:`.
pub fn title_form() -> Rule {
  create_rule(
    name: "Git.TitleForm",
    description: "A title starts with feat, fix or docs.",
    check: OnMessages([Commit, PullRequest], find_wrong_title),
  )
}

/// Reports each line of the message that starts with `TODO`.
pub fn no_todo_line() -> Rule {
  create_rule(
    name: "Git.NoTodo",
    description: "No line of a message starts with TODO.",
    check: OnMessages([Commit], find_todo_lines),
  )
}

/// Reports line 0 and line 9 of each commit, outside a message of one
/// line.
pub fn far_line() -> Rule {
  create_rule(
    name: "Git.FarLine",
    description: "Names lines outside the message.",
    check: OnMessages([Commit], find_far_lines),
  )
}

/// The line of a problem, and the text of that line.
pub fn get_place(problem: Problem) -> #(Int, String) {
  #(problem.line, problem.code)
}

/// The message of a problem.
pub fn get_message(problem: Problem) -> String {
  problem.message
}

/// The rule of a problem, and its line.
pub fn get_rule_and_line(problem: Problem) -> #(String, Int) {
  #(problem.rule, problem.line)
}

/// The rule of a problem.
pub fn get_rule(problem: Problem) -> String {
  problem.rule
}

/// Reads each kind of message, and finds nothing.
pub fn every_kind() -> Rule {
  create_rule(
    name: "Git.EveryKind",
    description: "Reads each kind of message.",
    check: OnMessages(
      [Commit, MergeCommit, FixupCommit, BranchName, PullRequest],
      find_nothing,
    ),
  )
}

fn find_wrong_title(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case
    any(["feat(", "feat:", "fix(", "fix:", "docs(", "docs:"], starts_with(
      message.title,
      _,
    ))
  {
    True -> []
    False -> [
      create_message_finding(
        line: 1,
        message: "the title does not start with feat, fix or docs",
      ),
    ]
  }
}

fn find_todo_lines(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  [message.title, "", ..split(message.body, "\n")]
  |> index_map(pair_line)
  |> filter_map(create_todo_finding)
}

fn pair_line(line: String, index: Int) -> #(String, Int) {
  #(line, index)
}

fn create_todo_finding(pair: #(String, Int)) -> Result(MessageFinding, Nil) {
  let #(line, index) = pair
  case starts_with(line, "TODO") {
    True -> Ok(create_message_finding(line: index + 1, message: "a TODO line"))
    False -> Error(Nil)
  }
}

fn find_far_lines(
  _message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  [
    create_message_finding(line: 0, message: "line 0"),
    create_message_finding(line: 9, message: "line 9"),
  ]
}

fn find_nothing(
  _message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  []
}
