//// Optional rules about the messages of Git and GitHub: the title and the
//// sections of a commit, the name of a branch and the labels of a pull
//// request. The lists come from the team. No rule is on until a team adds
//// it to its standards.

import dream_quality.{
  type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
  BranchName, Commit, OnMessages, PullRequest, create_message_finding,
  create_rule, create_texts_setting, get_comment_lines, get_texts,
  is_removed_by_git, set_texts,
}
import gleam/list.{any, contains, filter, filter_map, map}
import gleam/option.{Some}
import gleam/string.{
  drop_start, is_empty, join, length, split, split_once, starts_with, trim,
  trim_end,
}

/// Whether the title of a commit needs a scope in parentheses.
pub type Scope {
  /// The title is `type(scope): text`.
  NeedsScope
  /// The title is `type: text` or `type(scope): text`.
  OptionalScope
}

/// The starts of a title that Git writes for a revert. Git gives them the
/// kind of a plain commit.
const revert_starts = ["Revert \"", "Reapply \""]

/// Makes the rule `Git.CommitTitle`: the title of a commit has the form
/// `type(scope): text`, with a type from the list.
///
/// Returns the rule with the settings `types` and `scope`. A `!` for a
/// breaking change can stand before or after the scope, as `feat!(cart):`
/// and `feat(cart)!:`. The scope is any text with no parenthesis, also
/// with a space or a `/`. After `:` comes one space and a text. The rule
/// reads commits with one parent. A merge, a fixup and a revert that Git
/// wrote have a title of their own, so they get no report.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title,
///   pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   create_standards()
///   |> add_rule(commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope))
///   |> add_rule(commit_sections(["## Why", "## What"]))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn commit_title(types types: List(String), scope scope: Scope) -> Rule {
  create_rule(
    name: "Git.CommitTitle",
    description: "The title of a commit is type(scope): text.",
    check: OnMessages([Commit], find_title_problems),
  )
  |> set_texts(setting: get_types_setting(), value: types)
  |> set_texts(setting: get_scope_setting(), value: [format_scope(scope)])
}

/// Makes the rule `Git.CommitSections`: the text of a commit has a line
/// for each heading of the list.
///
/// Returns the rule with the setting `headings`: each heading line exactly,
/// as `## Why This Change Was Made`. The rule compares each line with the
/// spaces at its end removed. It reads commits with one parent, and skips
/// a revert that Git wrote. It does not judge the text under a heading.
/// When the person typed a heading that Git takes for a comment and
/// removes, as `## Why` in the editor with the default cleanup, the
/// problem says so, and names the repair. When the tool cannot know that
/// Git removes it, the hook does not report it, and the check of the
/// commit in the log does.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title,
///   pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   create_standards()
///   |> add_rule(commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope))
///   |> add_rule(commit_sections(["## Why", "## What"]))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn commit_sections(headings: List(String)) -> Rule {
  create_rule(
    name: "Git.CommitSections",
    description: "The text of a commit has each heading of the list.",
    check: OnMessages([Commit], find_missing_sections),
  )
  |> set_texts(setting: get_headings_setting(), value: headings)
}

/// Makes the rule `Git.BranchName`: the name of a branch starts with a
/// prefix of the list, and has a name after it.
///
/// Returns the rule with the settings `prefixes`, as `feature/`, and
/// `base`: the branches that need no prefix, as `main`. A commit on no
/// branch has no name, so it gets no report.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title,
///   pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   create_standards()
///   |> add_rule(commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope))
///   |> add_rule(commit_sections(["## Why", "## What"]))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn branch_prefixes(
  prefixes: List(String),
  base base: List(String),
) -> Rule {
  create_rule(
    name: "Git.BranchName",
    description: "A branch name starts with a prefix of the list.",
    check: OnMessages([BranchName], find_branch_problems),
  )
  |> set_texts(setting: get_prefixes_setting(), value: prefixes)
  |> set_texts(setting: get_base_setting(), value: base)
}

/// Makes the rule `Git.PullRequestLabel`: a pull request has a label.
///
/// Returns the rule. It has no setting. It reads the labels of the file
/// that `--pull-request=<file>` gives. Whether a label is the correct one
/// is a question for a reader.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title,
///   pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   create_standards()
///   |> add_rule(commit_title(types: ["feat", "fix", "docs"], scope: NeedsScope))
///   |> add_rule(commit_sections(["## Why", "## What"]))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn pull_request_labels() -> Rule {
  create_rule(
    name: "Git.PullRequestLabel",
    description: "A pull request has a label.",
    check: OnMessages([PullRequest], find_label_problems),
  )
}

fn get_types_setting() -> TextsSetting {
  create_texts_setting(
    name: "types",
    description: "The types that a title can start with, as feat.",
    default: [],
  )
}

fn get_scope_setting() -> TextsSetting {
  create_texts_setting(
    name: "scope",
    description: "Whether a title needs a scope: needed or optional.",
    default: ["needed"],
  )
}

fn get_headings_setting() -> TextsSetting {
  create_texts_setting(
    name: "headings",
    description: "The heading lines that the text of a commit has.",
    default: [],
  )
}

fn get_prefixes_setting() -> TextsSetting {
  create_texts_setting(
    name: "prefixes",
    description: "The starts of a branch name, as feature/.",
    default: [],
  )
}

fn get_base_setting() -> TextsSetting {
  create_texts_setting(
    name: "base",
    description: "The branches that need no prefix, as main.",
    default: [],
  )
}

fn format_scope(scope: Scope) -> String {
  case scope {
    NeedsScope -> "needed"
    OptionalScope -> "optional"
  }
}

fn find_title_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let types = get_texts(settings, get_types_setting())
  let needs_scope = get_texts(settings, get_scope_setting()) == ["needed"]
  case is_revert(message) || is_title_form(message.title, types, needs_scope:) {
    True -> []
    False -> [create_title_finding(types, needs_scope)]
  }
}

fn is_revert(message: Message) -> Bool {
  any(revert_starts, starts_with(message.title, _))
}

/// The title starts with a type of the list, and the rest after it has
/// the form.
fn is_title_form(
  title: String,
  types: List(String),
  needs_scope needs_scope: Bool,
) -> Bool {
  any(types, is_typed_title(title, _, needs_scope:))
}

fn is_typed_title(
  title: String,
  type_name: String,
  needs_scope needs_scope: Bool,
) -> Bool {
  starts_with(title, type_name)
  && is_title_rest(drop_start(title, length(type_name)), needs_scope)
}

/// The part after the type: `: text`, or a scope in parentheses with a `!`
/// before or after it. With an optional scope, `!: text` too. The scope can
/// hold any text that is not blank, also a parenthesis.
fn is_title_rest(rest: String, needs_scope: Bool) -> Bool {
  case rest {
    ": " <> text | "!: " <> text -> !needs_scope && !is_blank(text)
    "!(" <> inside -> has_scope_end(inside, "): ", before: "")
    "(" <> inside ->
      has_scope_end(inside, "): ", before: "")
      || has_scope_end(inside, ")!: ", before: "")
    _ -> False
  }
}

/// Whether some place of the end splits the text into a scope and a text
/// that are not blank. `before` holds the part that earlier places passed.
fn has_scope_end(inside: String, end: String, before before: String) -> Bool {
  case split_once(inside, end) {
    Ok(#(scope, text)) ->
      { !is_blank(before <> scope) && !is_blank(text) }
      || has_scope_end(text, end, before: before <> scope <> end)
    Error(Nil) -> False
  }
}

fn is_blank(text: String) -> Bool {
  is_empty(trim(text))
}

fn create_title_finding(
  types: List(String),
  needs_scope: Bool,
) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the title does not have the form "
      <> format_title_form(needs_scope)
      <> ", with a type from "
      <> join(types, ", ")
      <> ": write it in that form",
  )
}

fn format_title_form(needs_scope: Bool) -> String {
  case needs_scope {
    True -> "type(scope): text"
    False -> "type: text or type(scope): text"
  }
}

fn find_missing_sections(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let lines = map(split(message.body, "\n"), trim_end)
  case is_revert(message) {
    True -> []
    False ->
      get_texts(settings, get_headings_setting())
      |> filter(is_missing_heading(_, lines))
      |> create_section_findings(message)
  }
}

/// A missing heading that Git removed as a comment gets the message of
/// the comment, but only when the tool knows that Git removes it. The
/// tool asks at most one time, and only when such a heading is there,
/// because the answer can start programs.
fn create_section_findings(
  missing: List(String),
  message: Message,
) -> List(MessageFinding) {
  let comments = map(get_comment_lines(message.comments), trim_end)
  let removed =
    any(missing, is_comment_line(_, comments))
    && is_removed_by_git(message.comments)
  filter_map(missing, create_heading_finding(_, comments:, removed:))
}

/// A heading that the person typed as a comment line is gone only when
/// Git removes the comments. Else Git can keep it, and the hook says
/// nothing.
fn create_heading_finding(
  heading: String,
  comments comments: List(String),
  removed removed: Bool,
) -> Result(MessageFinding, Nil) {
  case is_comment_line(heading, comments), removed {
    False, _ -> Ok(create_section_finding(heading))
    True, True -> Ok(create_comment_finding(heading))
    True, False -> Error(Nil)
  }
}

fn is_comment_line(heading: String, comments: List(String)) -> Bool {
  contains(comments, trim_end(heading))
}

fn is_missing_heading(heading: String, lines: List(String)) -> Bool {
  !contains(lines, trim_end(heading))
}

fn create_comment_finding(heading: String) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the message has the line \""
      <> heading
      <> "\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again",
  )
}

fn create_section_finding(heading: String) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the text has no line \""
      <> heading
      <> "\": add the section with that heading",
  )
}

fn find_branch_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let prefixes = get_texts(settings, get_prefixes_setting())
  let name = message.title
  case
    contains(get_texts(settings, get_base_setting()), name)
    || any(prefixes, is_prefixed_name(name, _))
  {
    True -> []
    False -> [create_branch_finding(name, prefixes)]
  }
}

/// The name starts with the prefix, and has more after it.
fn is_prefixed_name(name: String, prefix: String) -> Bool {
  starts_with(name, prefix) && length(name) > length(prefix)
}

fn create_branch_finding(
  name: String,
  prefixes: List(String),
) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the branch "
      <> name
      <> " does not start with "
      <> join(prefixes, " or ")
      <> " and a name: rename it",
  )
}

fn find_label_problems(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case message.labels {
    Some([]) -> [
      create_message_finding(
        line: 1,
        message: "the pull request has no label: add the labels that describe the change",
      ),
    ]
    _ -> []
  }
}
