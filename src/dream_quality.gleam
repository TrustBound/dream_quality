//// The engine: rules, the files that a check gets, and the functions that run
//// the rules. A rule is a Gleam value with a name, a description, a severity,
//// an input, its files, its settings and a check. The check gets files and
//// returns findings. The tool holds no rule set of its own: a team picks the
//// optional rules of `dream_quality/rules/code` and `dream_quality/rules/names`,
//// and writes its own rules with `create_rule`. The four rules of
//// `dream_quality/rules/exceptions` check the `nolint` comments.

import dream_errors.{type Error as DreamError, Failed, Unavailable, get_cause}
import dream_quality/internal/engine/clock.{get_microseconds}
import dream_quality/internal/exceptions/exception_rules.{
  no_reason, repeated, unknown_rule,
}
import dream_quality/internal/exceptions/nolint.{
  type CommentProblem, type CommentProblemKind, type DefinitionLines,
  type ExceptionComment, type RawComment, type Scan, DefinitionLines,
  GleamComments, MessageTrailers, NoDefinition, NoReason, OneFile, OneLine,
  RawComment, Repeated, ScanFile, UnknownRule, parse_comment_list,
  parse_exceptions,
}
import dream_quality/internal/exceptions/text_comments.{parse_text_exceptions}
import dream_quality/internal/files/glob
import dream_quality/internal/messages/text_pattern.{parse_pattern}
import dream_quality/internal/syntax/byte
import dream_quality/severity.{type Severity}
import dream_quality/types.{type PublicTypes, has_module}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Import,
  type Module, type Span, type TypeAlias, Span, UnexpectedEndOfInput,
  UnexpectedToken,
}
import gleam/bit_array.{byte_size, from_string}
import gleam/dict.{type Dict, get}
import gleam/int.{add, bitwise_and, max, to_string}
import gleam/list.{
  any, append, drop, filter, filter_map, find_map, flat_map, flatten, fold,
  group, index_map, partition, reverse, sort, take, try_map, unique,
}
import gleam/option.{type Option, None, Some, is_some}
import gleam/result.{map_error, replace_error, try, unwrap}
import gleam/string.{
  compare, drop_end, ends_with, join, split, split_once, starts_with,
  to_graphemes, trim, trim_end,
}
import simplifile.{type FileError, read}

/// One file, read and parsed, ready for the rules. `name` is the module
/// name as an `import` writes it, and `kind` comes from the first `src`,
/// `test` or `dev` folder of the path.
type ModuleSnapshot {
  ModuleSnapshot(
    path: String,
    name: String,
    kind: ModuleKind,
    source: String,
    ast: Module,
  )
}

/// A rule that reads messages of one kind, with its check.
type MessageCheck {
  MessageCheck(rule: Rule, find: fn(Message, Settings) -> List(MessageFinding))
}

/// One file of a run after the run read it: a module with its syntax, or a
/// text.
type Loaded {
  LoadedModule(snapshot: ModuleSnapshot)
  LoadedText(path: String, source: String, skipped_rules: List(Rule))
}

/// What a file is in the project, from the first `src`, `test` or `dev`
/// folder in its path. A file in none of them is source.
pub type ModuleKind {
  /// A module under `src`, or a file in no such folder.
  Source
  /// A module under `test`.
  Test
  /// A module under `dev`.
  Dev
}

/// One place in a file that a check reports, with its message. A check makes
/// one with `create_finding` or `create_line_finding`, for a file that it got.
pub opaque type Finding {
  Finding(path: String, place: Place, message: String, fixes: List(Fix))
}

/// A change of the source that removes the problem of a finding. The
/// command `fix` makes it in a copy of the package, proves it there, and
/// then writes it.
pub type Fix {
  /// One fix.
  Fix(
    /// What the fix does, in a few words, as "Import map".
    title: String,
    /// What the command must prove before it writes the fix.
    safety: Safety,
    /// The changes of the source. The fix needs each of them.
    edits: List(Edit),
  )
}

/// What a fix can change, and so what the command `fix` proves first.
pub type Safety {
  /// The fix changes no compiled code and no public interface. `fix`
  /// makes it after it proves both in a copy of the package.
  Safe
  /// The fix can change what the code does or what its users see.
  /// `fix --unsafe` makes it after it proves that the code compiles.
  Unsafe(because: String)
  /// One of the answers that a person picks, as a new name: there can be
  /// more than one good one, or it can compile and still be wrong. `fix`
  /// lists each one with its place, and `fix --choose=<place>` makes the
  /// one that a person picks, after it proves that the code compiles.
  Suggestion
}

/// One change of a source: the text in place of the bytes of `span`. An
/// empty span inserts the text.
pub type Edit {
  /// One change.
  Edit(
    /// The path of the module to change, from the root of the package, as
    /// `get_path` gives it. It can be another module than the one of the
    /// finding.
    path: String,
    /// The bytes that the text replaces.
    span: Span,
    /// The new text.
    text: String,
  )
}

/// Where a finding is: bytes of the source, or a whole line.
type Place {
  AtSpan(span: Span)
  AtLine(line: Int)
  AtFile
}

/// A rule: a name, a description, a check and its settings, with the severity,
/// the input and the files that it covers. Make one with `create_rule`, and
/// change it with the `set_` functions.
pub opaque type Rule {
  Rule(
    name: String,
    description: String,
    link: Option(String),
    why: Option(String),
    examples: List(Example),
    severity: Severity,
    input: Input,
    allowed_inputs: List(Input),
    include: List(String),
    exclude: List(String),
    settings: Settings,
    check: Check,
    release_check: Option(Check),
    exceptions_allowed: Bool,
    guidance: Option(String),
    part_guidances: List(#(String, String)),
    parts: Option(TextsSetting),
  )
}

/// What the check of a rule reads, and the function that reads it.
pub type Check {
  /// The check reads Gleam modules with their syntax.
  OnModules(
    /// Gets the files of one call and the settings of the rule, and gives
    /// one finding for each problem.
    find: fn(Files, Settings) -> List(Finding),
  )
  /// The check reads Gleam modules with their syntax, and the types of the
  /// public API of the package, as `gleam export package-interface` gives
  /// them. A run calls the compiler one time, and only when a rule with
  /// this check is on. When the compiler stops, the run is incomplete,
  /// with exit code 2. The types hold only the public API: private
  /// functions, items with `@internal`, hidden modules and tests are not
  /// in them, so the check finds nothing about them.
  OnTypes(
    /// Gets the files of one call, the types and the settings of the rule,
    /// and gives one finding for each problem.
    find: fn(Files, PublicTypes, Settings) -> List(Finding),
  )
  /// The check reads files as text, such as `gleam.toml` or `docs/**/*.md`.
  /// The run reads each file that `paths` names, relative to the root of
  /// the package, and gives the check all of them in one call, with the
  /// paths of all files of the package. A path with no `*` that names no
  /// file stops the run with exit code 2. A pattern that names no file is
  /// no fault: the package has no such file, as a package with no Erlang
  /// file for `**/*.erl`. With no path, the check reads no text and gets only the paths, so
  /// that it can report a file that does not exist.
  OnTexts(
    /// The paths or the patterns of the files, such as `README.md` or
    /// `docs/**/*.md`: no `..`, and no Gleam module. `*` stands for a part
    /// of one name, and `**` for any number of folders.
    paths: List(String),
    /// Gets the texts and the settings of the rule, and gives one finding
    /// for each problem. A finding names a line, with
    /// `create_text_finding`, or a whole file, with `create_file_finding`.
    find: fn(Texts, Settings) -> List(Finding),
  )
  /// The check reads all Gleam modules with their syntax, as `OnModules`
  /// with the input `AllFiles`, and the files that `paths` names as text,
  /// as `OnTexts`, with the paths of all files of the package. A rule that
  /// must know both, such as the modules that the line `internal_modules`
  /// of `gleam.toml` hides, uses it. Its findings are about modules, so
  /// include, exclude and the exceptions of a file count for the modules.
  /// The texts come to the check whatever its include and exclude say. Its
  /// input is always `AllFiles`.
  OnModulesAndTexts(
    /// The paths or the patterns of the texts, as for `OnTexts`.
    paths: List(String),
    /// Gets all modules, the texts and the settings of the rule, and gives
    /// one finding for each problem, made with `create_finding` or
    /// `create_line_finding` on a module.
    find: fn(Files, Texts, Settings) -> List(Finding),
  )
  /// The check reads messages: the commits of a branch, the name of the
  /// branch, or the title and the text of a pull request. It gets one
  /// message in each call. A message has no file, so the baseline never
  /// holds its problems.
  OnMessages(
    /// The kinds of message that the check reads. A message of another
    /// kind does not go to the check.
    kinds: List(MessageKind),
    /// Gets one message and the settings of the rule, and gives one
    /// finding for each problem, made with `create_message_finding`.
    find: fn(Message, Settings) -> List(MessageFinding),
  )
  /// The check reads the files that Git holds for the package: the files
  /// that Git tracks, the files that the branch added, and which of some
  /// paths Git ignores. The run reads Git only when a rule with this check
  /// is on, and runs the check once. With no Git repository, the rule does
  /// not run, and the run tells why. A finding names a file, made with
  /// `create_file_finding`. A file in Git has no source here, so the
  /// baseline never holds these problems.
  OnRepository(
    /// Gets the settings of the rule, and gives the paths, relative to the
    /// root of the package, that the run asks Git about:
    /// `get_ignored_paths` gives the ones that Git ignores. A path need not
    /// exist. The paths come from the settings, so a rule whose settings
    /// the standards change asks about the paths of its new settings.
    ignore_paths: fn(Settings) -> List(String),
    /// Gets the files of Git and the settings of the rule, and gives one
    /// finding for each problem.
    find: fn(RepositoryFiles, Settings) -> List(Finding),
  )
  /// No tool can check the rule, so a person or an agent does its steps.
  /// The rule is an item of the checklist: in the template of a pull
  /// request, or at each commit, as `standards.set_checklist_moment` sets.
  /// Its include and exclude say which changed files the item fits.
  ByReader(
    /// What the reader does, in order. Each step names a thing to find, to
    /// count or to compile.
    steps: List(String),
    /// What the reader finds when the code follows the rule.
    good: String,
    /// What the reader does when the code does not follow the rule.
    fix: String,
  )
}

/// The files that Git holds for a package, which a check of the
/// repository, `OnRepository`, reads. Each path is relative to the root of
/// the package.
pub opaque type RepositoryFiles {
  RepositoryFiles(
    tracked: List(String),
    added: List(AddedFile),
    ignored: List(String),
  )
}

/// A file that a commit of the branch added.
pub type AddedFile {
  /// Made by the run for each file that a commit of the branch added.
  AddedFile(
    /// The path of the file, relative to the root of the package.
    path: String,
    /// The short id of the commit that added the file.
    commit: String,
    /// `True` when the file is still in Git at the end of the branch.
    /// `False` when a later commit of the branch deletes it: the file stays
    /// in the history.
    kept: Bool,
  )
}

/// The kind of a message that a check of messages reads.
pub type MessageKind {
  /// A commit with one parent.
  Commit
  /// A commit with more than one parent. Git writes most of its message.
  MergeCommit
  /// A commit whose title starts with `fixup!`, `squash!` or `amend!`. A
  /// later rebase removes it.
  FixupCommit
  /// The name of the branch. It is the title, and the body is empty.
  BranchName
  /// The title and the text of a pull request.
  PullRequest
}

/// One message that a check reads. Its lines are the title, an empty
/// line, and the lines of the body, so line 1 is the title and line 3 is
/// the first line of the body.
pub type Message {
  /// One message.
  Message(
    /// What the message is.
    kind: MessageKind,
    /// The first line.
    title: String,
    /// The text after the title and the empty line below it. When the
    /// line below the title is not empty, the body starts with it, and
    /// `below_title` says so. It is empty when the message has only a
    /// title.
    body: String,
    /// The author as Git gives it, such as `Ada <ada@example.com>`. It is
    /// empty for a branch and a pull request. Anybody can write any name,
    /// so a rule that trusts it says so in its settings.
    author: String,
    /// The labels of a pull request, as GitHub gives them. It is `None`
    /// for a commit and a branch, and for a pull request whose file has no
    /// `labels`.
    labels: Option(List(String)),
    /// The lines that Git takes for comments and removes from a commit
    /// message that is not committed yet, as the person typed them. A
    /// commit of the log, a branch and a pull request have `no_comments`.
    comments: Comments,
    /// What the line below the title is. `get_body_lines` reads it to give
    /// each line of the body its line in the message.
    below_title: LineBelowTitle,
  )
}

/// What the line below the title of a message is. Git keeps a message as
/// it was written, so the body can start on the line below the title.
pub type LineBelowTitle {
  /// An empty line, and the body after it: the first line of the body is
  /// line 3.
  EmptyLineBelowTitle
  /// The first line of the body, on line 2.
  TextBelowTitle
  /// No line: the message has only a title.
  NothingBelowTitle
}

/// One line of the body of a message, with its line in the message.
pub type BodyLine {
  /// One line.
  BodyLine(
    /// The line in the message, counted from 1 at the title.
    line: Int,
    /// The text of the line, with its spaces, without its line break.
    text: String,
  )
}

/// The lines of a commit message that Git takes for comments, and whether
/// the tool knows that Git removes them. The `commit-msg` hook sees the
/// text before Git cleans it, so a heading such as `## Why` that the
/// person typed can be a comment that the commit never gets.
///
/// Read it with `get_comment_lines` and `is_removed_by_git`. Make one with
/// `create_removed_comments`, `create_kept_comments` or
/// `create_checked_comments`.
pub opaque type Comments {
  Comments(lines: List(String), removal: Removal)
}

/// Whether Git removes the comment lines.
type Removal {
  /// The tool knows the answer.
  Known(removed: Bool)
  /// The tool finds out with the function when a rule asks, because that
  /// can start programs.
  Checked(check: fn() -> Bool)
}

/// The comments of a message that has none, as a commit of the log.
pub const no_comments = Comments(lines: [], removal: Known(removed: True))

/// A message that a run checks, with the place that its problems name.
pub type SourceMessage {
  /// One message.
  SourceMessage(
    /// The place that a problem names in place of a file, such as
    /// `commit 1a2b3c4`, `branch feature/cart` or `pull request`.
    place: String,
    /// The message.
    message: Message,
  )
}

/// Why a pattern of a setting does not parse, at a column counted in
/// characters from 1.
pub type PatternFault {
  /// A `{` with no `}` after it.
  UnclosedBrace(column: Int)
  /// A `}` with no `{` before it. Write `{}}` for a literal `}`.
  UnopenedBrace(column: Int)
  /// `{}`, which holds nothing.
  EmptyBraces(column: Int)
  /// A name in braces that is not `digits` or `word`, and no list.
  UnknownName(column: Int, name: String)
  /// A `{` inside braces.
  NestedBraces(column: Int)
}

/// One problem that a check of messages finds: a line of the message, and
/// what is wrong. Make one with `create_message_finding`.
pub opaque type MessageFinding {
  MessageFinding(
    line: Int,
    message: String,
    suggestion: Option(String),
    part: Option(String),
  )
}

/// Two sources for one path: a source that the rule must report, and a source
/// that it must not report. `validate_rules` runs the check on each one.
pub type Example {
  /// One example: the bad source and the good source of one file.
  Example(
    /// The path of the file of the example, such as `src/shop/cart.gleam`.
    path: String,
    /// A source with a problem of the rule.
    bad: String,
    /// A source with no problem of the rule.
    good: String,
  )
}

/// A rule package: a name, and the rules that a team gets when it adds the
/// package with `standards.add_package`. A rule package is a normal Hex
/// package with one public function that gives a `RulePackage`, and one
/// public function for each rule.
pub opaque type RulePackage {
  RulePackage(name: String, rules: List(Rule))
}

/// A whole-number setting that a rule can have: its name, a one-line
/// description, its default and its minimum. Make it once in the rule's
/// module, and pass the same value to `set_int` and `get_int`.
pub opaque type IntSetting {
  IntSetting(name: String, description: String, default: Int, minimum: Int)
}

/// A setting that holds a list of texts, such as names. Make one with
/// `create_texts_setting`, give it a value with `set_texts`, and read it in
/// the check with `get_texts`.
pub opaque type TextsSetting {
  TextsSetting(
    name: String,
    description: String,
    default: List(String),
    holds: TextsKind,
    ordered: Bool,
  )
}

/// What the texts of a setting are: plain texts, or patterns that a run
/// checks before it starts.
type TextsKind {
  PlainTexts
  PatternTexts
  ChoiceTexts(allowed: List(String))
}

/// The settings that a rule's check gets.
pub opaque type Settings {
  Settings(values: List(SettingValue))
}

/// One setting of a rule with its value. Each kind of setting has its own
/// case, so a check reads each one with a function of its own type.
pub type SettingValue {
  /// A whole number.
  IntValue(
    /// The setting.
    setting: IntSetting,
    /// The value that the rule set.
    value: Int,
  )
  /// A list of texts, such as names.
  TextsValue(
    /// The setting.
    setting: TextsSetting,
    /// The value that the rule set.
    value: List(String),
  )
}

/// One part of a rule that is not the same as in the form that its rule
/// package gave.
pub type SettingChange {
  /// A part with a short value: the severity, the input, the include, the
  /// exclude or a setting.
  ValueChange(
    /// The name of the part, such as `severity` or `max_depth`.
    part: String,
    /// The value in the package, or `none`.
    before: String,
    /// The value in the run, or `none`.
    after: String,
  )
  /// A part with no short value: the description, the why, the link, the
  /// examples, the allowed inputs or the check.
  OtherChange(
    /// The name of the part, such as `why` or `check`.
    part: String,
  )
}

/// The rules of a run that `validate_rules` checked. Only `validate_rules`
/// and `validate_standards` make it, and every function that runs rules
/// takes it, so no run starts with a rule that has a problem.
pub opaque type ValidRules {
  ValidRules(rules: List(Rule))
}

/// What a run cannot run because of how its rules were set.
pub type RuleProblem {
  /// Two rules of the run have the same name.
  DuplicateRule(
    /// The name of the two rules.
    name: String,
  )
  /// A rule name that does not have the form `Department.Name`: two parts
  /// or more, split by dots, each made of letters, digits and underscores.
  /// A nolint comment must be able to name the rule.
  InvalidRuleName(
    /// The name of the rule.
    name: String,
  )
  /// A setting of choices holds a value that is not one of its choices.
  SettingValueUnknown(
    /// The name of the rule.
    rule: String,
    /// The name of the setting.
    setting: String,
    /// The texts that the rule set.
    value: List(String),
    /// The choices of the setting.
    allowed: List(String),
  )
  /// A whole-number setting is below its minimum.
  SettingBelowMinimum(
    /// The name of the rule.
    rule: String,
    /// The name of the setting.
    setting: String,
    /// The value that the rule set.
    value: Int,
    /// The least value of the setting.
    minimum: Int,
  )
  /// The default of a whole-number setting is below its minimum. The run
  /// would read the default for a rule that does not set the value.
  SettingDefaultBelowMinimum(
    /// The name of the rule.
    rule: String,
    /// The name of the setting.
    setting: String,
    /// The default of the setting.
    default: Int,
    /// The least value of the setting.
    minimum: Int,
  )
  /// A pattern of a setting does not parse.
  InvalidPattern(
    /// The name of the rule.
    rule: String,
    /// The name of the setting.
    setting: String,
    /// The pattern as the rule has it.
    pattern: String,
    /// What is wrong, and its column in the pattern.
    fault: PatternFault,
  )
  /// A guidance of a part names a part that the rule does not have.
  UnknownPart(
    /// The name of the rule.
    rule: String,
    /// The part as the guidance names it.
    part: String,
    /// The parts of the rule.
    parts: List(String),
  )
  /// The rule has the guidance of one part two times.
  PartGuidanceTwice(
    /// The name of the rule.
    rule: String,
    /// The part.
    part: String,
  )
  /// A rule of messages reads no kind of message, so it reads nothing.
  NoMessageKinds(
    /// The name of the rule.
    rule: String,
  )
  /// A guidance of a part is on a rule that has no parts.
  PartGuidanceWithoutParts(
    /// The name of the rule.
    rule: String,
    /// The part as the guidance names it.
    part: String,
  )
  /// The rule's input is not one that the rule allows.
  InputNotAllowed(
    /// The name of the rule.
    rule: String,
    /// The input that the rule has.
    input: Input,
  )
  /// The link of a rule is not a URI, as RFC 3986 defines one: a scheme
  /// such as `https`, a `:`, and then only the characters that a URI
  /// allows, with each other character written as `%` and two hex digits.
  /// SARIF readers and editors open the link, so a space or an empty link
  /// would break them.
  InvalidLink(
    /// The name of the rule.
    rule: String,
    /// The link that the rule has.
    link: String,
  )
  /// `set_rule` found no rule with this name to replace.
  NoRuleToSet(
    /// The name of the rule that `set_rule` got.
    name: String,
  )
  /// A path of `OnTexts` is not the path of a text file in the package: it
  /// is empty, starts with `/`, has an empty, `.` or `..` part, or ends in
  /// `.gleam`. A check of modules reads a Gleam module.
  InvalidTextPath(
    /// The name of the rule.
    rule: String,
    /// The path that the rule names.
    path: String,
  )
  /// The bad or the good source of an example does not parse.
  ExampleUnparseable(
    /// The name of the rule.
    rule: String,
    /// The path of the example.
    path: String,
    /// The error of the parser.
    cause: glance.Error,
  )
  /// The rule finds nothing in the bad source of an example.
  BadExampleNotReported(
    /// The name of the rule.
    rule: String,
    /// The path of the example.
    path: String,
  )
  /// The rule finds something in the good source of an example.
  GoodExampleReported(
    /// The name of the rule.
    rule: String,
    /// The path of the example.
    path: String,
  )
  /// `add_exception` got a rule that the standards do not have. The
  /// compiler cannot stop this one: it sees the rule value, not whether
  /// `add_rule` added it.
  ExceptionForUnknownRule(
    /// The name of the rule that the exception got.
    rule: String,
    /// The path of the file of the exception.
    path: String,
  )
  /// `add_exception` names a rule that allows no exception, with
  /// `set_exceptions_allowed(False)`.
  ExceptionNotAllowed(
    /// The name of the rule.
    rule: String,
    /// The path of the file of the exception.
    path: String,
  )
  /// `add_exception` has an empty reason.
  ExceptionWithoutReason(
    /// The name of the rule.
    rule: String,
    /// The path of the file of the exception.
    path: String,
  )
  /// The file of `add_exception` is not a path relative to the root of the
  /// package: it is empty, starts with `/`, or has an empty, `.` or `..`
  /// part.
  InvalidExceptionPath(
    /// The name of the rule.
    rule: String,
    /// The path that the exception got.
    path: String,
  )
  /// A second `add_exception` for the same rule and file.
  RepeatedException(
    /// The name of the rule.
    rule: String,
    /// The path of the file of the exception.
    path: String,
  )
}

/// Which files one call of a rule's check gets.
pub type Input {
  /// The check runs once for each file, and gets a `Files` that holds that
  /// one file.
  EachFile
  /// The check runs once, and gets every file of the package together: for
  /// a check such as "nothing uses this function", which needs them all.
  AllFiles
}

/// The files that one call of a check gets: one file or many, as the
/// rule's input says. A check reads them with `get_files`, so the same check
/// works for either input. Only a run makes one, so a check sees exactly the
/// files that were read.
pub opaque type Files {
  Files(files: List(File))
}

/// One file that a check gets: its path, its module name, its kind, its source
/// and its syntax tree. Only a run makes one, so a finding can only name a
/// file that the check got.
pub opaque type File {
  File(snapshot: ModuleSnapshot)
}

/// One file that a check of texts gets: its path and its text. Only a run
/// makes one, so a finding can only name a file that the check got.
pub opaque type TextFile {
  TextFile(path: String, text: String)
}

/// What a check of texts gets: the text files that its paths name, and
/// the paths of all files of the package. Only a run makes one.
pub opaque type Texts {
  Texts(files: List(TextFile), paths: List(String))
}

/// One file of a package run. A rule with the input `AllFiles` sees both
/// kinds; only a checked file reports problems.
pub type PackageFile {
  /// A file that reports the problems of the run's rules, except
  /// `skipped_rules`, with its nolint exceptions applied. `read_path` is
  /// where the file is read, `report_path` is the path that the module and
  /// its problems carry.
  CheckedFile(
    /// Where the run reads the file.
    read_path: String,
    /// The path that the module and its problems carry.
    report_path: String,
    /// The rules that do not report in this file.
    skipped_rules: List(Rule),
  )
  /// A file that a rule with the input `AllFiles` sees and that reports
  /// nothing, such as a file outside the paths of the run.
  UncheckedFile(
    /// Where the run reads the file.
    read_path: String,
    /// The path that the module carries.
    report_path: String,
  )
  /// A file that the rules with the check `OnTexts` read as text, such as
  /// `gleam.toml`. It reports the problems of those rules, except
  /// `skipped_rules`. No rule that reads modules sees it.
  CheckedText(
    /// Where the run reads the file.
    read_path: String,
    /// The path that the problems carry, and that `OnTexts` names.
    report_path: String,
    /// The rules that do not report in this file.
    skipped_rules: List(Rule),
  )
  /// A file of the package that no rule reads, such as an image. The run
  /// does not open it. A check of texts sees its path in `get_paths`.
  ListedFile(
    /// Where the file is.
    read_path: String,
    /// The path that `get_paths` gives.
    report_path: String,
  )
}

/// What a package run found in one file, named by the path it was read
/// from: the report, or the error that stopped the file being read or
/// parsed. an unchecked file's report has no problems.
pub type FileOutcome {
  /// The outcome of one file.
  FileOutcome(
    /// Where the run read the file.
    read_path: String,
    /// The report of the file, or the error that stopped the file being
    /// read or parsed.
    report: Result(LintReport, DreamError(QualityError)),
  )
}

/// What a package run found: the outcome of each file, in the order of the
/// files, and what each rule that is on did.
pub type PackageOutcome {
  /// The outcome of one package run.
  PackageOutcome(
    /// The outcome of each file, in the order of the files.
    files: List(FileOutcome),
    /// Each rule that is on, in the order of the rules.
    rules: List(RuleRun),
  )
}

/// What one rule did in a package run: the files that its check looked at,
/// and the time that its check took.
pub type RuleRun {
  /// The work of one rule.
  RuleRun(
    /// The name of the rule.
    name: String,
    /// The number of files that the check looked at. A rule with the input
    /// `AllFiles` looks at every file of the package, a rule with the input
    /// `EachFile` at each checked file that runs it. A check of texts looks
    /// at each text that it read, and at each file that it reported and
    /// that does not exist.
    files: Int,
    /// The time that the check took, in microseconds.
    microseconds: Int,
  )
}

/// A finding that a run reports, with its file, its rule, its severity and
/// its place. Each reporter gets these, in the result of the run.
pub type Problem {
  /// One problem.
  Problem(
    /// The path of the file, relative to the folder that the run checked.
    path: String,
    /// The name of the rule. A problem of a `nolint` comment has the name
    /// of one of the four rules of the exceptions, such as
    /// `Exceptions.Unused`.
    rule: String,
    /// The severity of the rule in the run.
    severity: Severity,
    /// The bytes of the source that the problem covers.
    span: Span,
    /// The line where the problem starts, counted from 1. It is 0 for a
    /// problem about a whole file, such as a file that does not exist.
    line: Int,
    /// The column where the problem starts, counted in graphemes from 1. It
    /// is 0 for a problem about a whole file.
    column: Int,
    /// What is wrong and how to fix it.
    message: String,
    /// The text of the line where the problem starts, without its line
    /// break. It is empty for a problem about a whole file.
    code: String,
    /// A better text that the person can copy, such as the title of a
    /// commit with each repair that is certain. It is `None` when no
    /// repair is certain. The tool never changes the text itself.
    suggestion: Option(String),
    /// The part of the rule that the problem is about, such as a heading of
    /// `Git.CommitSections`, so that a reporter can print the guidance of
    /// the team for that part. It is `None` for a problem of no part.
    part: Option(String),
  )
}

/// The tool's own errors, typed so that a caller can act on each one.
pub type QualityError {
  /// A file could not be read.
  FileUnreadable(
    /// The path of the file.
    path: String,
    /// Why the file could not be read.
    cause: FileError,
  )
  /// Gleam source could not be parsed.
  SourceUnparseable(
    /// The path of the file.
    path: String,
    /// The line where the parser stopped, counted from 1.
    line: Int,
    /// The column where the parser stopped, counted from 1 in characters.
    column: Int,
    /// The error of the parser.
    cause: glance.Error,
  )
  /// A rule reported a place that is not in the file.
  PlaceOutsideFile(
    /// The path of the file.
    path: String,
    /// The name of the rule.
    rule: String,
    /// The place that the rule reported.
    place: ReportedPlace,
  )
}

/// The place of a finding that is not in its file.
pub type ReportedPlace {
  /// Bytes past the end of the file, an end before the start, or a start
  /// or an end inside a UTF-8 character.
  ReportedBytes(
    /// The first byte.
    start: Int,
    /// The byte after the last.
    end: Int,
  )
  /// A line that the file does not have.
  ReportedLine(
    /// The line, counted from 1.
    line: Int,
  )
}

/// A finding of a rule, with the name of the rule.
type RuleFinding {
  RuleFinding(rule: String, finding: Finding)
}

/// What the check of one rule did: its work, and its findings.
type CheckRun {
  CheckRun(work: RuleRun, findings: List(RuleFinding))
}

/// The result of linting one file: the source it was read from, so the
/// reporter can derive positions, the problems the rules found, and the
/// problems that a `nolint` comment covers.
pub type LintReport {
  /// The report of one file.
  LintReport(
    /// The text of the file.
    source: String,
    /// The problems that the rules found, after the `nolint` comments.
    problems: List(Problem),
    /// The problems that a `nolint` comment covers, each with its reason.
    exceptions: List(Exception),
    /// The fixes of the problems, in the order of the problems. A problem
    /// that a `nolint` comment covers has none here.
    fixes: List(ProblemFix),
  )
}

/// A fix of one problem of a report.
pub type ProblemFix {
  /// One fix.
  ProblemFix(
    /// The problem that the fix removes.
    problem: Problem,
    /// The fix.
    fix: Fix,
  )
}

/// A problem that a `nolint` comment covers, with the reason of the
/// comment. A run counts these, so an exception never goes away unseen.
pub type Exception {
  /// One exception.
  Exception(
    /// The problem that the comment covers.
    problem: Problem,
    /// The reason after `--` in the comment.
    reason: String,
  )
}

/// One file of code in memory for `run_rules_on_sources`: its path, its
/// text, and the rules that do not report in it.
pub type SourceFile {
  /// One file.
  SourceFile(
    /// The path that the module and its problems carry. It decides the
    /// module name and the kind, as for a file of a package.
    path: String,
    /// The text of the file.
    source: String,
    /// The rules that do not report in this file.
    skipped_rules: List(Rule),
  )
}

/// What every file of a package run shares: the run's rules, the findings
/// of their checks by path, and the rule names a nolint comment may name.
type FileRun {
  FileRun(
    rules: List(Rule),
    rule_findings: Dict(String, List(RuleFinding)),
    known_names: List(String),
  )
}

/// The problems after the `nolint` comments, and the problems that the
/// comments cover, with their reasons.
type Applied {
  Applied(problems: List(Problem), exceptions: List(Exception))
}

/// Why no check ran on the source of an example.
type ExampleUnchecked {
  /// A reader, the compiler or a repository runs the check of the rule.
  RunElsewhere
  /// The source does not parse.
  ExampleNotParsed(cause: glance.Error)
  /// A check of messages that reads no kind has no kind for its example:
  /// `NoMessageKinds` reports the rule.
  NoKindToRead
}

/// Makes the comments of a message that Git removes: the lines that Git
/// takes for comments are gone from the message that it keeps, so a rule
/// may report a line among them as gone.
///
/// Returns the comments, for a `Message` in a test of a rule of messages.
/// `create_kept_comments` states the other fact, and
/// `create_checked_comments` finds the fact out only when a rule asks.
///
/// ### The comments of a message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_comments.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   create_checked_comments, create_kept_comments, create_removed_comments,
///   get_comment_lines, is_removed_by_git,
/// }
///
/// /// The comment lines of a message in a test of a rule, which Git removes.
/// pub fn get_removed_comments() -> #(List(String), Bool) {
///   let comments = create_removed_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines that Git can keep, such as the lines of a message that
/// /// git commit --cleanup=verbatim writes.
/// pub fn get_kept_comments() -> #(List(String), Bool) {
///   let comments = create_kept_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines whose removal the tool finds out only when a rule asks.
/// /// Here the check gives the answer that it is handed.
/// pub fn is_removal_checked(answer: Bool) -> Bool {
///   create_checked_comments(["# On branch main"], check: fn() { answer })
///   |> is_removed_by_git
/// }
/// ```
pub fn create_removed_comments(lines: List(String)) -> Comments {
  Comments(lines:, removal: Known(removed: True))
}

/// Makes the comments of a message that Git can keep: the lines that Git
/// takes for comments may stay in the message, as with
/// `git commit --cleanup=verbatim`, so a rule must not report a line among
/// them as gone.
///
/// Returns the comments, for a `Message` in a test of a rule of messages.
/// `create_removed_comments` states the other fact, and
/// `create_checked_comments` finds the fact out only when a rule asks.
///
/// ### The comments of a message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_comments.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   create_checked_comments, create_kept_comments, create_removed_comments,
///   get_comment_lines, is_removed_by_git,
/// }
///
/// /// The comment lines of a message in a test of a rule, which Git removes.
/// pub fn get_removed_comments() -> #(List(String), Bool) {
///   let comments = create_removed_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines that Git can keep, such as the lines of a message that
/// /// git commit --cleanup=verbatim writes.
/// pub fn get_kept_comments() -> #(List(String), Bool) {
///   let comments = create_kept_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines whose removal the tool finds out only when a rule asks.
/// /// Here the check gives the answer that it is handed.
/// pub fn is_removal_checked(answer: Bool) -> Bool {
///   create_checked_comments(["# On branch main"], check: fn() { answer })
///   |> is_removed_by_git
/// }
/// ```
pub fn create_kept_comments(lines: List(String)) -> Comments {
  Comments(lines:, removal: Known(removed: False))
}

/// Makes the comments of a message whose removal the tool finds out only
/// when a rule asks, because that can start programs. `check` answers
/// whether Git removes the lines.
///
/// Returns the comments. `is_removed_by_git` calls `check` each time that
/// a rule asks, and never when no rule asks.
///
/// ### The comments of a message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_comments.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   create_checked_comments, create_kept_comments, create_removed_comments,
///   get_comment_lines, is_removed_by_git,
/// }
///
/// /// The comment lines of a message in a test of a rule, which Git removes.
/// pub fn get_removed_comments() -> #(List(String), Bool) {
///   let comments = create_removed_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines that Git can keep, such as the lines of a message that
/// /// git commit --cleanup=verbatim writes.
/// pub fn get_kept_comments() -> #(List(String), Bool) {
///   let comments = create_kept_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines whose removal the tool finds out only when a rule asks.
/// /// Here the check gives the answer that it is handed.
/// pub fn is_removal_checked(answer: Bool) -> Bool {
///   create_checked_comments(["# On branch main"], check: fn() { answer })
///   |> is_removed_by_git
/// }
/// ```
pub fn create_checked_comments(
  lines: List(String),
  check check: fn() -> Bool,
) -> Comments {
  Comments(lines:, removal: Checked(check:))
}

/// Gets the lines that Git takes for comments, as the person typed them.
///
/// Returns the lines, in the order of the message. They are not in the
/// title or the body of the message.
///
/// ### The comments of a message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_comments.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   create_checked_comments, create_kept_comments, create_removed_comments,
///   get_comment_lines, is_removed_by_git,
/// }
///
/// /// The comment lines of a message in a test of a rule, which Git removes.
/// pub fn get_removed_comments() -> #(List(String), Bool) {
///   let comments = create_removed_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines that Git can keep, such as the lines of a message that
/// /// git commit --cleanup=verbatim writes.
/// pub fn get_kept_comments() -> #(List(String), Bool) {
///   let comments = create_kept_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines whose removal the tool finds out only when a rule asks.
/// /// Here the check gives the answer that it is handed.
/// pub fn is_removal_checked(answer: Bool) -> Bool {
///   create_checked_comments(["# On branch main"], check: fn() { answer })
///   |> is_removed_by_git
/// }
/// ```
pub fn get_comment_lines(comments: Comments) -> List(String) {
  comments.lines
}

/// Whether Git removes the comment lines from the commit. It is false when
/// the tool cannot know it: `core.commentChar` is `auto`, or the command
/// of the commit can have changed the cleanup, as `--cleanup=verbatim`.
///
/// Returns true only when the tool knows that the commit does not get the
/// lines. It can start programs: ask it only for a line that matters.
///
/// ### The comments of a message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_comments.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   create_checked_comments, create_kept_comments, create_removed_comments,
///   get_comment_lines, is_removed_by_git,
/// }
///
/// /// The comment lines of a message in a test of a rule, which Git removes.
/// pub fn get_removed_comments() -> #(List(String), Bool) {
///   let comments = create_removed_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines that Git can keep, such as the lines of a message that
/// /// git commit --cleanup=verbatim writes.
/// pub fn get_kept_comments() -> #(List(String), Bool) {
///   let comments = create_kept_comments(["# Please enter the commit message."])
///   #(get_comment_lines(comments), is_removed_by_git(comments))
/// }
///
/// /// Comment lines whose removal the tool finds out only when a rule asks.
/// /// Here the check gives the answer that it is handed.
/// pub fn is_removal_checked(answer: Bool) -> Bool {
///   create_checked_comments(["# On branch main"], check: fn() { answer })
///   |> is_removed_by_git
/// }
/// ```
pub fn is_removed_by_git(comments: Comments) -> Bool {
  case comments.removal {
    Known(removed:) -> removed
    Checked(check:) -> check()
  }
}

/// Makes a finding at bytes of a file, such as the span of a node in its
/// syntax tree. glance gives each node such a span.
///
/// Returns the finding. The run turns it into a problem with the name and
/// the severity of the rule. When the span is not in the file, the run stops
/// for that file with the error `PlaceOutsideFile`.
///
/// ### Write a rule of your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/no_float_total.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_example, create_finding, create_rule, get_files, get_syntax,
///   set_examples, set_why,
/// }
/// import glance.{
///   type CustomType, type Definition, type Variant, type VariantField,
///   LabelledVariantField, NamedType,
/// }
/// import gleam/list.{any, filter, flat_map, map}
/// import gleam/option.{None}
///
/// /// No field with the name `total` has the type `Float`.
/// pub fn no_float_total() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotal",
///     description: "A field named `total` is not a `Float`.",
///     check: OnModules(find_float_totals),
///   )
///   |> set_why(
///     "A `Float` cannot hold each cent. We lost 3 cents on a real order.",
///   )
///   |> set_examples([
///     create_example(
///       path: "src/shop/cart.gleam",
///       bad: "pub type Cart { Cart(total: Float) }",
///       good: "pub type Cart { Cart(total: Int) }",
///     ),
///   ])
/// }
///
/// fn find_float_totals(files: Files, _settings: Settings) -> List(Finding) {
///   flat_map(get_files(files), find_in_file)
/// }
///
/// fn find_in_file(file: File) -> List(Finding) {
///   get_syntax(file).custom_types
///   |> filter(has_float_total)
///   |> map(create_total_finding(_, file))
/// }
///
/// fn has_float_total(type_: Definition(CustomType)) -> Bool {
///   type_.definition.variants
///   |> flat_map(get_fields)
///   |> any(is_float_total)
/// }
///
/// fn get_fields(variant: Variant) -> List(VariantField) {
///   variant.fields
/// }
///
/// fn is_float_total(field: VariantField) -> Bool {
///   case field {
///     LabelledVariantField(
///       label: "total",
///       item: NamedType(name: "Float", module: None, ..),
///     ) -> True
///     _ -> False
///   }
/// }
///
/// fn create_total_finding(type_: Definition(CustomType), file: File) -> Finding {
///   create_finding(
///     file,
///     at: type_.definition.location,
///     message: type_.definition.name <> " has a total that is a Float",
///   )
/// }
/// ```
pub fn create_finding(
  file: File,
  at span: Span,
  message message: String,
) -> Finding {
  Finding(path: get_path(file), place: AtSpan(span), message:, fixes: [])
}

/// Makes a finding on a whole line of a file, for a check that reads the
/// source as text. The first line is line 1.
///
/// Returns the finding. The problem covers the bytes of the line, without its
/// line end. When the file has no such line, the run stops for that file with
/// the error `PlaceOutsideFile`.
///
/// ### Report a whole line <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/create_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_line_finding, create_rule, get_files, get_source,
/// }
/// import gleam/list.{filter_map, flat_map, index_map}
/// import gleam/string.{contains, split}
///
/// /// A rule of your own: no line of a module holds `TODO`.
/// pub fn no_todo() -> Rule {
///   create_rule(
///     name: "Team.NoTodo",
///     description: "A module holds no TODO.",
///     check: OnModules(find_todos),
///   )
/// }
///
/// fn find_todos(files: Files, _settings: Settings) -> List(Finding) {
///   flat_map(get_files(files), find_todos_in_file)
/// }
///
/// fn find_todos_in_file(file: File) -> List(Finding) {
///   get_source(file)
///   |> split("\n")
///   |> index_map(get_todo_line)
///   |> filter_map(create_todo_finding(file, _))
/// }
///
/// fn get_todo_line(text: String, index: Int) -> #(Int, Bool) {
///   #(index + 1, contains(text, "TODO"))
/// }
///
/// fn create_todo_finding(file: File, line: #(Int, Bool)) -> Result(Finding, Nil) {
///   case line {
///     #(number, True) ->
///       Ok(create_line_finding(file, line: number, message: "finish the TODO"))
///     #(_, False) -> Error(Nil)
///   }
/// }
/// ```
pub fn create_line_finding(
  file: File,
  line line: Int,
  message message: String,
) -> Finding {
  Finding(path: get_path(file), place: AtLine(line), message:, fixes: [])
}

/// Adds a fix to a finding. The command `fix` makes a fix of a finding
/// that no `nolint` comment covers. A safe fix needs no flag. An unsafe fix
/// needs `--unsafe`. A suggestion runs only when a person picks it with
/// `fix --choose`.
///
/// Returns the finding with the fix after its other fixes.
///
/// ### A finding with a fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/fix/count_cents.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Finding, Edit, Fix, Unsafe, add_fix, create_finding, get_path,
/// }
/// import glance.{type Span}
///
/// /// A finding on a `Float` total, with a fix that makes the type `Int`. The
/// /// fix changes the API, so it runs only with `fix --unsafe`.
/// pub fn create_float_finding(file: File, type_: Span) -> Finding {
///   create_finding(file, at: type_, message: "this total is a Float")
///   |> add_fix(
///     Fix(
///       title: "Count cents",
///       safety: Unsafe(because: "the type of the field changes"),
///       edits: [Edit(path: get_path(file), span: type_, text: "Int")],
///     ),
///   )
/// }
/// ```
pub fn add_fix(finding: Finding, fix: Fix) -> Finding {
  Finding(..finding, fixes: append(finding.fixes, [fix]))
}

/// Makes an example for a rule. The path decides the module name and the kind
/// of the file, as for a file of a run.
///
/// Returns the example. Give it to the rule with `set_examples`.
///
/// ### Write a rule of your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/no_float_total.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_example, create_finding, create_rule, get_files, get_syntax,
///   set_examples, set_why,
/// }
/// import glance.{
///   type CustomType, type Definition, type Variant, type VariantField,
///   LabelledVariantField, NamedType,
/// }
/// import gleam/list.{any, filter, flat_map, map}
/// import gleam/option.{None}
///
/// /// No field with the name `total` has the type `Float`.
/// pub fn no_float_total() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotal",
///     description: "A field named `total` is not a `Float`.",
///     check: OnModules(find_float_totals),
///   )
///   |> set_why(
///     "A `Float` cannot hold each cent. We lost 3 cents on a real order.",
///   )
///   |> set_examples([
///     create_example(
///       path: "src/shop/cart.gleam",
///       bad: "pub type Cart { Cart(total: Float) }",
///       good: "pub type Cart { Cart(total: Int) }",
///     ),
///   ])
/// }
///
/// fn find_float_totals(files: Files, _settings: Settings) -> List(Finding) {
///   flat_map(get_files(files), find_in_file)
/// }
///
/// fn find_in_file(file: File) -> List(Finding) {
///   get_syntax(file).custom_types
///   |> filter(has_float_total)
///   |> map(create_total_finding(_, file))
/// }
///
/// fn has_float_total(type_: Definition(CustomType)) -> Bool {
///   type_.definition.variants
///   |> flat_map(get_fields)
///   |> any(is_float_total)
/// }
///
/// fn get_fields(variant: Variant) -> List(VariantField) {
///   variant.fields
/// }
///
/// fn is_float_total(field: VariantField) -> Bool {
///   case field {
///     LabelledVariantField(
///       label: "total",
///       item: NamedType(name: "Float", module: None, ..),
///     ) -> True
///     _ -> False
///   }
/// }
///
/// fn create_total_finding(type_: Definition(CustomType), file: File) -> Finding {
///   create_finding(
///     file,
///     at: type_.definition.location,
///     message: type_.definition.name <> " has a total that is a Float",
///   )
/// }
/// ```
pub fn create_example(
  path path: String,
  bad bad: String,
  good good: String,
) -> Example {
  Example(path:, bad:, good:)
}

/// Makes a rule with a name, a description and a check.
///
/// Returns the rule with the severity `Error`, the input `EachFile`, both
/// inputs allowed, no file patterns, no settings, no link, no why and no
/// examples. The name is the name that reports and `nolint` comments use.
///
/// ### Make a rule of your own <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/create_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_line_finding, create_rule, get_files, get_source,
/// }
/// import gleam/list.{filter_map, flat_map, index_map}
/// import gleam/string.{contains, split}
///
/// /// A rule of your own: no line of a module holds `TODO`.
/// pub fn no_todo() -> Rule {
///   create_rule(
///     name: "Team.NoTodo",
///     description: "A module holds no TODO.",
///     check: OnModules(find_todos),
///   )
/// }
///
/// fn find_todos(files: Files, _settings: Settings) -> List(Finding) {
///   flat_map(get_files(files), find_todos_in_file)
/// }
///
/// fn find_todos_in_file(file: File) -> List(Finding) {
///   get_source(file)
///   |> split("\n")
///   |> index_map(get_todo_line)
///   |> filter_map(create_todo_finding(file, _))
/// }
///
/// fn get_todo_line(text: String, index: Int) -> #(Int, Bool) {
///   #(index + 1, contains(text, "TODO"))
/// }
///
/// fn create_todo_finding(file: File, line: #(Int, Bool)) -> Result(Finding, Nil) {
///   case line {
///     #(number, True) ->
///       Ok(create_line_finding(file, line: number, message: "finish the TODO"))
///     #(_, False) -> Error(Nil)
///   }
/// }
/// ```
pub fn create_rule(
  name name: String,
  description description: String,
  check check: Check,
) -> Rule {
  Rule(
    name: name,
    description: description,
    link: None,
    why: None,
    examples: [],
    severity: severity.Error,
    input: get_first_input(check),
    allowed_inputs: get_check_inputs(check),
    include: [],
    exclude: [],
    settings: Settings([]),
    check: check,
    release_check: None,
    exceptions_allowed: True,
    guidance: None,
    part_guidances: [],
    parts: None,
  )
}

/// Keep the ordinary check for samples and runs without a known target.
/// The release check reads the same input as the ordinary check.
@internal
pub fn set_release_check(rule: Rule, check: Check) -> Rule {
  Rule(..rule, release_check: Some(check))
}

/// Only look up the branch if a rule needs it.
@internal
pub fn has_release_checks(rules: ValidRules) -> Bool {
  any(rules.rules, has_release_check)
}

/// Resolve once for the whole run, including proof copies outside Git.
@internal
pub fn apply_release_checks(rules: ValidRules) -> ValidRules {
  ValidRules(list.map(rules.rules, apply_release_check))
}

/// Makes a rule package from its name and its rules.
///
/// Returns the package. `name` is the name of the Hex package, so the run
/// can say where a rule came from. The rules keep their order. A team can
/// change each rule with `set_rule`, and turn it off with `set_severity(Off)`.
///
/// ### The rule package of a team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/shop_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// //// The rule package of a shop team: a small rule package, as a team would
/// //// publish it on Hex. It gives names, limits, whys and links to the general
/// //// rules of Dream Quality. The links are placeholders.
///
/// import dream_quality.{
///   type Rule, type RulePackage, create_package, set_exclude, set_link, set_why,
/// }
/// import dream_quality/rules/code
/// import dream_quality/rules/imports.{dependency_levels}
///
/// /// All rules of the shop team. A team that adds the package gets each one.
/// pub fn create_shop_standards() -> RulePackage {
///   create_package(name: "shop_standards", rules: [
///     no_nested_case(),
///     no_error_discard(),
///     few_parameters(),
///     dependencies_point_down(),
///   ])
/// }
///
/// /// No `case` inside a `case`.
/// pub fn no_nested_case() -> Rule {
///   code.no_nested_case(max_depth: 1)
///   |> set_why("A named function says what the inner choice is about.")
///   |> set_link("https://example.com/shop-standards#nested-case")
/// }
///
/// /// A `case` on a call names the reason of each error.
/// pub fn no_error_discard() -> Rule {
///   code.no_error_discard()
///   |> set_why("The reason of an error is what a person needs to fix it.")
///   |> set_link("https://example.com/shop-standards#error-reason")
/// }
///
/// /// At most two parameters without a label, except in the tests.
/// pub fn few_parameters() -> Rule {
///   code.few_parameters(max_unlabelled: 2)
///   |> set_exclude(["test/**"])
///   |> set_why("A label says which value goes where.")
///   |> set_link("https://example.com/shop-standards#labels")
/// }
///
/// /// The packages of the shop ship only with packages at a lower level.
/// pub fn dependencies_point_down() -> Rule {
///   dependency_levels(from_lowest: [
///     ["shop_money"],
///     ["shop_cart", "shop_tax"],
///     ["shop_web"],
///   ])
///   |> set_why("If two packages need each other, nobody can release one alone.")
///   |> set_link("https://example.com/shop-standards#levels")
/// }
/// ```
pub fn create_package(
  name name: String,
  rules rules: List(Rule),
) -> RulePackage {
  RulePackage(name:, rules:)
}

/// Gets the name of a rule package.
///
/// Returns the name that `create_package` got.
///
/// ### Read a rule package <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/package_rule_names.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name, get_package_name, get_package_rules}
/// import gleam/list.{map}
/// import gleam/string.{join}
/// import shop_standards.{create_shop_standards}
///
/// /// The name of a rule package, and the names of its rules in their order:
/// /// "shop_standards: Lint.NoNestedCase, Lint.NoErrorDiscard, ...".
/// pub fn describe_package() -> String {
///   let package = create_shop_standards()
///   let names = map(get_package_rules(package), get_name)
///   get_package_name(package) <> ": " <> join(names, ", ")
/// }
/// ```
pub fn get_package_name(package: RulePackage) -> String {
  package.name
}

/// Gets the rules of a rule package.
///
/// Returns the rules in the order that `create_package` got them.
///
/// ### Read a rule package <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/package_rule_names.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{get_name, get_package_name, get_package_rules}
/// import gleam/list.{map}
/// import gleam/string.{join}
/// import shop_standards.{create_shop_standards}
///
/// /// The name of a rule package, and the names of its rules in their order:
/// /// "shop_standards: Lint.NoNestedCase, Lint.NoErrorDiscard, ...".
/// pub fn describe_package() -> String {
///   let package = create_shop_standards()
///   let names = map(get_package_rules(package), get_name)
///   get_package_name(package) <> ": " <> join(names, ", ")
/// }
/// ```
pub fn get_package_rules(package: RulePackage) -> List(Rule) {
  package.rules
}

/// Sets the link of a rule: a page that tells more about the rule.
///
/// Returns the rule with the link. `explain` and SARIF show it. A
/// rule has no link until you set one.
///
/// ### Explain a rule to your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/explained_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, set_link, set_why}
/// import dream_quality/rules/code.{no_nested_case}
///
/// /// An optional rule with the why and the link of a team.
/// pub fn no_nested_case_of_the_team() -> Rule {
///   no_nested_case(max_depth: 1)
///   |> set_why("A named function says what the inner choice is about.")
///   |> set_link("https://example.com/standards#nested-case")
/// }
/// ```
pub fn set_link(rule: Rule, link: String) -> Rule {
  Rule(..rule, link: Some(link))
}

/// Sets the why of a rule: the reason that the rule exists, in one or two
/// sentences.
///
/// Returns the rule with the why. `explain` and SARIF show it. A
/// rule has no why until you set one.
///
/// ### Explain a rule to your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/explained_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, set_link, set_why}
/// import dream_quality/rules/code.{no_nested_case}
///
/// /// An optional rule with the why and the link of a team.
/// pub fn no_nested_case_of_the_team() -> Rule {
///   no_nested_case(max_depth: 1)
///   |> set_why("A named function says what the inner choice is about.")
///   |> set_link("https://example.com/standards#nested-case")
/// }
/// ```
pub fn set_why(rule: Rule, why: String) -> Rule {
  Rule(..rule, why: Some(why))
}

/// Sets the guidance of a team for a rule: how to do well what the rule
/// asks, such as what a scope names. The tool never checks this text. It
/// prints it where the person or the agent needs it.
///
/// Returns the rule with the guidance. A text of only spaces and line
/// breaks is no guidance. A second guidance replaces the first.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn set_guidance(rule: Rule, guidance: String) -> Rule {
  case trim(guidance) {
    "" -> Rule(..rule, guidance: None)
    _ -> Rule(..rule, guidance: Some(guidance))
  }
}

/// Sets the guidance of a team for one part of a rule, such as a heading
/// of `Git.CommitSections`.
///
/// Returns the rule with the guidance after the guidances it had. The run
/// checks the parts before it starts: a part that the rule does not have,
/// a part given two times, and a part on a rule with no parts are errors
/// of the standards. A part with spaces at its end is the part without
/// them, as the rules read headings.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn set_part_guidance(
  rule: Rule,
  part part: String,
  text text: String,
) -> Rule {
  Rule(..rule, part_guidances: append(rule.part_guidances, [#(part, text)]))
}

/// Names the setting of texts whose texts are the parts of a rule, such as
/// the headings of `Git.CommitSections`.
///
/// Returns the rule. A rule with no such setting has no parts, so a team
/// can give it no guidance for a part.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn set_parts(rule: Rule, setting setting: TextsSetting) -> Rule {
  Rule(..rule, parts: Some(setting))
}

/// Sets the examples of a rule, and replaces the examples that it had.
///
/// Returns the rule with the examples. Before a run reads a file, the run
/// checks each example: the rule must report the bad source and must not
/// report the good source. Each wrong example stops the run with exit code 2.
///
/// ### Write a rule of your team <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/no_float_total.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_example, create_finding, create_rule, get_files, get_syntax,
///   set_examples, set_why,
/// }
/// import glance.{
///   type CustomType, type Definition, type Variant, type VariantField,
///   LabelledVariantField, NamedType,
/// }
/// import gleam/list.{any, filter, flat_map, map}
/// import gleam/option.{None}
///
/// /// No field with the name `total` has the type `Float`.
/// pub fn no_float_total() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotal",
///     description: "A field named `total` is not a `Float`.",
///     check: OnModules(find_float_totals),
///   )
///   |> set_why(
///     "A `Float` cannot hold each cent. We lost 3 cents on a real order.",
///   )
///   |> set_examples([
///     create_example(
///       path: "src/shop/cart.gleam",
///       bad: "pub type Cart { Cart(total: Float) }",
///       good: "pub type Cart { Cart(total: Int) }",
///     ),
///   ])
/// }
///
/// fn find_float_totals(files: Files, _settings: Settings) -> List(Finding) {
///   flat_map(get_files(files), find_in_file)
/// }
///
/// fn find_in_file(file: File) -> List(Finding) {
///   get_syntax(file).custom_types
///   |> filter(has_float_total)
///   |> map(create_total_finding(_, file))
/// }
///
/// fn has_float_total(type_: Definition(CustomType)) -> Bool {
///   type_.definition.variants
///   |> flat_map(get_fields)
///   |> any(is_float_total)
/// }
///
/// fn get_fields(variant: Variant) -> List(VariantField) {
///   variant.fields
/// }
///
/// fn is_float_total(field: VariantField) -> Bool {
///   case field {
///     LabelledVariantField(
///       label: "total",
///       item: NamedType(name: "Float", module: None, ..),
///     ) -> True
///     _ -> False
///   }
/// }
///
/// fn create_total_finding(type_: Definition(CustomType), file: File) -> Finding {
///   create_finding(
///     file,
///     at: type_.definition.location,
///     message: type_.definition.name <> " has a total that is a Float",
///   )
/// }
/// ```
pub fn set_examples(rule: Rule, examples: List(Example)) -> Rule {
  Rule(..rule, examples: examples)
}

/// Gives the rule a name of its own, in place of the name that its author
/// gave it.
///
/// Returns the rule with the new name. Use it to run the same rule more than
/// once, each copy with its own settings, severity, input and files.
/// Reports, `nolint` comments, `explain` and SARIF use the name.
/// When two copies cover the same file, both run and both report. A run
/// reports a name that does not have the form `Department.Name`, and two
/// rules with one name, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_name(rule: Rule, name: String) -> Rule {
  Rule(..rule, name: name)
}

/// Sets how serious a problem of the rule is.
///
/// Returns the rule with the new severity. `Off` turns the rule off, and its
/// `nolint` comments then do nothing.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_severity(rule: Rule, severity: Severity) -> Rule {
  Rule(..rule, severity: severity)
}

/// Sets which files one call of the check gets.
///
/// Returns the rule with the new input. A run reports an input that the rule
/// does not allow, with exit code 2.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, AllFiles, Dev,
///   OnModules, create_line_finding, create_rule, get_files, get_kind, set_input,
/// }
/// import gleam/list.{filter, map}
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     check: OnModules(find_dev_modules),
///   )
///   |> set_input(AllFiles)
/// }
///
/// fn find_dev_modules(files: Files, _settings: Settings) -> List(Finding) {
///   get_files(files)
///   |> filter(is_dev_module)
///   |> map(create_line_finding(_, line: 1, message: "move it to src"))
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_kind(file) == Dev
/// }
/// ```
pub fn set_input(rule: Rule, input: Input) -> Rule {
  Rule(..rule, input: input)
}

/// Sets the inputs that the rule allows.
///
/// Returns the rule with the new list. A rule such as "nothing uses this
/// function" allows only `AllFiles`. A run reports a rule whose input is not
/// in the list, with exit code 2.
///
/// ### Allow only one input <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/few_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Files, type Finding, type Rule, type Settings, AllFiles, OnModules,
///   create_line_finding, create_rule, get_files, set_allowed_inputs, set_input,
/// }
/// import gleam/list.{length}
///
/// /// A rule that needs the whole package: it has at most 50 modules. One
/// /// file alone cannot answer that, so the rule allows only `AllFiles`.
/// pub fn few_modules() -> Rule {
///   create_rule(
///     name: "Team.FewModules",
///     description: "The package has at most 50 modules.",
///     check: OnModules(find_too_many_modules),
///   )
///   |> set_input(AllFiles)
///   |> set_allowed_inputs([AllFiles])
/// }
///
/// fn find_too_many_modules(files: Files, _settings: Settings) -> List(Finding) {
///   let modules = get_files(files)
///   case length(modules) > 50, modules {
///     True, [first, ..] -> [
///       create_line_finding(first, line: 1, message: "split the package"),
///     ]
///     _, _ -> []
///   }
/// }
/// ```
pub fn set_allowed_inputs(rule: Rule, inputs: List(Input)) -> Rule {
  Rule(..rule, allowed_inputs: inputs)
}

/// Sets whether a team can write an exception for the rule, with a
/// `nolint` comment of any level.
///
/// Returns the rule with the new choice. A rule allows exceptions, unless
/// this changed it. When it allows none, each `nolint` comment for the rule
/// is a problem of the rule itself, at its severity, and the comment hides
/// nothing. So a team that turns off the rules of the exceptions still
/// cannot hide a problem of this rule.
///
/// ### Forbid the exceptions of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/strict_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, is_exceptions_allowed, set_exceptions_allowed}
/// import dream_quality/rules/code.{no_error_discard}
///
/// /// The rule for dropped reasons, with no exception: a `nolint` comment for
/// /// it is a problem of the rule, and it hides nothing.
/// pub fn get_strict_discard_rule() -> Rule {
///   no_error_discard()
///   |> set_exceptions_allowed(False)
/// }
///
/// /// Checks whether a team can write an exception for the rule.
/// pub fn can_have_exceptions(rule: Rule) -> Bool {
///   is_exceptions_allowed(rule)
/// }
/// ```
pub fn set_exceptions_allowed(rule: Rule, allowed: Bool) -> Rule {
  Rule(..rule, exceptions_allowed: allowed)
}

/// Sets the files that the rule reports on, as path patterns relative to the
/// package root.
///
/// Returns the rule with the new patterns. An empty list, the default,
/// covers every file. A run reports a pattern that matches no file of the
/// package, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_include(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, include: patterns)
}

/// Sets the files that the rule does not report on, as path patterns
/// relative to the package root.
///
/// Returns the rule with the new patterns. A rule with the input `AllFiles`
/// still sees these files. A run reports a pattern that matches no file of
/// the package, with exit code 2.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn set_exclude(rule: Rule, patterns: List(String)) -> Rule {
  Rule(..rule, exclude: patterns)
}

/// Sets a whole-number setting of the rule.
///
/// Returns the rule with the value. A second call for the same setting
/// replaces the first value. The function that makes the rule calls it with
/// the value of its labelled argument, and the check reads the same value
/// with `get_int`, so `explain` shows the value that the check uses. A run
/// reports a value below the minimum of the setting, with exit code 2.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
///   OnModules, create_int_setting, create_line_finding, create_rule, get_files,
///   get_int, get_source, set_int,
/// }
/// import gleam/list.{flat_map, length}
/// import gleam/string.{split}
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     check: OnModules(find_long_modules),
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn find_long_modules(files: Files, settings: Settings) -> List(Finding) {
///   let most = get_int(settings, most_setting())
///   flat_map(get_files(files), find_long_module(_, most))
/// }
///
/// fn find_long_module(file: File, most: Int) -> List(Finding) {
///   let count = length(split(get_source(file), "\n"))
///   case count > most {
///     True -> [create_line_finding(file, line: most + 1, message: "split it")]
///     False -> []
///   }
/// }
/// ```
pub fn set_int(
  rule rule: Rule,
  setting setting: IntSetting,
  value value: Int,
) -> Rule {
  let Settings(stored) = rule.settings
  Rule(
    ..rule,
    settings: Settings([
      IntValue(setting:, value:),
      ..filter(stored, is_other_setting(_, setting.name))
    ]),
  )
}

/// Gets the name of a rule.
///
/// Returns the name that reports, `nolint` comments and `explain` use.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_link, get_name, get_why}
/// import gleam/option.{map, unwrap}
///
/// /// Describes a rule in one line, as a help page can show it. A rule with
/// /// no why and no link gives only its name and description.
/// pub fn describe_rule(rule: Rule) -> String {
///   let why = unwrap(get_why(rule), "")
///   let link = map(get_link(rule), add_see) |> unwrap("")
///   get_name(rule) <> ": " <> get_description(rule) <> " " <> why <> link
/// }
///
/// fn add_see(link: String) -> String {
///   " See " <> link
/// }
/// ```
pub fn get_name(rule: Rule) -> String {
  rule.name
}

/// Gets the description of a rule.
///
/// Returns the one sentence that says what the rule checks.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_link, get_name, get_why}
/// import gleam/option.{map, unwrap}
///
/// /// Describes a rule in one line, as a help page can show it. A rule with
/// /// no why and no link gives only its name and description.
/// pub fn describe_rule(rule: Rule) -> String {
///   let why = unwrap(get_why(rule), "")
///   let link = map(get_link(rule), add_see) |> unwrap("")
///   get_name(rule) <> ": " <> get_description(rule) <> " " <> why <> link
/// }
///
/// fn add_see(link: String) -> String {
///   " See " <> link
/// }
/// ```
pub fn get_description(rule: Rule) -> String {
  rule.description
}

/// Gets the link of a rule.
///
/// Returns `Some` with the link that `set_link` gave, or `None` when the rule
/// has no link.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_link, get_name, get_why}
/// import gleam/option.{map, unwrap}
///
/// /// Describes a rule in one line, as a help page can show it. A rule with
/// /// no why and no link gives only its name and description.
/// pub fn describe_rule(rule: Rule) -> String {
///   let why = unwrap(get_why(rule), "")
///   let link = map(get_link(rule), add_see) |> unwrap("")
///   get_name(rule) <> ": " <> get_description(rule) <> " " <> why <> link
/// }
///
/// fn add_see(link: String) -> String {
///   " See " <> link
/// }
/// ```
pub fn get_link(rule: Rule) -> Option(String) {
  rule.link
}

/// Gets the why of a rule.
///
/// Returns `Some` with the why that `set_why` gave, or `None` when the rule
/// has no why.
///
/// ### Describe a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/describe_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, get_description, get_link, get_name, get_why}
/// import gleam/option.{map, unwrap}
///
/// /// Describes a rule in one line, as a help page can show it. A rule with
/// /// no why and no link gives only its name and description.
/// pub fn describe_rule(rule: Rule) -> String {
///   let why = unwrap(get_why(rule), "")
///   let link = map(get_link(rule), add_see) |> unwrap("")
///   get_name(rule) <> ": " <> get_description(rule) <> " " <> why <> link
/// }
///
/// fn add_see(link: String) -> String {
///   " See " <> link
/// }
/// ```
pub fn get_why(rule: Rule) -> Option(String) {
  rule.why
}

/// Gets the guidance of a team for the rule, as `set_guidance` gave it.
///
/// Returns `None` for a rule with no guidance.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn get_guidance(rule: Rule) -> Option(String) {
  rule.guidance
}

/// Gets the guidance of a team for each part of the rule, as part and text,
/// in the order of `set_part_guidance`.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn get_part_guidances(rule: Rule) -> List(#(String, String)) {
  rule.part_guidances
}

/// Gets the parts of the rule, such as the headings of
/// `Git.CommitSections`, as its settings hold them now.
///
/// Returns an empty list for a rule with no parts.
///
/// ### The guidance of a rule and of its parts <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Rule, type Settings, type TextsSetting,
///   Commit, OnMessages, create_rule, create_texts_setting, get_guidance,
///   get_part_guidances, get_parts, set_guidance, set_part_guidance, set_parts,
///   set_texts,
/// }
/// import gleam/option.{type Option}
///
/// /// A rule whose parts are the first words that a title can have, with the
/// /// guidance of the team for the rule and for the part `Fix`.
/// pub fn create_first_word_rule() -> Rule {
///   create_rule(
///     name: "Team.FirstWord",
///     description: "A title starts with a word of the list.",
///     check: OnMessages([Commit], get_no_findings),
///   )
///   |> set_texts(setting: get_words_setting(), value: ["Add", "Fix", "Remove"])
///   |> set_parts(setting: get_words_setting())
///   |> set_guidance("Say what the commit does for the user.")
///   |> set_part_guidance(part: "Fix", text: "Name the bug, not the code.")
/// }
///
/// /// What the rule holds: its parts, its guidance, and the guidance of each
/// /// part.
/// pub fn get_first_word_guidance() -> #(
///   List(String),
///   Option(String),
///   List(#(String, String)),
/// ) {
///   let rule = create_first_word_rule()
///   #(get_parts(rule), get_guidance(rule), get_part_guidances(rule))
/// }
///
/// fn get_words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that a title can start with.",
///     default: ["Add", "Fix"],
///   )
/// }
///
/// fn get_no_findings(
///   _message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   []
/// }
/// ```
pub fn get_parts(rule: Rule) -> List(String) {
  case rule.parts {
    Some(setting) -> get_texts(rule.settings, setting)
    None -> []
  }
}

/// Gets the examples of the rule.
///
/// Returns the examples in the order of `set_examples`, or an empty list.
///
/// ### Read the examples of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_examples.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Example, type Rule, Example, get_examples}
/// import gleam/list.{map}
///
/// /// The path of each example of the rule, in order.
/// pub fn get_example_paths(rule: Rule) -> List(String) {
///   get_examples(rule)
///   |> map(get_example_path)
/// }
///
/// fn get_example_path(example: Example) -> String {
///   let Example(path:, ..) = example
///   path
/// }
/// ```
pub fn get_examples(rule: Rule) -> List(Example) {
  rule.examples
}

/// Gets the severity of the rule.
///
/// Returns `Error`, unless `set_severity` changed it.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Input, type Rule, get_exclude, get_include, get_input, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its input, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Input, List(String), List(String)) {
///   #(get_severity(rule), get_input(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_severity(rule: Rule) -> Severity {
  rule.severity
}

/// Gets the input of the rule.
///
/// Returns `EachFile`, unless `set_input` changed it.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Input, type Rule, get_exclude, get_include, get_input, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its input, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Input, List(String), List(String)) {
///   #(get_severity(rule), get_input(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_input(rule: Rule) -> Input {
  rule.input
}

/// Checks whether a team can write an exception for the rule.
///
/// Returns `True`, unless `set_exceptions_allowed` changed it.
///
/// ### Forbid the exceptions of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/strict_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, is_exceptions_allowed, set_exceptions_allowed}
/// import dream_quality/rules/code.{no_error_discard}
///
/// /// The rule for dropped reasons, with no exception: a `nolint` comment for
/// /// it is a problem of the rule, and it hides nothing.
/// pub fn get_strict_discard_rule() -> Rule {
///   no_error_discard()
///   |> set_exceptions_allowed(False)
/// }
///
/// /// Checks whether a team can write an exception for the rule.
/// pub fn can_have_exceptions(rule: Rule) -> Bool {
///   is_exceptions_allowed(rule)
/// }
/// ```
pub fn is_exceptions_allowed(rule: Rule) -> Bool {
  rule.exceptions_allowed
}

/// Gets the path patterns of the files that the rule reports on.
///
/// Returns an empty list when the rule covers every file.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Input, type Rule, get_exclude, get_include, get_input, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its input, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Input, List(String), List(String)) {
///   #(get_severity(rule), get_input(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_include(rule: Rule) -> List(String) {
  rule.include
}

/// Gets the path patterns of the files that the rule does not report on.
///
/// Returns an empty list when the rule skips no file.
///
/// ### Read how a rule runs <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_run_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Input, type Rule, get_exclude, get_include, get_input, get_severity,
/// }
/// import dream_quality/severity.{type Severity}
///
/// /// Reads back how a rule runs: its severity, its input, the files that it
/// /// reports on, and the files that it skips.
/// pub fn get_rule_run_settings(
///   rule: Rule,
/// ) -> #(Severity, Input, List(String), List(String)) {
///   #(get_severity(rule), get_input(rule), get_include(rule), get_exclude(rule))
/// }
/// ```
pub fn get_exclude(rule: Rule) -> List(String) {
  rule.exclude
}

/// Gets the settings of the rule.
///
/// Returns each setting with its value, in the order that they were set. A
/// setting that the rule never set is not in the list.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list.{map}
///
/// /// Lists the settings of a rule, one line each, as `explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn get_setting_values(rule: Rule) -> List(SettingValue) {
  let Settings(stored) = rule.settings
  reverse(stored)
}

/// Makes a whole-number setting from its name, description, default and
/// minimum.
///
/// Returns the setting. Make it once in the module of the rule, and give the
/// same value to `set_int` and `get_int`.
///
/// Give a default of at least the minimum. `validate_rules` and
/// `validate_standards` refuse a default below the minimum with
/// `SettingDefaultBelowMinimum`, and the command line stops with exit code
/// 2. They see the setting only when the rule sets a value with `set_int`:
/// a setting that the rule never sets is not checked, and `get_int` gives
/// its default as it is.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
///   OnModules, create_int_setting, create_line_finding, create_rule, get_files,
///   get_int, get_source, set_int,
/// }
/// import gleam/list.{flat_map, length}
/// import gleam/string.{split}
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     check: OnModules(find_long_modules),
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn find_long_modules(files: Files, settings: Settings) -> List(Finding) {
///   let most = get_int(settings, most_setting())
///   flat_map(get_files(files), find_long_module(_, most))
/// }
///
/// fn find_long_module(file: File, most: Int) -> List(Finding) {
///   let count = length(split(get_source(file), "\n"))
///   case count > most {
///     True -> [create_line_finding(file, line: most + 1, message: "split it")]
///     False -> []
///   }
/// }
/// ```
pub fn create_int_setting(
  name name: String,
  description description: String,
  default default: Int,
  minimum minimum: Int,
) -> IntSetting {
  IntSetting(name:, description:, default:, minimum:)
}

/// Makes a setting that holds a list of texts.
///
/// Returns the setting. `name` is the name that reports show, `description`
/// says what the texts are, and `default` is the value of a rule that did
/// not set it.
///
/// ### A rule with a list of words <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/allowed_words_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts,
///   type TextsSetting, OnTexts, create_rule, create_text_finding,
///   create_texts_setting, get_text, get_text_files, get_texts, set_texts,
/// }
/// import gleam/list.{append, filter, flat_map, map}
/// import gleam/string.{contains, split}
///
/// /// The words that README.md must not use. A team gives its own list.
/// pub fn words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that README.md must not use.",
///     default: [],
///   )
/// }
///
/// /// Reports each line of README.md with a word of the list.
/// pub fn banned_words() -> Rule {
///   create_rule(
///     name: "Docs.BannedWords",
///     description: "README.md uses none of the banned words.",
///     check: OnTexts(paths: ["README.md"], find: find_banned_words),
///   )
///   |> set_texts(setting: words_setting(), value: ["simply", "obviously"])
/// }
///
/// fn find_banned_words(texts: Texts, settings: Settings) -> List(Finding) {
///   let words = get_texts(settings, words_setting())
///   flat_map(get_text_files(texts), find_in_file(_, words))
/// }
///
/// fn find_in_file(file: TextFile, words: List(String)) -> List(Finding) {
///   get_text(file)
///   |> split("\n")
///   |> find_in_lines(file:, words:, number: 1)
/// }
///
/// fn find_in_lines(
///   lines: List(String),
///   file file: TextFile,
///   words words: List(String),
///   number number: Int,
/// ) -> List(Finding) {
///   case lines {
///     [] -> []
///     [line, ..rest] ->
///       filter(words, contains(line, _))
///       |> map(create_text_finding(file, line: number, message: _))
///       |> append(find_in_lines(rest, file:, words:, number: number + 1))
///   }
/// }
/// ```
pub fn create_texts_setting(
  name name: String,
  description description: String,
  default default: List(String),
) -> TextsSetting {
  TextsSetting(name:, description:, default:, holds: PlainTexts, ordered: False)
}

/// Makes a setting that holds patterns of texts, such as the scopes that a
/// title can have.
///
/// Returns the setting. A pattern is plain text, `*` for any text,
/// `{a,b}` for one of some texts, `{digits}` for one digit or more, and
/// `{word}` for letters, digits and `-`. Write `{*}`, `{{}` and `{}}` for
/// a literal `*`, `{` and `}`. A pattern matches the whole text, and
/// braces do not nest. A run checks each pattern before it starts, and
/// stops with exit code 2 at a pattern that does not parse, with its
/// column.
///
/// ### The part and the better text of a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/finding_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Problem, type Rule, type RuleProblem,
///   type Settings, type TextsSetting, Commit, OnMessages, SourceMessage,
///   create_message, create_message_finding, create_pattern_setting, create_rule,
///   get_part, get_suggestion, get_texts, run_rules_on_messages, set_part,
///   set_parts, set_suggestion, validate_rules,
/// }
/// import gleam/list.{filter, map}
/// import gleam/option.{type Option}
/// import gleam/result
/// import gleam/string.{drop_end, ends_with, length}
///
/// /// A rule that reports a title that ends with one of its endings. Each
/// /// problem names the ending as its part, and gives the title without it.
/// pub fn create_ending_rule() -> Rule {
///   create_rule(
///     name: "Team.TitleEnding",
///     description: "A title does not end with a full stop.",
///     check: OnMessages([Commit], get_ending_findings),
///   )
///   |> set_parts(setting: get_endings_setting())
/// }
///
/// /// The part of each problem of the title.
/// pub fn get_ending_parts(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_part))
/// }
///
/// /// The better title of each problem of the title.
/// pub fn get_ending_suggestions(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_suggestion))
/// }
///
/// fn run_ending_rule(title: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message = create_message(kind: Commit, text: title)
///   use rules <- result.map(validate_rules([create_ending_rule()]))
///   run_rules_on_messages([SourceMessage(place: "commit", message:)], rules)
/// }
///
/// fn get_endings_setting() -> TextsSetting {
///   create_pattern_setting(
///     name: "endings",
///     description: "The texts that a title does not end with.",
///     default: ["."],
///   )
/// }
///
/// fn get_ending_findings(
///   message: Message,
///   settings: Settings,
/// ) -> List(MessageFinding) {
///   get_texts(settings, get_endings_setting())
///   |> filter(ends_with(message.title, _))
///   |> map(create_ending_finding(_, message.title))
/// }
///
/// fn create_ending_finding(ending: String, title: String) -> MessageFinding {
///   create_message_finding(line: 1, message: "the title ends with " <> ending)
///   |> set_part(ending)
///   |> set_suggestion(drop_end(title, length(ending)))
/// }
/// ```
pub fn create_pattern_setting(
  name name: String,
  description description: String,
  default default: List(String),
) -> TextsSetting {
  TextsSetting(
    name:,
    description:,
    default:,
    holds: PatternTexts,
    ordered: False,
  )
}

/// Makes a setting that holds one choice from a fixed list, such as who
/// calls an item.
///
/// Returns the setting. Its value is `default` or one text of `others`,
/// and `default` when the rule does not set it, so the default is always a
/// choice. `validate_rules` refuses any other value
/// with `SettingValueUnknown`, also one that a team sets by the name of the
/// setting with `set_texts`.
///
/// ### A setting of choices <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/choice_setting.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Files, type Finding, type Rule, type RuleProblem, type Settings,
///   type TextsSetting, type ValidRules, OnModules, create_choice_setting,
///   create_rule, set_texts, validate_rules,
/// }
///
/// /// Who calls the code of a package: any package, or the package itself.
/// pub fn get_callers_setting() -> TextsSetting {
///   create_choice_setting(
///     name: "callers",
///     description: "Who calls the code: any for any package, own for the package itself.",
///     default: "any",
///     others: ["own"],
///   )
/// }
///
/// /// The rule of a team, with the callers that the team chose.
/// pub fn team_callers(callers callers: String) -> Rule {
///   create_rule(
///     name: "Team.Callers",
///     description: "The code has the callers that the team chose.",
///     check: OnModules(find_nothing),
///   )
///   |> set_texts(setting: get_callers_setting(), value: [callers])
/// }
///
/// /// Error([SettingValueUnknown(rule: "Team.Callers", setting: "callers",
/// /// value: ["oen"], allowed: ["any", "own"])]): "oen" is not a choice.
/// pub fn check_misspelled_callers() -> Result(ValidRules, List(RuleProblem)) {
///   validate_rules([team_callers(callers: "oen")])
/// }
///
/// fn find_nothing(_files: Files, _settings: Settings) -> List(Finding) {
///   []
/// }
/// ```
pub fn create_choice_setting(
  name name: String,
  description description: String,
  default default: String,
  others others: List(String),
) -> TextsSetting {
  TextsSetting(
    name:,
    description:,
    default: [default],
    holds: ChoiceTexts(allowed: [default, ..others]),
    ordered: False,
  )
}

/// Marks a setting of texts as ordered: the order of its texts is their
/// meaning, such as levels from the lowest.
///
/// Returns the setting. The section for agents numbers the texts of an
/// ordered setting when it writes them as a list, and uses bullets for the
/// texts of any other setting.
///
/// ### A setting whose order is its meaning <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/ordered_setting.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type SettingValue, type TextsSetting, create_texts_setting, get_setting_name,
///   is_ordered_setting, set_ordered,
/// }
///
/// /// The package names of each level, from the lowest. The order is the
/// /// meaning of the list, so the setting is ordered.
/// pub fn levels_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "levels",
///     description: "The package names of each level, from the lowest.",
///     default: [],
///   )
///   |> set_ordered
/// }
///
/// /// The name of a setting, with "in order" when its order is its meaning.
/// pub fn describe_setting(value: SettingValue) -> String {
///   case is_ordered_setting(value) {
///     True -> get_setting_name(value) <> ", in order"
///     False -> get_setting_name(value)
///   }
/// }
/// ```
pub fn set_ordered(setting: TextsSetting) -> TextsSetting {
  TextsSetting(..setting, ordered: True)
}

/// Sets a list of texts on a rule.
///
/// Returns the rule with the value. A second value for the same setting
/// takes the place of the first.
///
/// ### A rule with a list of words <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/allowed_words_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts,
///   type TextsSetting, OnTexts, create_rule, create_text_finding,
///   create_texts_setting, get_text, get_text_files, get_texts, set_texts,
/// }
/// import gleam/list.{append, filter, flat_map, map}
/// import gleam/string.{contains, split}
///
/// /// The words that README.md must not use. A team gives its own list.
/// pub fn words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that README.md must not use.",
///     default: [],
///   )
/// }
///
/// /// Reports each line of README.md with a word of the list.
/// pub fn banned_words() -> Rule {
///   create_rule(
///     name: "Docs.BannedWords",
///     description: "README.md uses none of the banned words.",
///     check: OnTexts(paths: ["README.md"], find: find_banned_words),
///   )
///   |> set_texts(setting: words_setting(), value: ["simply", "obviously"])
/// }
///
/// fn find_banned_words(texts: Texts, settings: Settings) -> List(Finding) {
///   let words = get_texts(settings, words_setting())
///   flat_map(get_text_files(texts), find_in_file(_, words))
/// }
///
/// fn find_in_file(file: TextFile, words: List(String)) -> List(Finding) {
///   get_text(file)
///   |> split("\n")
///   |> find_in_lines(file:, words:, number: 1)
/// }
///
/// fn find_in_lines(
///   lines: List(String),
///   file file: TextFile,
///   words words: List(String),
///   number number: Int,
/// ) -> List(Finding) {
///   case lines {
///     [] -> []
///     [line, ..rest] ->
///       filter(words, contains(line, _))
///       |> map(create_text_finding(file, line: number, message: _))
///       |> append(find_in_lines(rest, file:, words:, number: number + 1))
///   }
/// }
/// ```
pub fn set_texts(
  rule rule: Rule,
  setting setting: TextsSetting,
  value value: List(String),
) -> Rule {
  let Settings(stored) = rule.settings
  Rule(
    ..rule,
    settings: Settings([
      TextsValue(setting: get_declared_setting(stored, setting), value:),
      ..filter(stored, is_other_setting(_, setting.name))
    ]),
  )
}

/// Gets the value of a setting that holds a list of texts.
///
/// Returns the value that the rule set, or the default of the setting.
///
/// ### A rule with a list of words <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/allowed_words_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts,
///   type TextsSetting, OnTexts, create_rule, create_text_finding,
///   create_texts_setting, get_text, get_text_files, get_texts, set_texts,
/// }
/// import gleam/list.{append, filter, flat_map, map}
/// import gleam/string.{contains, split}
///
/// /// The words that README.md must not use. A team gives its own list.
/// pub fn words_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "words",
///     description: "The words that README.md must not use.",
///     default: [],
///   )
/// }
///
/// /// Reports each line of README.md with a word of the list.
/// pub fn banned_words() -> Rule {
///   create_rule(
///     name: "Docs.BannedWords",
///     description: "README.md uses none of the banned words.",
///     check: OnTexts(paths: ["README.md"], find: find_banned_words),
///   )
///   |> set_texts(setting: words_setting(), value: ["simply", "obviously"])
/// }
///
/// fn find_banned_words(texts: Texts, settings: Settings) -> List(Finding) {
///   let words = get_texts(settings, words_setting())
///   flat_map(get_text_files(texts), find_in_file(_, words))
/// }
///
/// fn find_in_file(file: TextFile, words: List(String)) -> List(Finding) {
///   get_text(file)
///   |> split("\n")
///   |> find_in_lines(file:, words:, number: 1)
/// }
///
/// fn find_in_lines(
///   lines: List(String),
///   file file: TextFile,
///   words words: List(String),
///   number number: Int,
/// ) -> List(Finding) {
///   case lines {
///     [] -> []
///     [line, ..rest] ->
///       filter(words, contains(line, _))
///       |> map(create_text_finding(file, line: number, message: _))
///       |> append(find_in_lines(rest, file:, words:, number: number + 1))
///   }
/// }
/// ```
pub fn get_texts(settings: Settings, setting: TextsSetting) -> List(String) {
  case list.find(settings.values, is_value_of(_, setting.name)) {
    Ok(TextsValue(value:, ..)) -> value
    Ok(IntValue(..)) | Error(Nil) -> setting.default
  }
}

/// Gets the value of a whole-number setting.
///
/// Returns the value that the rule set, or the default of the setting when
/// the rule did not set it.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
///   OnModules, create_int_setting, create_line_finding, create_rule, get_files,
///   get_int, get_source, set_int,
/// }
/// import gleam/list.{flat_map, length}
/// import gleam/string.{split}
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     check: OnModules(find_long_modules),
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn find_long_modules(files: Files, settings: Settings) -> List(Finding) {
///   let most = get_int(settings, most_setting())
///   flat_map(get_files(files), find_long_module(_, most))
/// }
///
/// fn find_long_module(file: File, most: Int) -> List(Finding) {
///   let count = length(split(get_source(file), "\n"))
///   case count > most {
///     True -> [create_line_finding(file, line: most + 1, message: "split it")]
///     False -> []
///   }
/// }
/// ```
pub fn get_int(settings: Settings, setting: IntSetting) -> Int {
  case list.find(settings.values, is_value_of(_, setting.name)) {
    Ok(IntValue(value:, ..)) -> value
    Ok(TextsValue(..)) | Error(Nil) -> setting.default
  }
}

/// Gets the name of a setting, such as `max_depth`.
///
/// Returns the name from `create_int_setting` or `create_texts_setting`.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list.{map}
///
/// /// Lists the settings of a rule, one line each, as `explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn get_setting_name(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.name
    TextsValue(setting:, ..) -> setting.name
  }
}

/// Checks whether the order of the texts of a setting is their meaning.
///
/// Returns `True` for a setting of texts that `set_ordered` marked, and
/// `False` for any other setting, also for a whole number.
///
/// ### A setting whose order is its meaning <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/ordered_setting.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type SettingValue, type TextsSetting, create_texts_setting, get_setting_name,
///   is_ordered_setting, set_ordered,
/// }
///
/// /// The package names of each level, from the lowest. The order is the
/// /// meaning of the list, so the setting is ordered.
/// pub fn levels_setting() -> TextsSetting {
///   create_texts_setting(
///     name: "levels",
///     description: "The package names of each level, from the lowest.",
///     default: [],
///   )
///   |> set_ordered
/// }
///
/// /// The name of a setting, with "in order" when its order is its meaning.
/// pub fn describe_setting(value: SettingValue) -> String {
///   case is_ordered_setting(value) {
///     True -> get_setting_name(value) <> ", in order"
///     False -> get_setting_name(value)
///   }
/// }
/// ```
pub fn is_ordered_setting(value: SettingValue) -> Bool {
  case value {
    IntValue(..) -> False
    TextsValue(setting:, ..) -> setting.ordered
  }
}

/// Gets the one-line description of a setting.
///
/// Returns the description from `create_int_setting` or `create_texts_setting`.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list.{map}
///
/// /// Lists the settings of a rule, one line each, as `explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn get_setting_description(value: SettingValue) -> String {
  case value {
    IntValue(setting:, ..) -> setting.description
    TextsValue(setting:, ..) -> setting.description
  }
}

/// Formats the value of a setting as Gleam source, such as `2`.
///
/// Returns the text that `explain` shows for the value.
///
/// ### List the settings of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/list_settings.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type SettingValue, format_setting_value, get_setting_description,
///   get_setting_name, get_setting_values,
/// }
/// import gleam/list.{map}
///
/// /// Lists the settings of a rule, one line each, as `explain` shows them.
/// pub fn list_settings(rule: Rule) -> List(String) {
///   map(get_setting_values(rule), format_setting)
/// }
///
/// fn format_setting(value: SettingValue) -> String {
///   get_setting_name(value)
///   <> " = "
///   <> format_setting_value(value)
///   <> ": "
///   <> get_setting_description(value)
/// }
/// ```
pub fn format_setting_value(value: SettingValue) -> String {
  case value {
    IntValue(value:, ..) -> to_string(value)
    TextsValue(value:, ..) -> join(value, "; ")
  }
}

/// Formats an input in the words of the tool: "each file" or "all files".
///
/// Returns the text that a `ValueChange` of the part "input" holds, so a
/// team that reads the changes of its rules can compare them with an input.
///
/// ### Find a widened input <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/input_change.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type SettingChange, AllFiles, EachFile, ValueChange, format_input,
/// }
/// import gleam/list.{contains}
///
/// /// Whether a team made a rule read all files where its package read each
/// /// file.
/// pub fn is_input_widened(changes: List(SettingChange)) -> Bool {
///   contains(
///     changes,
///     ValueChange(
///       part: "input",
///       before: format_input(EachFile),
///       after: format_input(AllFiles),
///     ),
///   )
/// }
/// ```
pub fn format_input(input: Input) -> String {
  case input {
    EachFile -> "each file"
    AllFiles -> "all files"
  }
}

/// Formats a kind of message in the words of the tool, such as
/// "merge_commit".
///
/// Returns the word that a `ValueChange` of the part "kinds" holds, and
/// that the reports of the tool write for the kind.
///
/// ### List the kinds of a rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rule_kinds.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule, format_message_kind, get_message_kinds}
/// import gleam/list.{map}
///
/// /// The kinds of message that a rule reads, in the words of the tool.
/// pub fn format_message_kinds(rule: Rule) -> List(String) {
///   map(get_message_kinds(rule), format_message_kind)
/// }
/// ```
pub fn format_message_kind(kind: MessageKind) -> String {
  case kind {
    Commit -> "commit"
    MergeCommit -> "merge_commit"
    FixupCommit -> "fixup_commit"
    BranchName -> "branch_name"
    PullRequest -> "pull_request"
  }
}

/// Formats a place that a rule reported, such as "the line 9".
///
/// Returns the words that the tool writes for the place of a
/// `PlaceOutsideFile` error, so a team that writes its own message for
/// the error gives the same words.
///
/// ### Write a place outside a file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/outside_place.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type ReportedPlace, format_reported_place}
///
/// /// The words of the tool for a place that a rule reported outside a file.
/// pub fn format_outside_place(place: ReportedPlace, path path: String) -> String {
///   format_reported_place(place) <> " of " <> path
/// }
/// ```
pub fn format_reported_place(place: ReportedPlace) -> String {
  case place {
    ReportedBytes(start:, end:) ->
      "the bytes " <> to_string(start) <> " to " <> to_string(end)
    ReportedLine(line:) -> "the line " <> to_string(line)
  }
}

/// Compares a rule with the form that its rule package gave.
///
/// Returns each part that is not the same, in this order: the severity, the
/// input, the include, the exclude, the settings, the description, the why,
/// the link, the examples, the allowed inputs and the check. The list is
/// empty when the rule is the same. The run shows these changes, so a team
/// sees what it changed in a rule package.
///
/// ### See what a team changed <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/package_rule_changes.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type SettingChange, get_setting_changes, set_severity}
/// import dream_quality/severity.{Warn}
/// import shop_standards.{no_nested_case}
///
/// /// What a team changed in a rule of a package. The rule is a warning now,
/// /// so the list holds ValueChange(part: "severity", before: "error",
/// /// after: "warn").
/// pub fn get_changes_of_the_team() -> List(SettingChange) {
///   no_nested_case()
///   |> set_severity(Warn)
///   |> get_setting_changes(from: no_nested_case())
/// }
/// ```
pub fn get_setting_changes(
  rule: Rule,
  from first: Rule,
) -> List(SettingChange) {
  flatten([
    get_value_change(
      "severity",
      format_severity(first.severity),
      format_severity(rule.severity),
    ),
    get_value_change(
      "input",
      format_input(first.input),
      format_input(rule.input),
    ),
    get_value_change(
      "kinds",
      format_kinds(get_message_kinds(first)),
      format_kinds(get_message_kinds(rule)),
    ),
    get_value_change(
      "include",
      format_patterns(first.include),
      format_patterns(rule.include),
    ),
    get_value_change(
      "exclude",
      format_patterns(first.exclude),
      format_patterns(rule.exclude),
    ),
    get_settings_changes(first.settings.values, rule.settings.values),
    get_other_change("description", first.description == rule.description),
    get_other_change("why", first.why == rule.why),
    get_other_change("link", first.link == rule.link),
    get_other_change("examples", first.examples == rule.examples),
    get_other_change(
      "allowed inputs",
      first.allowed_inputs == rule.allowed_inputs,
    ),
    get_other_change(
      "check",
      first.check == set_kinds(rule.check, get_message_kinds(first)),
    ),
  ])
}

/// Checks the rules of a run before the run reads a file.
///
/// Returns the rules as `ValidRules` when they can run: every function that
/// runs rules takes them, so a rule with a problem never runs. Otherwise
/// returns `Error` with every problem: first each bad name, then each duplicate name, then each
/// setting below its minimum, then each input that a rule does not allow, then
/// each link that is not a URI, then each wrong example. In each group, the problems come in the order of the
/// rules.
///
/// ### Find two rules with one name <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/check_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type RuleProblem, type ValidRules, validate_rules}
/// import dream_quality/rules/code.{no_nested_case}
///
/// /// Checks two copies of one rule that have the same name.
/// pub fn check_twin_rules() -> Result(ValidRules, List(RuleProblem)) {
///   validate_rules([no_nested_case(max_depth: 1), no_nested_case(max_depth: 2)])
/// }
/// ```
pub fn validate_rules(
  rules: List(Rule),
) -> Result(ValidRules, List(RuleProblem)) {
  case get_rule_problems(rules) {
    [] -> Ok(ValidRules(rules:))
    problems -> Error(problems)
  }
}

/// Gets the rules that `validate_rules` checked, in their order.
///
/// Returns the list, for a run that counts or names its rules.
///
/// ### Read the rules of a run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/checked_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type RuleProblem, get_name, get_valid_rules, set_rules_off,
///   validate_rules,
/// }
/// import dream_quality/rules/code.{few_parameters, no_nested_case}
/// import gleam/list.{map}
/// import gleam/result
///
/// /// ["Functions.FewParameters", "Lint.NoNestedCase"]: the names of the rules
/// /// that validation checked, in their order.
/// pub fn get_checked_names() -> Result(List(String), List(RuleProblem)) {
///   validate_rules([
///     few_parameters(max_unlabelled: 2),
///     no_nested_case(max_depth: 1),
///   ])
///   |> result.map(get_valid_rules)
///   |> result.map(map(_, get_name))
/// }
///
/// /// The rules with the rule of nested cases off, still checked: a run skips
/// /// it, as `--only Functions.FewParameters` does.
/// pub fn get_rules_without_nesting() -> Result(List(Rule), List(RuleProblem)) {
///   validate_rules([
///     few_parameters(max_unlabelled: 2),
///     no_nested_case(max_depth: 1),
///   ])
///   |> result.map(set_rules_off(_, where: is_nesting_rule))
///   |> result.map(get_valid_rules)
/// }
///
/// fn is_nesting_rule(rule: Rule) -> Bool {
///   get_name(rule) == "Lint.NoNestedCase"
/// }
/// ```
pub fn get_valid_rules(rules: ValidRules) -> List(Rule) {
  rules.rules
}

/// Turns off each rule that `is_off` picks, and keeps the others.
///
/// Returns the rules, still valid: validation reads no severity, so a rule
/// that is off has the same problems as the rule that was on, which is
/// none. A run skips a rule that is off, as with `set_severity(rule, Off)`.
///
/// ### Turn a rule off for one run <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/checked_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, type RuleProblem, get_name, get_valid_rules, set_rules_off,
///   validate_rules,
/// }
/// import dream_quality/rules/code.{few_parameters, no_nested_case}
/// import gleam/list.{map}
/// import gleam/result
///
/// /// ["Functions.FewParameters", "Lint.NoNestedCase"]: the names of the rules
/// /// that validation checked, in their order.
/// pub fn get_checked_names() -> Result(List(String), List(RuleProblem)) {
///   validate_rules([
///     few_parameters(max_unlabelled: 2),
///     no_nested_case(max_depth: 1),
///   ])
///   |> result.map(get_valid_rules)
///   |> result.map(map(_, get_name))
/// }
///
/// /// The rules with the rule of nested cases off, still checked: a run skips
/// /// it, as `--only Functions.FewParameters` does.
/// pub fn get_rules_without_nesting() -> Result(List(Rule), List(RuleProblem)) {
///   validate_rules([
///     few_parameters(max_unlabelled: 2),
///     no_nested_case(max_depth: 1),
///   ])
///   |> result.map(set_rules_off(_, where: is_nesting_rule))
///   |> result.map(get_valid_rules)
/// }
///
/// fn is_nesting_rule(rule: Rule) -> Bool {
///   get_name(rule) == "Lint.NoNestedCase"
/// }
/// ```
pub fn set_rules_off(
  rules: ValidRules,
  where is_off: fn(Rule) -> Bool,
) -> ValidRules {
  ValidRules(rules: list.map(rules.rules, set_rule_off(_, is_off)))
}

/// Gets the path of a file.
///
/// Returns the path that reports show, relative to the root of the package.
///
/// ### Read the path of a file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/no_space_in_path.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnModules,
///   create_line_finding, create_rule, get_files, get_path,
/// }
/// import gleam/list.{filter, map}
/// import gleam/string.{contains}
///
/// /// A rule that reads the path of each file: no path holds a space.
/// pub fn no_space_in_path() -> Rule {
///   create_rule(
///     name: "Team.NoSpaceInPath",
///     description: "A file path holds no space.",
///     check: OnModules(find_spaces),
///   )
/// }
///
/// fn find_spaces(files: Files, _settings: Settings) -> List(Finding) {
///   get_files(files)
///   |> filter(has_space)
///   |> map(create_line_finding(_, line: 1, message: "rename the file"))
/// }
///
/// fn has_space(file: File) -> Bool {
///   contains(get_path(file), " ")
/// }
/// ```
pub fn get_path(file: File) -> String {
  file.snapshot.path
}

/// Gets the module name of a file.
///
/// Returns the name as an `import` writes it: the path after the first `src`,
/// `test` or `dev` folder, without `.gleam`. For `src/shop/cart.gleam` it is
/// `shop/cart`.
///
/// ### Check all files together <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/all_files_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, AllFiles,
///   OnModules, Source, Test, create_line_finding, create_rule, get_files, get_kind,
///   get_module_name, set_allowed_inputs, set_input, set_severity,
/// }
/// import dream_quality/severity.{Warn}
/// import gleam/list.{contains, filter, map}
///
/// /// A rule that sees all files together: every module under `src` has a
/// /// test module under `test`, so `src/app/user.gleam` needs
/// /// `test/app/user_test.gleam`. One file alone cannot answer that, so the
/// /// rule allows only the input `AllFiles`. It is a warning.
/// pub fn tested_module() -> Rule {
///   create_rule(
///     name: "Team.TestedModule",
///     description: "Every module under src has a test module under test.",
///     check: OnModules(find_untested_modules),
///   )
///   |> set_input(AllFiles)
///   |> set_allowed_inputs([AllFiles])
///   |> set_severity(Warn)
/// }
///
/// fn find_untested_modules(files: Files, _settings: Settings) -> List(Finding) {
///   let modules = get_files(files)
///   let test_names =
///     modules
///     |> filter(is_test_module)
///     |> map(get_module_name)
///   modules
///   |> filter(is_untested(_, test_names))
///   |> map(create_untested_finding)
/// }
///
/// fn is_test_module(module: File) -> Bool {
///   get_kind(module) == Test
/// }
///
/// fn is_untested(module: File, test_names: List(String)) -> Bool {
///   case get_kind(module) {
///     Source -> !contains(test_names, get_module_name(module) <> "_test")
///     _ -> False
///   }
/// }
///
/// fn create_untested_finding(module: File) -> Finding {
///   create_line_finding(
///     module,
///     line: 1,
///     message: "no test module for this module",
///   )
/// }
/// ```
pub fn get_module_name(file: File) -> String {
  file.snapshot.name
}

/// Gets the kind of a file.
///
/// Returns `Source`, `Test` or `Dev`, from the first `src`, `test` or `dev`
/// folder of the path. A file in none of them is `Source`.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, AllFiles, Dev,
///   OnModules, create_line_finding, create_rule, get_files, get_kind, set_input,
/// }
/// import gleam/list.{filter, map}
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     check: OnModules(find_dev_modules),
///   )
///   |> set_input(AllFiles)
/// }
///
/// fn find_dev_modules(files: Files, _settings: Settings) -> List(Finding) {
///   get_files(files)
///   |> filter(is_dev_module)
///   |> map(create_line_finding(_, line: 1, message: "move it to src"))
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_kind(file) == Dev
/// }
/// ```
pub fn get_kind(file: File) -> ModuleKind {
  file.snapshot.kind
}

/// Gets the source of a file.
///
/// Returns the text of the file, for a check that reads lines or words.
///
/// ### Give a rule a setting <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/max_lines.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
///   OnModules, create_int_setting, create_line_finding, create_rule, get_files,
///   get_int, get_source, set_int,
/// }
/// import gleam/list.{flat_map, length}
/// import gleam/string.{split}
///
/// /// A rule with a setting: a module has at most `most` lines. The check
/// /// reads back the value that the rule set.
/// pub fn max_lines(most most: Int) -> Rule {
///   create_rule(
///     name: "Team.MaxLines",
///     description: "A module is short enough to read.",
///     check: OnModules(find_long_modules),
///   )
///   |> set_int(most_setting(), most)
/// }
///
/// fn most_setting() -> IntSetting {
///   create_int_setting(
///     name: "most",
///     description: "The most lines in one module.",
///     default: 400,
///     minimum: 1,
///   )
/// }
///
/// fn find_long_modules(files: Files, settings: Settings) -> List(Finding) {
///   let most = get_int(settings, most_setting())
///   flat_map(get_files(files), find_long_module(_, most))
/// }
///
/// fn find_long_module(file: File, most: Int) -> List(Finding) {
///   let count = length(split(get_source(file), "\n"))
///   case count > most {
///     True -> [create_line_finding(file, line: most + 1, message: "split it")]
///     False -> []
///   }
/// }
/// ```
pub fn get_source(file: File) -> String {
  file.snapshot.source
}

/// Gets the syntax tree of a file.
///
/// Returns the glance module: its imports, types, constants and functions,
/// each with its span. Give a span to `create_finding`.
///
/// ### Read the syntax tree <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/team/long_function_name.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
///   OnModules, create_finding, create_int_setting, create_rule, get_files, get_int,
///   get_syntax, set_int, set_severity,
/// }
/// import dream_quality/severity.{Warn}
/// import glance.{type Definition, type Function, Public}
/// import gleam/list.{filter, flat_map, map}
/// import gleam/string.{length}
///
/// /// A rule with a setting, as a warning: a public function name has at most
/// /// `max_length` characters. The setting is a labelled argument, and the check reads the
/// /// same value back.
/// pub fn long_function_name(max_length max_length: Int) -> Rule {
///   create_rule(
///     name: "Team.LongFunctionName",
///     description: "A public function name is short enough to read at a glance.",
///     check: OnModules(find_long_names),
///   )
///   |> set_int(max_length_setting(), max_length)
///   |> set_severity(Warn)
/// }
///
/// fn max_length_setting() -> IntSetting {
///   create_int_setting(
///     name: "max_length",
///     description: "The most characters in a public function name.",
///     default: 30,
///     minimum: 1,
///   )
/// }
///
/// fn find_long_names(files: Files, settings: Settings) -> List(Finding) {
///   let max_length = get_int(settings, max_length_setting())
///   flat_map(get_files(files), find_long_names_in_file(_, max_length))
/// }
///
/// fn find_long_names_in_file(file: File, max_length: Int) -> List(Finding) {
///   get_syntax(file).functions
///   |> filter(is_long_public_name(_, max_length))
///   |> map(create_long_name_finding(file, _))
/// }
///
/// fn is_long_public_name(
///   definition: Definition(Function),
///   max_length: Int,
/// ) -> Bool {
///   let function = definition.definition
///   function.publicity == Public && length(function.name) > max_length
/// }
///
/// fn create_long_name_finding(
///   file: File,
///   definition: Definition(Function),
/// ) -> Finding {
///   create_finding(
///     file,
///     at: definition.definition.location,
///     message: "shorten the function name",
///   )
/// }
/// ```
pub fn get_syntax(file: File) -> Module {
  file.snapshot.ast
}

/// Gets the files of one call of a check.
///
/// Returns one file for a rule with the input `EachFile`. Returns every file
/// of the package for a rule with the input `AllFiles`, in the order of the
/// run.
///
/// ### Check all files in one call <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/no_dev_modules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, AllFiles, Dev,
///   OnModules, create_line_finding, create_rule, get_files, get_kind, set_input,
/// }
/// import gleam/list.{filter, map}
///
/// /// A rule that reports each module under `dev`, once over all files.
/// pub fn no_dev_modules() -> Rule {
///   create_rule(
///     name: "Team.NoDevModules",
///     description: "The package has no modules under dev.",
///     check: OnModules(find_dev_modules),
///   )
///   |> set_input(AllFiles)
/// }
///
/// fn find_dev_modules(files: Files, _settings: Settings) -> List(Finding) {
///   get_files(files)
///   |> filter(is_dev_module)
///   |> map(create_line_finding(_, line: 1, message: "move it to src"))
/// }
///
/// fn is_dev_module(file: File) -> Bool {
///   get_kind(file) == Dev
/// }
/// ```
pub fn get_files(files: Files) -> List(File) {
  files.files
}

/// Gets the path of a text file.
///
/// Returns the path as `OnTexts` names it, relative to the root of the
/// package. Reports show this path.
///
/// ### A rule that reads gleam.toml <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_finding, get_text, get_text_files, get_text_path,
///   get_text_paths,
/// }
/// import gleam/list.{filter_map}
/// import gleam/string.{starts_with}
///
/// /// Reports a LICENCE file whose first line does not name the licence.
/// pub fn licence_named() -> Rule {
///   create_rule(
///     name: "Package.LicenceNamed",
///     description: "The first line of LICENCE names the licence.",
///     check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
///   )
/// }
///
/// /// The files that the rule reads: ["LICENCE"].
/// pub fn get_licence_paths() -> List(String) {
///   get_text_paths(licence_named())
/// }
///
/// fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
///   filter_map(get_text_files(texts), check_first_line)
/// }
///
/// fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
///   case starts_with(get_text(file), "Apache License") {
///     True -> Error(Nil)
///     False ->
///       Ok(create_text_finding(
///         file,
///         line: 1,
///         message: get_text_path(file) <> " does not start with Apache License",
///       ))
///   }
/// }
/// ```
pub fn get_text_path(file: TextFile) -> String {
  file.path
}

/// Gets the text of a text file.
///
/// Returns the whole text, as the file holds it.
///
/// ### A rule that reads gleam.toml <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_finding, get_text, get_text_files, get_text_path,
///   get_text_paths,
/// }
/// import gleam/list.{filter_map}
/// import gleam/string.{starts_with}
///
/// /// Reports a LICENCE file whose first line does not name the licence.
/// pub fn licence_named() -> Rule {
///   create_rule(
///     name: "Package.LicenceNamed",
///     description: "The first line of LICENCE names the licence.",
///     check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
///   )
/// }
///
/// /// The files that the rule reads: ["LICENCE"].
/// pub fn get_licence_paths() -> List(String) {
///   get_text_paths(licence_named())
/// }
///
/// fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
///   filter_map(get_text_files(texts), check_first_line)
/// }
///
/// fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
///   case starts_with(get_text(file), "Apache License") {
///     True -> Error(Nil)
///     False ->
///       Ok(create_text_finding(
///         file,
///         line: 1,
///         message: get_text_path(file) <> " does not start with Apache License",
///       ))
///   }
/// }
/// ```
pub fn get_text(file: TextFile) -> String {
  file.text
}

/// Makes a finding at a line of a text file, counted from 1.
///
/// Returns the finding. The run turns it into a problem with the name and
/// the severity of the rule. When the file has no such line, the run stops
/// for that file with the error `PlaceOutsideFile`.
///
/// ### A rule that reads gleam.toml <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_finding, get_text, get_text_files, get_text_path,
///   get_text_paths,
/// }
/// import gleam/list.{filter_map}
/// import gleam/string.{starts_with}
///
/// /// Reports a LICENCE file whose first line does not name the licence.
/// pub fn licence_named() -> Rule {
///   create_rule(
///     name: "Package.LicenceNamed",
///     description: "The first line of LICENCE names the licence.",
///     check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
///   )
/// }
///
/// /// The files that the rule reads: ["LICENCE"].
/// pub fn get_licence_paths() -> List(String) {
///   get_text_paths(licence_named())
/// }
///
/// fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
///   filter_map(get_text_files(texts), check_first_line)
/// }
///
/// fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
///   case starts_with(get_text(file), "Apache License") {
///     True -> Error(Nil)
///     False ->
///       Ok(create_text_finding(
///         file,
///         line: 1,
///         message: get_text_path(file) <> " does not start with Apache License",
///       ))
///   }
/// }
/// ```
pub fn create_text_finding(
  file: TextFile,
  line line: Int,
  message message: String,
) -> Finding {
  Finding(path: file.path, place: AtLine(line), message:, fixes: [])
}

/// Makes a finding at bytes of a text file, such as one word of a line.
///
/// Returns the finding. The span counts the bytes from the start of the
/// text, and the report shows the line and the column of its first byte.
/// Use `create_text_finding` for a whole line.
///
/// ### Report each TODO at its column <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/todo_text_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_span_finding, get_text, get_text_files,
/// }
/// import glance.{Span}
/// import gleam/bit_array.{byte_size, from_string}
/// import gleam/list.{flat_map, map}
/// import gleam/string.{split}
///
/// /// Reports each TODO of README.md at its line and column.
/// pub fn no_todo_in_readme() -> Rule {
///   create_rule(
///     name: "Docs.NoTodo",
///     description: "README.md has no TODO.",
///     check: OnTexts(paths: ["README.md"], find: find_todos),
///   )
/// }
///
/// fn find_todos(texts: Texts, _settings: Settings) -> List(Finding) {
///   flat_map(get_text_files(texts), find_file_todos)
/// }
///
/// fn find_file_todos(file: TextFile) -> List(Finding) {
///   get_text(file)
///   |> split("TODO")
///   |> get_todo_starts(offset: 0)
///   |> map(create_todo_finding(file, _))
/// }
///
/// /// The byte of each TODO: the end of each part of the text before it.
/// fn get_todo_starts(parts: List(String), offset offset: Int) -> List(Int) {
///   case parts {
///     [] | [_] -> []
///     [part, ..rest] -> {
///       let start = offset + byte_size(from_string(part))
///       [start, ..get_todo_starts(rest, offset: start + 4)]
///     }
///   }
/// }
///
/// fn create_todo_finding(file: TextFile, start: Int) -> Finding {
///   create_text_span_finding(
///     file,
///     at: Span(start:, end: start + 4),
///     message: "this is a TODO: make it an issue, and remove it",
///   )
/// }
/// ```
pub fn create_text_span_finding(
  file: TextFile,
  at span: Span,
  message message: String,
) -> Finding {
  Finding(path: file.path, place: AtSpan(span), message:, fixes: [])
}

/// Gets the text files that the paths of the rule name, in the order of
/// their paths.
///
/// Returns each text file that the check reads. A check with no path gets
/// none.
///
/// ### A rule that reads gleam.toml <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_finding, get_text, get_text_files, get_text_path,
///   get_text_paths,
/// }
/// import gleam/list.{filter_map}
/// import gleam/string.{starts_with}
///
/// /// Reports a LICENCE file whose first line does not name the licence.
/// pub fn licence_named() -> Rule {
///   create_rule(
///     name: "Package.LicenceNamed",
///     description: "The first line of LICENCE names the licence.",
///     check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
///   )
/// }
///
/// /// The files that the rule reads: ["LICENCE"].
/// pub fn get_licence_paths() -> List(String) {
///   get_text_paths(licence_named())
/// }
///
/// fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
///   filter_map(get_text_files(texts), check_first_line)
/// }
///
/// fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
///   case starts_with(get_text(file), "Apache License") {
///     True -> Error(Nil)
///     False ->
///       Ok(create_text_finding(
///         file,
///         line: 1,
///         message: get_text_path(file) <> " does not start with Apache License",
///       ))
///   }
/// }
/// ```
pub fn get_text_files(texts: Texts) -> List(TextFile) {
  texts.files
}

/// Gets the paths of all files of the package, relative to its root, also
/// of files that the check does not read, such as images.
///
/// Returns each path one time, in order. The run never looks in `build`,
/// `ebin`, `gen`, `_build`, `deps`, `node_modules` or `.git`, except
/// under the folders `src`, `test` and `dev` beside a `gleam.toml`.
///
/// ### Report a file that does not exist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/necessary_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type Texts, OnTexts,
///   create_file_finding, create_rule, get_paths, is_text_check,
/// }
/// import gleam/list.{contains, filter, map}
///
/// /// Reports each file of the list that the package does not have.
/// pub fn necessary_files() -> Rule {
///   create_rule(
///     name: "Package.NecessaryFiles",
///     description: "The package has a README.md, a LICENSE and a CHANGELOG.md.",
///     check: OnTexts(paths: [], find: find_missing_files),
///   )
/// }
///
/// /// True: the rule reads no text, but its check is a check of texts, so it
/// /// gets the paths of the package.
/// pub fn is_necessary_files_text_check() -> Bool {
///   is_text_check(necessary_files())
/// }
///
/// fn find_missing_files(texts: Texts, _settings: Settings) -> List(Finding) {
///   let there = get_paths(texts)
///   ["README.md", "LICENSE", "CHANGELOG.md"]
///   |> filter(is_missing(_, there))
///   |> map(create_missing_finding)
/// }
///
/// fn is_missing(path: String, there: List(String)) -> Bool {
///   !contains(there, path)
/// }
///
/// fn create_missing_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " does not exist: add it")
/// }
/// ```
pub fn get_paths(texts: Texts) -> List(String) {
  texts.paths
}

/// Makes a finding about a whole file, such as a file that must exist and
/// does not.
///
/// Returns the finding. Its problem has the path, the line 0, and no code.
/// A reporter shows the path alone.
///
/// ### Report a file that does not exist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/necessary_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type Texts, OnTexts,
///   create_file_finding, create_rule, get_paths, is_text_check,
/// }
/// import gleam/list.{contains, filter, map}
///
/// /// Reports each file of the list that the package does not have.
/// pub fn necessary_files() -> Rule {
///   create_rule(
///     name: "Package.NecessaryFiles",
///     description: "The package has a README.md, a LICENSE and a CHANGELOG.md.",
///     check: OnTexts(paths: [], find: find_missing_files),
///   )
/// }
///
/// /// True: the rule reads no text, but its check is a check of texts, so it
/// /// gets the paths of the package.
/// pub fn is_necessary_files_text_check() -> Bool {
///   is_text_check(necessary_files())
/// }
///
/// fn find_missing_files(texts: Texts, _settings: Settings) -> List(Finding) {
///   let there = get_paths(texts)
///   ["README.md", "LICENSE", "CHANGELOG.md"]
///   |> filter(is_missing(_, there))
///   |> map(create_missing_finding)
/// }
///
/// fn is_missing(path: String, there: List(String)) -> Bool {
///   !contains(there, path)
/// }
///
/// fn create_missing_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " does not exist: add it")
/// }
/// ```
pub fn create_file_finding(path: String, message message: String) -> Finding {
  Finding(path:, place: AtFile, message:, fixes: [])
}

/// Checks whether the check of a rule is a check of texts, `OnTexts`.
///
/// Returns `True` also for a check of texts with no path, which reads no
/// text and gets only the paths of the package.
///
/// ### Report a file that does not exist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/necessary_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type Texts, OnTexts,
///   create_file_finding, create_rule, get_paths, is_text_check,
/// }
/// import gleam/list.{contains, filter, map}
///
/// /// Reports each file of the list that the package does not have.
/// pub fn necessary_files() -> Rule {
///   create_rule(
///     name: "Package.NecessaryFiles",
///     description: "The package has a README.md, a LICENSE and a CHANGELOG.md.",
///     check: OnTexts(paths: [], find: find_missing_files),
///   )
/// }
///
/// /// True: the rule reads no text, but its check is a check of texts, so it
/// /// gets the paths of the package.
/// pub fn is_necessary_files_text_check() -> Bool {
///   is_text_check(necessary_files())
/// }
///
/// fn find_missing_files(texts: Texts, _settings: Settings) -> List(Finding) {
///   let there = get_paths(texts)
///   ["README.md", "LICENSE", "CHANGELOG.md"]
///   |> filter(is_missing(_, there))
///   |> map(create_missing_finding)
/// }
///
/// fn is_missing(path: String, there: List(String)) -> Bool {
///   !contains(there, path)
/// }
///
/// fn create_missing_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " does not exist: add it")
/// }
/// ```
pub fn is_text_check(rule: Rule) -> Bool {
  is_text_rule(rule)
}

/// Checks whether the check of a rule reads the types of the public API,
/// `OnTypes`.
///
/// Returns `True` for a rule with the check `OnTypes`. The command asks the
/// compiler for the types only when such a rule is on.
///
/// ### Write a rule that reads types <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/typed_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type File, type Files, type Finding, type Rule, type Settings, OnTypes,
///   create_finding, create_rule, get_files, get_module_name, get_syntax,
///   is_types_check,
/// }
/// import dream_quality/types.{
///   type PublicFunction, type PublicTypes, get_function, is_prelude_type,
/// }
/// import glance.{type Definition, type Function}
/// import gleam/list.{filter, flat_map, map}
/// import gleam/option.{None, Some}
/// import gleam/string.{ends_with}
///
/// /// A rule that reads types: a public function whose name ends in `_total`
/// /// does not return a `Float`. The compiler gives the type that the
/// /// function returns also when the code does not write it.
/// pub fn no_float_total_result() -> Rule {
///   create_rule(
///     name: "Shop.NoFloatTotalResult",
///     description: "A function that gives a total does not return a Float.",
///     check: OnTypes(find_float_results),
///   )
/// }
///
/// /// True: the command asks the compiler for the types only when such a rule
/// /// is on.
/// pub fn is_float_total_types_check() -> Bool {
///   is_types_check(no_float_total_result())
/// }
///
/// fn find_float_results(
///   files: Files,
///   types types: PublicTypes,
///   settings _settings: Settings,
/// ) -> List(Finding) {
///   flat_map(get_files(files), find_in_file(_, types))
/// }
///
/// fn find_in_file(file: File, types: PublicTypes) -> List(Finding) {
///   get_syntax(file).functions
///   |> filter(returns_float_total(_, file:, types:))
///   |> map(create_float_finding(_, file))
/// }
///
/// /// A private function is not in the types, so it is never reported.
/// fn returns_float_total(
///   function: Definition(Function),
///   file file: File,
///   types types: PublicTypes,
/// ) -> Bool {
///   let name = function.definition.name
///   case get_function(types, module: get_module_name(file), name:) {
///     Some(public) -> is_float_total(name, public)
///     None -> False
///   }
/// }
///
/// fn create_float_finding(function: Definition(Function), file: File) -> Finding {
///   create_finding(
///     file,
///     at: function.definition.location,
///     message: function.definition.name
///       <> " returns a Float: give the cents as an Int",
///   )
/// }
///
/// fn is_float_total(name: String, public: PublicFunction) -> Bool {
///   ends_with(name, "_total") && is_prelude_type(public.return, "Float")
/// }
/// ```
pub fn is_types_check(rule: Rule) -> Bool {
  case rule.check {
    OnTypes(..) -> True
    OnModules(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> False
  }
}

/// Gets the paths that a rule reads as text.
///
/// Returns the paths of a rule with the check `OnTexts`, and an empty list
/// for a rule that reads modules.
///
/// ### A rule that reads gleam.toml <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/licence_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
///   create_rule, create_text_finding, get_text, get_text_files, get_text_path,
///   get_text_paths,
/// }
/// import gleam/list.{filter_map}
/// import gleam/string.{starts_with}
///
/// /// Reports a LICENCE file whose first line does not name the licence.
/// pub fn licence_named() -> Rule {
///   create_rule(
///     name: "Package.LicenceNamed",
///     description: "The first line of LICENCE names the licence.",
///     check: OnTexts(paths: ["LICENCE"], find: find_unnamed),
///   )
/// }
///
/// /// The files that the rule reads: ["LICENCE"].
/// pub fn get_licence_paths() -> List(String) {
///   get_text_paths(licence_named())
/// }
///
/// fn find_unnamed(texts: Texts, _settings: Settings) -> List(Finding) {
///   filter_map(get_text_files(texts), check_first_line)
/// }
///
/// fn check_first_line(file: TextFile) -> Result(Finding, Nil) {
///   case starts_with(get_text(file), "Apache License") {
///     True -> Error(Nil)
///     False ->
///       Ok(create_text_finding(
///         file,
///         line: 1,
///         message: get_text_path(file) <> " does not start with Apache License",
///       ))
///   }
/// }
/// ```
pub fn get_text_paths(rule: Rule) -> List(String) {
  case rule.check {
    OnTexts(paths:, ..) | OnModulesAndTexts(paths:, ..) -> paths
    OnModules(..)
    | OnTypes(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> []
  }
}

/// Makes a finding at a line of a message, counted from 1: line 1 is the
/// title, and line 3 is the first line of the body.
///
/// Returns the finding. The run turns it into a problem with the name and
/// the severity of the rule, at the place of the message. A line outside
/// the message names the title.
///
/// ### A rule for the name of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/branch_name_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
///   type RuleProblem, type Settings, BranchName, Message, NothingBelowTitle,
///   OnMessages, SourceMessage, create_message_finding, create_rule,
///   get_message_kinds, no_comments, run_rules_on_messages, validate_rules,
/// }
/// import gleam/list.{any}
/// import gleam/option.{None}
/// import gleam/result.{map}
/// import gleam/string.{starts_with}
///
/// /// Reports a branch whose name does not start with `feature/` or `fix/`.
/// pub fn branch_name() -> Rule {
///   create_rule(
///     name: "Git.BranchPrefix",
///     description: "A branch starts with feature/ or fix/.",
///     check: OnMessages([BranchName], find_wrong_branch),
///   )
/// }
///
/// /// The kinds of message that the rule reads: [BranchName].
/// pub fn get_branch_kinds() -> List(MessageKind) {
///   get_message_kinds(branch_name())
/// }
///
/// /// The problems of the rule for the name of a branch.
/// pub fn check_branch(name: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message =
///     Message(
///       kind: BranchName,
///       title: name,
///       body: "",
///       author: "",
///       labels: None,
///       comments: no_comments,
///       below_title: NothingBelowTitle,
///     )
///   use rules <- map(validate_rules([branch_name()]))
///   run_rules_on_messages(
///     [SourceMessage(place: "branch " <> name, message:)],
///     rules,
///   )
/// }
///
/// fn find_wrong_branch(
///   message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   case any(["feature/", "fix/"], starts_with(message.title, _)) {
///     True -> []
///     False -> [
///       create_message_finding(
///         line: 1,
///         message: "the name does not start with feature/ or fix/",
///       ),
///     ]
///   }
/// }
/// ```
pub fn create_message_finding(
  line line: Int,
  message message: String,
) -> MessageFinding {
  MessageFinding(line:, message:, suggestion: None, part: None)
}

/// Gives a problem of messages a better text that the person can copy,
/// such as the title with each repair that is certain.
///
/// Returns the finding with the suggestion. The reporters print it on a
/// line of its own below the problem. The tool never changes the message.
/// Give a suggestion only when it is certain: check it again with the rule
/// before you give it.
///
/// ### The part and the better text of a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/finding_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Problem, type Rule, type RuleProblem,
///   type Settings, type TextsSetting, Commit, OnMessages, SourceMessage,
///   create_message, create_message_finding, create_pattern_setting, create_rule,
///   get_part, get_suggestion, get_texts, run_rules_on_messages, set_part,
///   set_parts, set_suggestion, validate_rules,
/// }
/// import gleam/list.{filter, map}
/// import gleam/option.{type Option}
/// import gleam/result
/// import gleam/string.{drop_end, ends_with, length}
///
/// /// A rule that reports a title that ends with one of its endings. Each
/// /// problem names the ending as its part, and gives the title without it.
/// pub fn create_ending_rule() -> Rule {
///   create_rule(
///     name: "Team.TitleEnding",
///     description: "A title does not end with a full stop.",
///     check: OnMessages([Commit], get_ending_findings),
///   )
///   |> set_parts(setting: get_endings_setting())
/// }
///
/// /// The part of each problem of the title.
/// pub fn get_ending_parts(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_part))
/// }
///
/// /// The better title of each problem of the title.
/// pub fn get_ending_suggestions(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_suggestion))
/// }
///
/// fn run_ending_rule(title: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message = create_message(kind: Commit, text: title)
///   use rules <- result.map(validate_rules([create_ending_rule()]))
///   run_rules_on_messages([SourceMessage(place: "commit", message:)], rules)
/// }
///
/// fn get_endings_setting() -> TextsSetting {
///   create_pattern_setting(
///     name: "endings",
///     description: "The texts that a title does not end with.",
///     default: ["."],
///   )
/// }
///
/// fn get_ending_findings(
///   message: Message,
///   settings: Settings,
/// ) -> List(MessageFinding) {
///   get_texts(settings, get_endings_setting())
///   |> filter(ends_with(message.title, _))
///   |> map(create_ending_finding(_, message.title))
/// }
///
/// fn create_ending_finding(ending: String, title: String) -> MessageFinding {
///   create_message_finding(line: 1, message: "the title ends with " <> ending)
///   |> set_part(ending)
///   |> set_suggestion(drop_end(title, length(ending)))
/// }
/// ```
pub fn set_suggestion(
  finding: MessageFinding,
  suggestion: String,
) -> MessageFinding {
  MessageFinding(..finding, suggestion: Some(suggestion))
}

/// Names the part of the rule that a problem of messages is about, such as
/// the heading of a section.
///
/// Returns the finding with the part. A reporter prints the guidance of the
/// team for that part below the problem. Name a part that `get_parts` of
/// the rule gives.
///
/// ### The part and the better text of a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/finding_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Problem, type Rule, type RuleProblem,
///   type Settings, type TextsSetting, Commit, OnMessages, SourceMessage,
///   create_message, create_message_finding, create_pattern_setting, create_rule,
///   get_part, get_suggestion, get_texts, run_rules_on_messages, set_part,
///   set_parts, set_suggestion, validate_rules,
/// }
/// import gleam/list.{filter, map}
/// import gleam/option.{type Option}
/// import gleam/result
/// import gleam/string.{drop_end, ends_with, length}
///
/// /// A rule that reports a title that ends with one of its endings. Each
/// /// problem names the ending as its part, and gives the title without it.
/// pub fn create_ending_rule() -> Rule {
///   create_rule(
///     name: "Team.TitleEnding",
///     description: "A title does not end with a full stop.",
///     check: OnMessages([Commit], get_ending_findings),
///   )
///   |> set_parts(setting: get_endings_setting())
/// }
///
/// /// The part of each problem of the title.
/// pub fn get_ending_parts(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_part))
/// }
///
/// /// The better title of each problem of the title.
/// pub fn get_ending_suggestions(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_suggestion))
/// }
///
/// fn run_ending_rule(title: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message = create_message(kind: Commit, text: title)
///   use rules <- result.map(validate_rules([create_ending_rule()]))
///   run_rules_on_messages([SourceMessage(place: "commit", message:)], rules)
/// }
///
/// fn get_endings_setting() -> TextsSetting {
///   create_pattern_setting(
///     name: "endings",
///     description: "The texts that a title does not end with.",
///     default: ["."],
///   )
/// }
///
/// fn get_ending_findings(
///   message: Message,
///   settings: Settings,
/// ) -> List(MessageFinding) {
///   get_texts(settings, get_endings_setting())
///   |> filter(ends_with(message.title, _))
///   |> map(create_ending_finding(_, message.title))
/// }
///
/// fn create_ending_finding(ending: String, title: String) -> MessageFinding {
///   create_message_finding(line: 1, message: "the title ends with " <> ending)
///   |> set_part(ending)
///   |> set_suggestion(drop_end(title, length(ending)))
/// }
/// ```
pub fn set_part(finding: MessageFinding, part: String) -> MessageFinding {
  MessageFinding(..finding, part: Some(part))
}

/// Gets the part of the rule that a problem is about, as `set_part` gave
/// it.
///
/// Returns `None` for a problem of no part.
///
/// ### The part and the better text of a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/finding_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Problem, type Rule, type RuleProblem,
///   type Settings, type TextsSetting, Commit, OnMessages, SourceMessage,
///   create_message, create_message_finding, create_pattern_setting, create_rule,
///   get_part, get_suggestion, get_texts, run_rules_on_messages, set_part,
///   set_parts, set_suggestion, validate_rules,
/// }
/// import gleam/list.{filter, map}
/// import gleam/option.{type Option}
/// import gleam/result
/// import gleam/string.{drop_end, ends_with, length}
///
/// /// A rule that reports a title that ends with one of its endings. Each
/// /// problem names the ending as its part, and gives the title without it.
/// pub fn create_ending_rule() -> Rule {
///   create_rule(
///     name: "Team.TitleEnding",
///     description: "A title does not end with a full stop.",
///     check: OnMessages([Commit], get_ending_findings),
///   )
///   |> set_parts(setting: get_endings_setting())
/// }
///
/// /// The part of each problem of the title.
/// pub fn get_ending_parts(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_part))
/// }
///
/// /// The better title of each problem of the title.
/// pub fn get_ending_suggestions(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_suggestion))
/// }
///
/// fn run_ending_rule(title: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message = create_message(kind: Commit, text: title)
///   use rules <- result.map(validate_rules([create_ending_rule()]))
///   run_rules_on_messages([SourceMessage(place: "commit", message:)], rules)
/// }
///
/// fn get_endings_setting() -> TextsSetting {
///   create_pattern_setting(
///     name: "endings",
///     description: "The texts that a title does not end with.",
///     default: ["."],
///   )
/// }
///
/// fn get_ending_findings(
///   message: Message,
///   settings: Settings,
/// ) -> List(MessageFinding) {
///   get_texts(settings, get_endings_setting())
///   |> filter(ends_with(message.title, _))
///   |> map(create_ending_finding(_, message.title))
/// }
///
/// fn create_ending_finding(ending: String, title: String) -> MessageFinding {
///   create_message_finding(line: 1, message: "the title ends with " <> ending)
///   |> set_part(ending)
///   |> set_suggestion(drop_end(title, length(ending)))
/// }
/// ```
pub fn get_part(problem: Problem) -> Option(String) {
  problem.part
}

/// Gets the better text of a problem, as `set_suggestion` gave it.
///
/// Returns `None` for a problem with no suggestion.
///
/// ### The part and the better text of a problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/finding_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type Problem, type Rule, type RuleProblem,
///   type Settings, type TextsSetting, Commit, OnMessages, SourceMessage,
///   create_message, create_message_finding, create_pattern_setting, create_rule,
///   get_part, get_suggestion, get_texts, run_rules_on_messages, set_part,
///   set_parts, set_suggestion, validate_rules,
/// }
/// import gleam/list.{filter, map}
/// import gleam/option.{type Option}
/// import gleam/result
/// import gleam/string.{drop_end, ends_with, length}
///
/// /// A rule that reports a title that ends with one of its endings. Each
/// /// problem names the ending as its part, and gives the title without it.
/// pub fn create_ending_rule() -> Rule {
///   create_rule(
///     name: "Team.TitleEnding",
///     description: "A title does not end with a full stop.",
///     check: OnMessages([Commit], get_ending_findings),
///   )
///   |> set_parts(setting: get_endings_setting())
/// }
///
/// /// The part of each problem of the title.
/// pub fn get_ending_parts(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_part))
/// }
///
/// /// The better title of each problem of the title.
/// pub fn get_ending_suggestions(
///   title: String,
/// ) -> Result(List(Option(String)), List(RuleProblem)) {
///   run_ending_rule(title)
///   |> result.map(map(_, get_suggestion))
/// }
///
/// fn run_ending_rule(title: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message = create_message(kind: Commit, text: title)
///   use rules <- result.map(validate_rules([create_ending_rule()]))
///   run_rules_on_messages([SourceMessage(place: "commit", message:)], rules)
/// }
///
/// fn get_endings_setting() -> TextsSetting {
///   create_pattern_setting(
///     name: "endings",
///     description: "The texts that a title does not end with.",
///     default: ["."],
///   )
/// }
///
/// fn get_ending_findings(
///   message: Message,
///   settings: Settings,
/// ) -> List(MessageFinding) {
///   get_texts(settings, get_endings_setting())
///   |> filter(ends_with(message.title, _))
///   |> map(create_ending_finding(_, message.title))
/// }
///
/// fn create_ending_finding(ending: String, title: String) -> MessageFinding {
///   create_message_finding(line: 1, message: "the title ends with " <> ending)
///   |> set_part(ending)
///   |> set_suggestion(drop_end(title, length(ending)))
/// }
/// ```
pub fn get_suggestion(problem: Problem) -> Option(String) {
  problem.suggestion
}

/// Makes a message from its text as Git keeps it: the first line is the
/// title, and the text after it, without the empty line below the title,
/// is the body.
///
/// Returns the message with no author, no labels and `no_comments`. Its
/// `below_title` says whether the line below the title is empty, holds the
/// body, or is not there.
///
/// ### The body of a commit message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_text.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type BodyLine, Commit, create_message, get_body_lines}
///
/// /// The lines of the body of a commit message, each with its line in the
/// /// message.
/// pub fn get_commit_body(text: String) -> List(BodyLine) {
///   create_message(kind: Commit, text:)
///   |> get_body_lines
/// }
/// ```
pub fn create_message(kind kind: MessageKind, text text: String) -> Message {
  let #(title, body, below_title) = parse_message_parts(text)
  Message(
    kind:,
    title:,
    body:,
    author: "",
    labels: None,
    comments: no_comments,
    below_title:,
  )
}

/// Gets the lines of the body of a message, each with its line in the
/// message.
///
/// Returns the lines in order. After an empty line below the title, the
/// first line of the body is line 3; when the body starts below the title,
/// it is line 2. A message with only a title has no lines.
///
/// ### The body of a commit message <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/message_text.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type BodyLine, Commit, create_message, get_body_lines}
///
/// /// The lines of the body of a commit message, each with its line in the
/// /// message.
/// pub fn get_commit_body(text: String) -> List(BodyLine) {
///   create_message(kind: Commit, text:)
///   |> get_body_lines
/// }
/// ```
pub fn get_body_lines(message: Message) -> List(BodyLine) {
  let first = get_first_body_line(message.below_title)
  case message.body, message.below_title {
    _, NothingBelowTitle | "", _ -> []
    body, _ ->
      split(body, "\n")
      |> index_map(create_indexed_line)
      |> list.map(create_placed_line(_, first:))
  }
}

/// Tells whether a reader checks the rule: its check is `ByReader`.
///
/// Returns `True` for an item of the checklist, and `False` for a rule that
/// the tool checks.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn is_reader_check(rule: Rule) -> Bool {
  case rule.check {
    ByReader(..) -> True
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | OnRepository(..) -> False
  }
}

/// Gets the steps of a rule that a reader checks.
///
/// Returns the steps of `ByReader`, in order, and no step for a rule that
/// the tool checks.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn get_reader_steps(rule: Rule) -> List(String) {
  case rule.check {
    ByReader(steps:, ..) -> steps
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | OnRepository(..) -> []
  }
}

/// Gets what the reader finds when the code follows a rule that a reader
/// checks.
///
/// Returns the `good` text of `ByReader`, and an empty text for a rule that
/// the tool checks.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn get_reader_good(rule: Rule) -> String {
  case rule.check {
    ByReader(good:, ..) -> good
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | OnRepository(..) -> ""
  }
}

/// Gets what the reader does when the code does not follow a rule that a
/// reader checks.
///
/// Returns the `fix` text of `ByReader`, and an empty text for a rule that
/// the tool checks.
///
/// ### An item of the checklist <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/reader_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
///   get_reader_steps, is_reader_check, set_include,
/// }
/// import dream_quality/standards.{
///   type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
///   get_checklist_moment, get_checklist_template, set_checklist_moment,
///   set_checklist_template,
/// }
///
/// /// An item of the checklist. No tool can prove that a comment is true, so
/// /// a person or an agent does the steps, and ticks the box.
/// pub fn comments_are_true() -> Rule {
///   create_rule(
///     name: "Docs.CommentsAreTrue",
///     description: "Comments say what the code does.",
///     check: ByReader(
///       steps: [
///         "Open each function that you changed, and read its comment next to its body.",
///         "For each thing that the comment states, find the line that does it.",
///       ],
///       good: "Each statement has a line that does it.",
///       fix: "Correct the comment. If the code is wrong, correct the code.",
///     ),
///   )
///   |> set_include(["src/**"])
/// }
///
/// /// The team asks for the checklist at each commit, and not in the pull
/// /// request.
/// pub fn ask_at_each_commit() -> Standards {
///   create_standards()
///   |> add_rule(comments_are_true())
///   |> set_checklist_moment(AtEachCommit)
/// }
///
/// /// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
/// pub fn get_moment() -> ChecklistMoment {
///   get_checklist_moment(ask_at_each_commit())
/// }
///
/// /// The template of a pull request that holds the checklist:
/// /// docs/pull_request_template.md.
/// pub fn get_template() -> String {
///   create_standards()
///   |> set_checklist_template("docs/pull_request_template.md")
///   |> get_checklist_template
/// }
///
/// /// True: a reader checks the rule.
/// pub fn is_checked_by_reader() -> Bool {
///   is_reader_check(comments_are_true())
/// }
///
/// /// The two steps of the rule.
/// pub fn get_steps() -> List(String) {
///   get_reader_steps(comments_are_true())
/// }
///
/// /// What a reader finds when the code is right, and what to do when it is
/// /// not.
/// pub fn get_answers() -> #(String, String) {
///   #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
/// }
/// ```
pub fn get_reader_fix(rule: Rule) -> String {
  case rule.check {
    ByReader(fix:, ..) -> fix
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | OnRepository(..) -> ""
  }
}

/// Gets the kinds of message that a rule reads.
///
/// Returns the kinds of a rule with the check `OnMessages`, and an empty
/// list for a rule that reads files.
///
/// ### A rule for the name of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/branch_name_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
///   type RuleProblem, type Settings, BranchName, Message, NothingBelowTitle,
///   OnMessages, SourceMessage, create_message_finding, create_rule,
///   get_message_kinds, no_comments, run_rules_on_messages, validate_rules,
/// }
/// import gleam/list.{any}
/// import gleam/option.{None}
/// import gleam/result.{map}
/// import gleam/string.{starts_with}
///
/// /// Reports a branch whose name does not start with `feature/` or `fix/`.
/// pub fn branch_name() -> Rule {
///   create_rule(
///     name: "Git.BranchPrefix",
///     description: "A branch starts with feature/ or fix/.",
///     check: OnMessages([BranchName], find_wrong_branch),
///   )
/// }
///
/// /// The kinds of message that the rule reads: [BranchName].
/// pub fn get_branch_kinds() -> List(MessageKind) {
///   get_message_kinds(branch_name())
/// }
///
/// /// The problems of the rule for the name of a branch.
/// pub fn check_branch(name: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message =
///     Message(
///       kind: BranchName,
///       title: name,
///       body: "",
///       author: "",
///       labels: None,
///       comments: no_comments,
///       below_title: NothingBelowTitle,
///     )
///   use rules <- map(validate_rules([branch_name()]))
///   run_rules_on_messages(
///     [SourceMessage(place: "branch " <> name, message:)],
///     rules,
///   )
/// }
///
/// fn find_wrong_branch(
///   message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   case any(["feature/", "fix/"], starts_with(message.title, _)) {
///     True -> []
///     False -> [
///       create_message_finding(
///         line: 1,
///         message: "the name does not start with feature/ or fix/",
///       ),
///     ]
///   }
/// }
/// ```
pub fn get_message_kinds(rule: Rule) -> List(MessageKind) {
  case rule.check {
    OnMessages(kinds:, ..) -> kinds
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnRepository(..)
    | ByReader(..) -> []
  }
}

/// Sets the kinds of message that a rule of messages reads. A team that
/// squashes gives a title rule `[Commit, PullRequest]`, because the title
/// of the pull request becomes the commit on the main branch, and one rule
/// with one set of settings reads both.
///
/// Returns the rule with the kinds. A rule that reads no message, such as
/// a rule of modules, comes back as it is. An empty list is a mistake of
/// the standards: the run stops with exit code 2 and names the rule. A
/// change of the kinds of a rule of a package shows in the report as
/// `kinds: commit -> commit pull_request`.
///
/// ### The title rule of a team that squashes <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/squash_kinds.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type MessageKind, type Rule, Commit, PullRequest, get_message_kinds,
///   set_message_kinds,
/// }
/// import dream_quality/rules/git.{NeedsScope, commit_title, create_title_form}
///
/// /// The title rule of a team that squashes: it reads the title of each
/// /// commit, and the title of the pull request, which becomes the commit on
/// /// the main branch.
/// pub fn squashed_title() -> Rule {
///   commit_title(create_title_form(types: ["feat", "fix"], scope: NeedsScope))
///   |> set_message_kinds([Commit, PullRequest])
/// }
///
/// /// The kinds of message that the rule reads: [Commit, PullRequest].
/// pub fn get_squashed_kinds() -> List(MessageKind) {
///   get_message_kinds(squashed_title())
/// }
/// ```
pub fn set_message_kinds(rule: Rule, kinds: List(MessageKind)) -> Rule {
  Rule(..rule, check: set_kinds(rule.check, kinds))
}

/// Makes the files of Git for a check of the repository, such as for a
/// test of a rule. `tracked` holds the files that Git tracks, `added` the
/// files that the commits of the branch added, and `ignored` the paths
/// that Git ignores. Each path is relative to the root of the package. A
/// run makes the files from Git itself.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn create_repository_files(
  tracked tracked: List(String),
  added added: List(AddedFile),
  ignored ignored: List(String),
) -> RepositoryFiles {
  RepositoryFiles(tracked:, added:, ignored:)
}

/// Gets the files that Git tracks in the package, relative to its root:
/// the staged files at a commit, or the files of the commit that the run
/// judges. A submodule is not a file, so it is not in the list.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn get_tracked_files(files: RepositoryFiles) -> List(String) {
  files.tracked
}

/// Gets the files that the commits of the branch added, from the commit
/// where the branch began. A file that a merge brings in counts as added
/// by the merge, and a file that moved counts as added. The list is empty
/// on the base branch.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn get_added_files(files: RepositoryFiles) -> List(AddedFile) {
  files.added
}

/// Gets the paths of the rule's `ignore_paths` that Git ignores, as Git
/// counts it: each `.gitignore`, `.git/info/exclude` and
/// `core.excludesFile`, with their negations. A tracked file does not
/// change the answer.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn get_ignored_paths(files: RepositoryFiles) -> List(String) {
  files.ignored
}

/// Checks whether the check of a rule reads the files of Git,
/// `OnRepository`.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn is_repository_check(rule: Rule) -> Bool {
  case rule.check {
    OnRepository(..) -> True
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | ByReader(..) -> False
  }
}

/// Gets the paths that a check of the repository asks Git about, from the
/// settings of the rule. It is empty for every other check.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn get_ignore_paths(rule: Rule) -> List(String) {
  case rule.check {
    OnRepository(ignore_paths:, ..) -> ignore_paths(rule.settings)
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | ByReader(..) -> []
  }
}

/// Runs each rule that is on and reads the files of Git, once, on the
/// files.
///
/// Returns one problem for each finding, in the order of the rules. Each
/// problem is about a whole file, with the line 0. A rule that is off, or
/// that reads something else, finds nothing.
///
/// ### A rule for log files <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/repository_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
///   type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
///   create_repository_files, create_rule, get_added_files, get_ignore_paths,
///   get_ignored_paths, get_tracked_files, is_repository_check,
///   run_rules_on_repository, validate_rules,
/// }
/// import gleam/list.{contains, filter, map}
/// import gleam/result
/// import gleam/string.{ends_with}
///
/// /// Reports each log file in Git, and a package where Git does not ignore
/// /// `x.log`.
/// pub fn no_logs() -> Rule {
///   create_rule(
///     name: "Git.NoLogs",
///     description: "No log file is in Git, and Git ignores log files.",
///     check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
///   )
/// }
///
/// /// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// /// where Git does not ignore `x.log`.
/// pub fn get_shop_files() -> RepositoryFiles {
///   create_repository_files(
///     tracked: ["src/shop.gleam", "debug.log"],
///     added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
///     ignored: [],
///   )
/// }
///
/// /// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
/// pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
///   use rules <- result.map(validate_rules([no_logs()]))
///   run_rules_on_repository(get_shop_files(), rules)
///   |> map(get_message)
/// }
///
/// /// True: the rule reads the files of Git.
/// pub fn is_no_logs_repository_check() -> Bool {
///   is_repository_check(no_logs())
/// }
///
/// /// ["x.log"]: the path that the run asks Git about.
/// pub fn get_no_logs_ignore_paths() -> List(String) {
///   get_ignore_paths(no_logs())
/// }
///
/// /// ["1a2b3c4"]: the commit that added `debug.log`.
/// pub fn get_added_commits() -> List(String) {
///   get_added_files(get_shop_files()) |> map(get_commit)
/// }
///
/// fn get_log_paths(_settings: Settings) -> List(String) {
///   ["x.log"]
/// }
///
/// fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
///   let logs =
///     get_tracked_files(files)
///     |> filter(ends_with(_, ".log"))
///     |> map(create_log_finding)
///   case contains(get_ignored_paths(files), "x.log") {
///     True -> logs
///     False -> [create_ignore_finding(), ..logs]
///   }
/// }
///
/// fn create_log_finding(path: String) -> Finding {
///   create_file_finding(path, message: path <> " is in Git: remove it")
/// }
///
/// fn create_ignore_finding() -> Finding {
///   create_file_finding(
///     ".gitignore",
///     message: "Git does not ignore x.log: add *.log to .gitignore",
///   )
/// }
///
/// fn get_message(problem: Problem) -> String {
///   problem.message
/// }
///
/// fn get_commit(file: AddedFile) -> String {
///   file.commit
/// }
/// ```
pub fn run_rules_on_repository(
  files: RepositoryFiles,
  rules: ValidRules,
) -> List(Problem) {
  rules.rules
  |> filter(is_on)
  |> flat_map(run_repository_rule(_, files))
}

/// Runs the rules that read messages on each message, and applies the
/// `Nolint: Rule -- reason` lines of each message.
///
/// Returns the problems, in the order of the messages. Each problem names
/// the place of its message in place of a path. A rule that is off, or
/// that does not read the kind of a message, finds nothing there. A
/// `Nolint:` line covers the problems of its rule in that message. A line
/// with no reason, for a rule that the run does not have, or that covers
/// no problem is a problem of one of the four rules of the exceptions,
/// when that rule is in `rules`.
///
/// ### A rule for the name of a branch <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/branch_name_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Message, type MessageFinding, type MessageKind, type Problem, type Rule,
///   type RuleProblem, type Settings, BranchName, Message, NothingBelowTitle,
///   OnMessages, SourceMessage, create_message_finding, create_rule,
///   get_message_kinds, no_comments, run_rules_on_messages, validate_rules,
/// }
/// import gleam/list.{any}
/// import gleam/option.{None}
/// import gleam/result.{map}
/// import gleam/string.{starts_with}
///
/// /// Reports a branch whose name does not start with `feature/` or `fix/`.
/// pub fn branch_name() -> Rule {
///   create_rule(
///     name: "Git.BranchPrefix",
///     description: "A branch starts with feature/ or fix/.",
///     check: OnMessages([BranchName], find_wrong_branch),
///   )
/// }
///
/// /// The kinds of message that the rule reads: [BranchName].
/// pub fn get_branch_kinds() -> List(MessageKind) {
///   get_message_kinds(branch_name())
/// }
///
/// /// The problems of the rule for the name of a branch.
/// pub fn check_branch(name: String) -> Result(List(Problem), List(RuleProblem)) {
///   let message =
///     Message(
///       kind: BranchName,
///       title: name,
///       body: "",
///       author: "",
///       labels: None,
///       comments: no_comments,
///       below_title: NothingBelowTitle,
///     )
///   use rules <- map(validate_rules([branch_name()]))
///   run_rules_on_messages(
///     [SourceMessage(place: "branch " <> name, message:)],
///     rules,
///   )
/// }
///
/// fn find_wrong_branch(
///   message: Message,
///   _settings: Settings,
/// ) -> List(MessageFinding) {
///   case any(["feature/", "fix/"], starts_with(message.title, _)) {
///     True -> []
///     False -> [
///       create_message_finding(
///         line: 1,
///         message: "the name does not start with feature/ or fix/",
///       ),
///     ]
///   }
/// }
/// ```
pub fn run_rules_on_messages(
  messages: List(SourceMessage),
  rules: ValidRules,
) -> List(Problem) {
  let known_names = get_rule_names(rules.rules)
  let running = filter(rules.rules, is_on)
  flat_map(messages, run_rules_on_message(_, rules: running, known_names:))
}

/// Turns a tool error into the error type of `dream_errors`.
///
/// Returns `Unavailable` for `FileUnreadable`, and `Failed` for
/// `SourceUnparseable` and `PlaceOutsideFile`. The message names the path, and
/// the cause is the tool error.
///
/// ### Read the message of a tool error <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/dream_error.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{get_message}
/// import dream_quality.{FileUnreadable, quality_error_to_dream_error}
/// import simplifile.{Enoent}
///
/// /// Turns a missing file into a `dream_errors` error, and reads its message.
/// pub fn describe_missing_file() -> String {
///   FileUnreadable(path: "src/app.gleam", cause: Enoent)
///   |> quality_error_to_dream_error
///   |> get_message
/// }
/// ```
pub fn quality_error_to_dream_error(
  error: QualityError,
) -> DreamError(QualityError) {
  case error {
    FileUnreadable(path:, ..) -> Unavailable("could not read " <> path, error)
    SourceUnparseable(path:, ..) -> Failed("could not parse " <> path, error)
    PlaceOutsideFile(path:, rule:, place:) ->
      Failed(
        rule
          <> " reported "
          <> format_reported_place(place)
          <> " of "
          <> path
          <> ", which is not a place in the file",
        error,
      )
  }
}

/// Converts a byte offset in the source to a line and a column.
///
/// Returns `#(line, column)`, both counted from 1. The column counts
/// graphemes, so `é` is one column.
///
/// ### Find the line and column of each problem <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/positions.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type LintReport, type Problem, byte_to_position}
/// import gleam/list.{map}
///
/// /// Gives the line and the column of each problem in a report.
/// pub fn get_positions(report: LintReport) -> List(#(Int, Int)) {
///   map(report.problems, get_position(_, report.source))
/// }
///
/// fn get_position(problem: Problem, source: String) -> #(Int, Int) {
///   byte_to_position(source, problem.span.start)
/// }
/// ```
pub fn byte_to_position(source: String, byte: Int) -> #(Int, Int) {
  get_position_in_lines(split(source, "\n"), byte, 1, 0)
}

/// Reads one file, parses it, and runs the rules over it.
///
/// Returns a `LintReport` with the source and the problems, after the
/// `nolint` comments of the file are applied. Returns an `Error` with the
/// cause `FileUnreadable` when the file cannot be read, and with the cause
/// `SourceUnparseable` when it does not parse, and with the cause
/// `PlaceOutsideFile` when a rule reports a place that is not in the file.
/// The module name and the kind come from the path, as `get_module_name`
/// and `get_kind` say. A `nolint` comment can name only a rule of `rules`.
///
/// ### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{type Error}
/// import dream_quality.{
///   type Problem, type QualityError, type RuleProblem, type ValidRules,
///   run_rules_on_file, validate_rules,
/// }
/// import dream_quality/rules/code.{no_error_discard, no_nested_case}
/// import gleam/list
/// import gleam/result
///
/// /// The two rules of the run, checked one time before any file is read.
/// pub fn get_rules() -> Result(ValidRules, List(RuleProblem)) {
///   validate_rules([no_nested_case(max_depth: 1), no_error_discard()])
/// }
///
/// /// Runs the rules over one file and returns the rule of each problem, in
/// /// the order of the file.
/// pub fn get_rule_names_in_file(
///   path: String,
///   rules: ValidRules,
/// ) -> Result(List(String), Error(QualityError)) {
///   use report <- result.map(run_rules_on_file(path, rules))
///   list.map(report.problems, get_rule)
/// }
///
/// fn get_rule(problem: Problem) -> String {
///   problem.rule
/// }
/// ```
pub fn run_rules_on_file(
  path: String,
  rules: ValidRules,
) -> Result(LintReport, DreamError(QualityError)) {
  run_rules_on_file_at(path, path, rules)
}

/// Reads one file from `read_path`, and runs the rules as if the file were
/// at `snapshot_path`.
///
/// Returns a `LintReport`, the same as `run_rules_on_file`, with the errors
/// of `run_rules_on_file` for the file at `read_path`. The module name, the
/// kind and the path of each problem come from `snapshot_path`. The command
/// line uses it to read a file where the command names it, and to report it
/// at its path in the package.
///
/// ### Lint a copy of a file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/lint_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_errors.{type Error}
/// import dream_quality.{
///   type Problem, type QualityError, type ValidRules, run_rules_on_file_at,
/// }
/// import gleam/list
/// import gleam/result
///
/// /// Lints a copy of a file with rules that `validate_rules` checked, and
/// /// reports each problem at the path of the original.
/// pub fn get_problem_paths(
///   copy: String,
///   original: String,
///   rules rules: ValidRules,
/// ) -> Result(List(String), Error(QualityError)) {
///   use report <- result.map(run_rules_on_file_at(
///     read_path: copy,
///     snapshot_path: original,
///     rules:,
///   ))
///   list.map(report.problems, get_path)
/// }
///
/// fn get_path(problem: Problem) -> String {
///   problem.path
/// }
/// ```
pub fn run_rules_on_file_at(
  read_path read_path: String,
  snapshot_path snapshot_path: String,
  rules rules: ValidRules,
) -> Result(LintReport, DreamError(QualityError)) {
  use snapshot <- try(load_module(read_path, snapshot_path))
  let file = File(snapshot)
  let running = filter(rules.rules, is_on) |> filter(is_module_rule_for(_, []))
  create_lint_report(
    snapshot,
    running,
    running
      |> list.map(run_check(
        rule: _,
        all: [file],
        checked: [#(file, running)],
        texts: #([], []),
        types: None,
      ))
      |> flat_map(get_check_findings),
    get_known_names(rules.rules),
  )
}

/// Reads and parses every file, then runs the rules over them.
///
/// Returns one `FileOutcome` for each file, in the order of the files. A
/// rule with the input `EachFile` runs on each checked file that does not
/// skip it. A rule with the input `AllFiles` runs once, over every file,
/// unchecked files included, in the order of the files. Each checked file
/// reports the problems of the rules that it does not skip, with its
/// `nolint` comments applied. A `nolint` comment can name any rule of the
/// run, so a comment for a rule that the file skips does nothing. An
/// unchecked file reports no problem.
///
/// When a file cannot be read or parsed, its outcome is the error, and no
/// `AllFiles` check runs, because it would see only a part of the package.
/// The `EachFile` checks of the other files still run. When a rule reports a
/// place that is not in a file, the outcome of that file is the error
/// `PlaceOutsideFile`.
///
/// ### Lint a file with an unchecked file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/lint_package.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileOutcome, type RuleProblem, CheckedFile, UncheckedFile,
///   run_rules_on_package, validate_rules,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import gleam/result.{map}
///
/// /// Lints one file. A rule with the input `AllFiles` also sees a second
/// /// file, which reports nothing.
/// pub fn lint_with_unchecked(
///   checked: String,
///   unchecked: String,
/// ) -> Result(List(FileOutcome), List(RuleProblem)) {
///   use rules <- map(validate_rules([no_nested_case(max_depth: 1)]))
///   let outcome =
///     run_rules_on_package(
///       [
///         CheckedFile(read_path: checked, report_path: checked, skipped_rules: []),
///         UncheckedFile(read_path: unchecked, report_path: unchecked),
///       ],
///       rules,
///     )
///   outcome.files
/// }
/// ```
pub fn run_rules_on_package(
  files: List(PackageFile),
  rules: ValidRules,
) -> PackageOutcome {
  run_package_files(files, rules.rules, types: None)
}

/// Parses each file of code in memory, then runs the rules over them, the
/// same way as `run_rules_on_package`.
///
/// Returns one `FileOutcome` for each file, in the order of the files,
/// named by its path. Each file reports problems, so a rule with the input
/// `AllFiles` sees every file. The errors are the errors of
/// `run_rules_on_package`, except `FileUnreadable`, because nothing is read.
/// The test kit in `dream_quality/sample` runs on it, and so can an editor
/// that checks text that is not saved.
///
/// ### Lint code in memory <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/lint_sources.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type FileOutcome, type RuleProblem, SourceFile, run_rules_on_sources,
///   validate_rules,
/// }
/// import dream_quality/rules/code.{no_nested_case}
/// import gleam/result.{map}
///
/// /// Lints a module that is not saved to a file.
/// pub fn lint_unsaved(
///   text: String,
/// ) -> Result(List(FileOutcome), List(RuleProblem)) {
///   use rules <- map(validate_rules([no_nested_case(max_depth: 1)]))
///   run_rules_on_sources(
///     [SourceFile(path: "src/shop/cart.gleam", source: text, skipped_rules: [])],
///     rules,
///   )
/// }
/// ```
pub fn run_rules_on_sources(
  files: List(SourceFile),
  rules: ValidRules,
) -> List(FileOutcome) {
  run_source_files(files, rules.rules, types: None)
}

/// Runs the command with only the four rules of the exceptions:
/// `gleam run -m dream_quality`.
///
/// Returns nothing. It says that no rule that checks the code is on and how
/// to add one, and halts
/// with exit code 2. A team starts its own standards from the blank file below
/// in `dev/`, and runs it with `gleam run -m our_standards`.
///
/// ### Start your standards <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/blank_standards.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/command.{run_command_line}
/// import dream_quality/standards.{create_standards}
///
/// pub fn main() -> Nil {
///   create_standards()
///   |> run_command_line
/// }
/// ```
@external(erlang, "dream_quality@internal@cli@program", "run_main")
pub fn main() -> Nil

/// A check of modules and texts reads all modules in one call, so its
/// input is always `AllFiles`.
fn get_check_inputs(check: Check) -> List(Input) {
  case check {
    OnModulesAndTexts(..) -> [AllFiles]
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> [EachFile, AllFiles]
  }
}

fn get_first_input(check: Check) -> Input {
  case check {
    OnModulesAndTexts(..) -> AllFiles
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> EachFile
  }
}

/// The line of the message that the first line of the body is on.
fn get_first_body_line(below_title: LineBelowTitle) -> Int {
  case below_title {
    EmptyLineBelowTitle -> 3
    TextBelowTitle | NothingBelowTitle -> 2
  }
}

/// A line of the body, with its place in the body, counted from 0.
fn create_indexed_line(text: String, index: Int) -> BodyLine {
  BodyLine(line: index, text:)
}

/// The line with its line in the message: `first` is the line of the
/// first line of the body.
fn create_placed_line(line: BodyLine, first first: Int) -> BodyLine {
  BodyLine(..line, line: first + line.line)
}

/// The title, the body and the line below the title of the text of a
/// message.
fn parse_message_parts(text: String) -> #(String, String, LineBelowTitle) {
  case split_once(text, "\n") {
    Error(Nil) -> #(text, "", NothingBelowTitle)
    Ok(#(title, "")) -> #(title, "", NothingBelowTitle)
    Ok(#(title, rest)) -> split_body(title, rest)
  }
}

fn split_body(
  title: String,
  rest: String,
) -> #(String, String, LineBelowTitle) {
  case split_once(rest, "\n") {
    Ok(#("", "")) -> #(title, "", NothingBelowTitle)
    Ok(#("", body)) -> #(title, body, EmptyLineBelowTitle)
    Ok(#(_line, _body)) -> #(title, rest, TextBelowTitle)
    Error(Nil) -> #(title, rest, TextBelowTitle)
  }
}

fn set_kinds(check: Check, kinds: List(MessageKind)) -> Check {
  case check {
    OnMessages(find:, ..) -> OnMessages(kinds:, find:)
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | ByReader(..)
    | OnRepository(..) -> check
  }
}

fn format_kinds(kinds: List(MessageKind)) -> String {
  case kinds {
    [] -> "none"
    _ -> join(list.map(kinds, format_message_kind), " ")
  }
}

fn run_repository_rule(rule: Rule, files: RepositoryFiles) -> List(Problem) {
  case rule.check {
    OnRepository(find:, ..) ->
      find(files, rule.settings) |> list.map(create_repository_problem(rule, _))
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnMessages(..)
    | ByReader(..) -> []
  }
}

/// A file in Git has no source here, so each problem is about the whole
/// file.
fn create_repository_problem(rule: Rule, finding: Finding) -> Problem {
  Problem(
    suggestion: None,
    part: None,
    path: finding.path,
    rule: rule.name,
    severity: rule.severity,
    span: Span(start: 0, end: 0),
    line: 0,
    column: 0,
    message: finding.message,
    code: "",
  )
}

/// Reads and parses every file, then runs the rules over them with the
/// types of the public API of the package.
///
/// Returns the same outcome as `run_rules_on_package`. Only the command and
/// the test kit can get the types, so it is not in the docs. A rule with
/// the check `OnTypes` gets the types, and counts as files that it looked at
/// only the modules under `src` that the types have. `run_rules_on_package`
/// runs no such rule: it looks at no file and finds nothing. The command
/// gets the types from `gleam export package-interface`, and the test kit
/// does the same for a sample.
@internal
pub fn run_typed_rules_on_package(
  files: List(PackageFile),
  rules: ValidRules,
  types types: PublicTypes,
) -> PackageOutcome {
  run_package_files(files, rules.rules, types: Some(types))
}

fn run_package_files(
  files: List(PackageFile),
  rules: List(Rule),
  types types: Option(PublicTypes),
) -> PackageOutcome {
  let read = filter(files, is_read_file)
  run_loaded_files(
    read,
    loaded: list.map(read, load_package_file),
    rules:,
    paths: get_package_paths(files),
    types:,
  )
}

/// Parses each file of code in memory, then runs the rules over them with
/// the types of the public API, the same way as
/// `run_typed_rules_on_package`.
///
/// Returns the same outcome as `run_rules_on_sources`. Only the command and
/// the test kit can get the types, so it is not in the docs. The types must
/// come from the same code: the test kit writes a sample to a folder and asks
/// the compiler. With types of other code, a rule can find the wrong
/// things.
@internal
pub fn run_typed_rules_on_sources(
  files: List(SourceFile),
  rules: ValidRules,
  types types: PublicTypes,
) -> List(FileOutcome) {
  run_source_files(files, rules.rules, types: Some(types))
}

fn run_source_files(
  files: List(SourceFile),
  rules: List(Rule),
  types types: Option(PublicTypes),
) -> List(FileOutcome) {
  let package_files = list.map(files, source_to_package_file)
  let outcome =
    run_loaded_files(
      package_files,
      loaded: list.map(files, parse_source_file),
      rules:,
      paths: get_package_paths(package_files),
      types:,
    )
  outcome.files
}

fn is_other_setting(stored: SettingValue, name: String) -> Bool {
  get_setting_name(stored) != name
}

fn is_value_of(stored: SettingValue, name: String) -> Bool {
  get_setting_name(stored) == name
}

fn get_value_change(
  part part: String,
  before before: String,
  after after: String,
) -> List(SettingChange) {
  case before == after {
    True -> []
    False -> [ValueChange(part:, before:, after:)]
  }
}

fn get_other_change(part: String, same: Bool) -> List(SettingChange) {
  case same {
    True -> []
    False -> [OtherChange(part)]
  }
}

fn format_severity(chosen: Severity) -> String {
  case chosen {
    severity.Error -> "error"
    severity.Warn -> "warn"
    severity.Off -> "off"
  }
}

fn format_patterns(patterns: List(String)) -> String {
  case patterns {
    [] -> "none"
    _ -> join(patterns, ", ")
  }
}

/// A change for each setting name of either rule whose value is not the
/// same: first the names of the package, then the new names.
fn get_settings_changes(
  before: List(SettingValue),
  after: List(SettingValue),
) -> List(SettingChange) {
  append(before, after)
  |> list.map(get_setting_name)
  |> unique
  |> flat_map(get_setting_change(_, before:, after:))
}

fn get_setting_change(
  name: String,
  before before: List(SettingValue),
  after after: List(SettingValue),
) -> List(SettingChange) {
  get_value_change(
    part: name,
    before: find_setting_text(before, name),
    after: find_setting_text(after, name),
  )
}

fn find_setting_text(values: List(SettingValue), name: String) -> String {
  values
  |> list.find(has_setting_name(_, name))
  |> result.map(format_setting_value)
  |> unwrap("none")
}

fn has_setting_name(value: SettingValue, name: String) -> Bool {
  get_setting_name(value) == name
}

fn get_rule_problems(rules: List(Rule)) -> List(RuleProblem) {
  flatten([
    filter_map(rules, get_name_problem),
    get_duplicate_problems(rules, []),
    flat_map(rules, get_setting_problems),
    flat_map(rules, get_input_problems),
    filter_map(rules, get_link_problem),
    flat_map(rules, get_text_path_problems),
    flat_map(rules, get_example_problems),
    flat_map(rules, get_part_problems),
    flat_map(rules, get_kinds_problems),
  ])
}

/// A rule of messages that reads no kind of message reads nothing.
fn get_kinds_problems(rule: Rule) -> List(RuleProblem) {
  case rule.check {
    OnMessages(kinds: [], ..) -> [NoMessageKinds(rule: rule.name)]
    OnMessages(..)
    | OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | ByReader(..)
    | OnRepository(..) -> []
  }
}

/// The guidances of parts that name no part of the rule, or one part two
/// times.
fn get_part_problems(rule: Rule) -> List(RuleProblem) {
  let named = list.map(rule.part_guidances, get_guided_part)
  case rule.parts {
    None -> list.map(named, PartGuidanceWithoutParts(rule.name, _))
    Some(_) -> {
      let parts = get_parts(rule)
      append(
        named
          |> filter(is_unknown_part(_, list.map(parts, trim_end)))
          |> list.map(UnknownPart(rule: rule.name, part: _, parts:)),
        named
          |> get_repeated_parts([], [])
          |> list.map(PartGuidanceTwice(rule.name, _)),
      )
    }
  }
}

fn get_guided_part(guidance: #(String, String)) -> String {
  trim_end(guidance.0)
}

fn is_unknown_part(part: String, parts: List(String)) -> Bool {
  !list.contains(parts, part)
}

/// Each part that is there more than one time, one time, in order.
fn get_repeated_parts(
  parts: List(String),
  seen seen: List(String),
  repeated repeated: List(String),
) -> List(String) {
  case parts {
    [] -> reverse(repeated)
    [part, ..rest] ->
      get_repeated_parts(
        rest,
        seen: [part, ..seen],
        repeated: add_repeated(part, seen:, repeated:),
      )
  }
}

fn add_repeated(
  part: String,
  seen seen: List(String),
  repeated repeated: List(String),
) -> List(String) {
  case is_new_repeat(part, seen:, repeated:) {
    True -> [part, ..repeated]
    False -> repeated
  }
}

/// Whether the part was seen before and is not in the list of repeated
/// parts yet.
fn is_new_repeat(
  part: String,
  seen seen: List(String),
  repeated repeated: List(String),
) -> Bool {
  list.contains(seen, part) && !list.contains(repeated, part)
}

fn get_text_path_problems(rule: Rule) -> List(RuleProblem) {
  case rule.check {
    OnTexts(paths:, ..) | OnModulesAndTexts(paths:, ..) ->
      paths
      |> filter(is_bad_text_path)
      |> list.map(InvalidTextPath(rule.name, _))
    OnModules(..)
    | OnTypes(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> []
  }
}

fn is_bad_text_path(path: String) -> Bool {
  is_absolute_or_module(path) || any(split(path, "/"), is_bad_path_part)
}

fn is_absolute_or_module(path: String) -> Bool {
  starts_with(path, "/") || ends_with(path, ".gleam")
}

fn is_bad_path_part(part: String) -> Bool {
  list.contains(["", ".", ".."], part)
}

fn get_example_problems(rule: Rule) -> List(RuleProblem) {
  flat_map(rule.examples, get_example_problem(rule, _))
}

fn get_example_problem(rule: Rule, example: Example) -> List(RuleProblem) {
  case
    run_check_on_example(rule, example.path, example.bad),
    run_check_on_example(rule, example.path, example.good)
  {
    Ok(bad), Ok(good) -> find_example_problems(rule, example.path, bad, good)
    Error(unchecked), _ | _, Error(unchecked) ->
      get_unchecked_example_problems(
        unchecked,
        rule: rule.name,
        path: example.path,
      )
  }
}

/// No check ran on an example. A reader reads the examples of a rule that
/// a reader checks, so they are no problem. The examples of a rule that
/// reads types need the compiler, so the test kit runs them, and they are
/// no problem here. For another rule, the example does not parse.
fn get_unchecked_example_problems(
  unchecked: ExampleUnchecked,
  rule rule: String,
  path path: String,
) -> List(RuleProblem) {
  case unchecked {
    RunElsewhere | NoKindToRead -> []
    ExampleNotParsed(cause:) -> [ExampleUnparseable(rule:, path:, cause:)]
  }
}

fn find_example_problems(
  rule rule: Rule,
  path path: String,
  bad bad: List(Finding),
  good good: List(Finding),
) -> List(RuleProblem) {
  append(
    get_bad_example_problems(bad, rule:, path:),
    get_good_example_problems(good, rule:, path:),
  )
}

/// A problem when the bad example gets no finding.
fn get_bad_example_problems(
  bad: List(Finding),
  rule rule: Rule,
  path path: String,
) -> List(RuleProblem) {
  case bad {
    [] -> [BadExampleNotReported(rule: rule.name, path: path)]
    _ -> []
  }
}

/// A problem when the good example gets a finding.
fn get_good_example_problems(
  good: List(Finding),
  rule rule: Rule,
  path path: String,
) -> List(RuleProblem) {
  case good {
    [] -> []
    _ -> [GoodExampleReported(rule: rule.name, path: path)]
  }
}

/// The findings of the check on one source of an example. A check of
/// modules needs a source that parses. A check of texts reads any text. A
/// check of messages reads the source as a message of the first kind that
/// it reads.
fn run_check_on_example(
  rule rule: Rule,
  path path: String,
  source source: String,
) -> Result(List(Finding), ExampleUnchecked) {
  case rule.check {
    OnModules(find:) ->
      parse_example(path, source)
      |> result.map(run_find_on_example(_, find:, settings: rule.settings))
    OnModulesAndTexts(find:, ..) ->
      parse_example(path, source)
      |> result.map(run_find_on_text_example(_, find:, settings: rule.settings))
    OnTexts(find:, ..) ->
      Ok(find(
        Texts(files: [TextFile(path:, text: source)], paths: [path]),
        rule.settings,
      ))
    OnMessages(kinds: [], ..) -> Error(NoKindToRead)
    OnMessages(kinds: [kind, ..], find:) ->
      Ok(
        find(create_message(kind:, text: source), rule.settings)
        |> list.map(create_example_finding(_, path)),
      )
    OnTypes(..) | OnRepository(..) | ByReader(..) -> Error(RunElsewhere)
  }
}

/// An example of a check of modules and texts is one module, with no
/// text.
fn run_find_on_text_example(
  file: File,
  find find: fn(Files, Texts, Settings) -> List(Finding),
  settings settings: Settings,
) -> List(Finding) {
  find(Files([file]), Texts(files: [], paths: [file.snapshot.path]), settings)
}

fn run_find_on_example(
  file: File,
  find find: fn(Files, Settings) -> List(Finding),
  settings settings: Settings,
) -> List(Finding) {
  find(Files([file]), settings)
}

fn parse_example(
  path: String,
  source: String,
) -> Result(File, ExampleUnchecked) {
  glance.module(source)
  |> result.map(create_snapshot(path:, source:, ast: _))
  |> result.map(File)
  |> map_error(ExampleNotParsed)
}

/// One problem for each rule whose name an earlier rule already has.
fn get_duplicate_problems(
  rules: List(Rule),
  seen: List(String),
) -> List(RuleProblem) {
  case rules {
    [] -> []
    [rule, ..rest] -> get_duplicate_problems_from(rule, rest, seen)
  }
}

fn get_duplicate_problems_from(
  rule rule: Rule,
  rest rest: List(Rule),
  seen seen: List(String),
) -> List(RuleProblem) {
  case list.contains(seen, rule.name) {
    True -> [DuplicateRule(rule.name), ..get_duplicate_problems(rest, seen)]
    False -> get_duplicate_problems(rest, [rule.name, ..seen])
  }
}

/// A name has the form `Department.Name`: two parts or more, split by
/// dots, each part made of letters, digits and underscores.
fn get_name_problem(rule: Rule) -> Result(RuleProblem, Nil) {
  let parts = split(rule.name, ".")
  case list.length(parts) >= 2 {
    True -> get_parts_problem(rule.name, parts)
    False -> Ok(InvalidRuleName(rule.name))
  }
}

fn get_parts_problem(
  name: String,
  parts: List(String),
) -> Result(RuleProblem, Nil) {
  case list.all(parts, is_name_part) {
    True -> Error(Nil)
    False -> Ok(InvalidRuleName(name))
  }
}

fn get_link_problem(rule: Rule) -> Result(RuleProblem, Nil) {
  case rule.link {
    Some(link) -> get_uri_problem(rule.name, link)
    None -> Error(Nil)
  }
}

fn get_uri_problem(rule: String, link: String) -> Result(RuleProblem, Nil) {
  case is_uri(link) {
    True -> Error(Nil)
    False -> Ok(InvalidLink(rule:, link:))
  }
}

/// An absolute URI of RFC 3986: a scheme that starts with a letter and
/// holds letters, digits, `+`, `-` and `.`, then `:`, then only the
/// characters that a URI allows, with at most one `#`.
fn is_uri(link: String) -> Bool {
  case split_once(link, ":") {
    Ok(#(scheme, rest)) ->
      is_scheme(to_graphemes(scheme))
      && is_uri_rest(to_graphemes(rest))
      && list.length(split(rest, "#")) <= 2
    Error(Nil) -> False
  }
}

fn is_scheme(characters: List(String)) -> Bool {
  case characters {
    [first, ..rest] ->
      string.contains(letters, first)
      && list.all(rest, string.contains(letters <> "0123456789+-.", _))
    [] -> False
  }
}

const letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

const hex_digits = "0123456789abcdefABCDEF"

/// Each character is unreserved, a delimiter, or `%` with two hex digits.
fn is_uri_rest(characters: List(String)) -> Bool {
  case characters {
    [] -> True
    ["%", high, low, ..rest] ->
      string.contains(hex_digits, high)
      && string.contains(hex_digits, low)
      && is_uri_rest(rest)
    [character, ..rest] ->
      character != "%"
      && string.contains(
        letters <> "0123456789-._~:/?#[]@!$&'()*+,;=",
        character,
      )
      && is_uri_rest(rest)
  }
}

fn is_name_part(part: String) -> Bool {
  part != "" && list.all(to_graphemes(part), is_name_character)
}

fn is_name_character(character: String) -> Bool {
  string.contains(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_",
    character,
  )
}

fn get_setting_problems(rule: Rule) -> List(RuleProblem) {
  flatten([
    flat_map(get_setting_values(rule), get_int_problems(_, rule.name)),
    flat_map(get_setting_values(rule), get_pattern_problems(_, rule.name)),
    filter_map(get_setting_values(rule), get_choice_problem(_, rule.name)),
  ])
}

fn get_pattern_problems(
  value: SettingValue,
  rule: String,
) -> List(RuleProblem) {
  case value {
    TextsValue(setting: TextsSetting(holds: PatternTexts, name:, ..), value:) ->
      filter_map(value, get_pattern_problem(_, rule:, setting: name))
    TextsValue(..) | IntValue(..) -> []
  }
}

fn get_pattern_problem(
  pattern: String,
  rule rule: String,
  setting setting: String,
) -> Result(RuleProblem, Nil) {
  case parse_pattern(pattern) {
    Ok(_) -> Error(Nil)
    Error(fault) ->
      Ok(InvalidPattern(
        rule:,
        setting:,
        pattern:,
        fault: get_public_fault(fault),
      ))
  }
}

fn get_public_fault(fault: text_pattern.PatternFault) -> PatternFault {
  case fault {
    text_pattern.UnclosedBrace(column) -> UnclosedBrace(column)
    text_pattern.UnopenedBrace(column) -> UnopenedBrace(column)
    text_pattern.EmptyBraces(column) -> EmptyBraces(column)
    text_pattern.UnknownName(column:, name:) -> UnknownName(column:, name:)
    text_pattern.NestedBraces(column) -> NestedBraces(column)
  }
}

fn get_int_problems(value: SettingValue, rule: String) -> List(RuleProblem) {
  case value {
    IntValue(setting:, value:) ->
      append(
        get_default_problems(setting, rule),
        get_value_problems(setting, value, rule:),
      )
    TextsValue(..) -> []
  }
}

fn get_default_problems(
  setting: IntSetting,
  rule: String,
) -> List(RuleProblem) {
  case setting.default < setting.minimum {
    True -> [
      SettingDefaultBelowMinimum(
        rule:,
        setting: setting.name,
        default: setting.default,
        minimum: setting.minimum,
      ),
    ]
    False -> []
  }
}

fn get_value_problems(
  setting: IntSetting,
  value: Int,
  rule rule: String,
) -> List(RuleProblem) {
  case value < setting.minimum {
    True -> [
      SettingBelowMinimum(
        rule:,
        setting: setting.name,
        value:,
        minimum: setting.minimum,
      ),
    ]
    False -> []
  }
}

fn get_input_problems(rule: Rule) -> List(RuleProblem) {
  case list.contains(rule.allowed_inputs, rule.input) {
    True -> []
    False -> [InputNotAllowed(rule: rule.name, input: rule.input)]
  }
}

/// A problem at a span of a source, with its line, column and line of code.
/// The lines are the source split at each line break, made one time for
/// each file.
fn create_located_problem(
  lines: List(String),
  path path: String,
  rule rule: String,
  severity severity: Severity,
  span span: Span,
  message message: String,
) -> Problem {
  let #(line, column, code) =
    find_byte_position(
      get_first_line(lines),
      rest: drop(lines, 1),
      byte: span.start,
      line: 1,
    )
  Problem(
    suggestion: None,
    part: None,
    path: path,
    rule: rule,
    severity: severity,
    span: span,
    line: line,
    column: column,
    message: message,
    code: code,
  )
}

/// The line, the grapheme column and the text of the line of a byte, from
/// the first line and the lines after it. A byte past the end is on the
/// last line.
fn find_byte_position(
  first: String,
  rest rest: List(String),
  byte byte: Int,
  line line: Int,
) -> #(Int, Int, String) {
  let line_bytes = byte.get_utf8_byte_count(first)
  case is_in_line(byte, line_bytes:, rest:) {
    True -> #(
      line,
      get_prefix_grapheme_count(first, byte) + 1,
      trim_carriage_return(first),
    )
    False ->
      find_byte_position(
        get_first_line(rest),
        rest: drop(rest, 1),
        byte: byte - line_bytes - 1,
        line: line + 1,
      )
  }
}

fn get_first_line(lines: List(String)) -> String {
  lines |> list.first |> unwrap("")
}

fn trim_carriage_return(text: String) -> String {
  case ends_with(text, "\r") {
    True -> drop_end(text, 1)
    False -> text
  }
}

/// A rule runs unless its severity is `Off`. A rule that is off stays a
/// valid name for a nolint comment, whose directive is then inert.
fn is_on(rule: Rule) -> Bool {
  rule.severity != severity.Off
}

/// Runs the check of one rule, and times it. A check of modules runs once
/// for each batch of files: all files in one call for a rule with the input
/// `AllFiles`, and one checked file in each call for `EachFile`. `all` is
/// empty when the package could not be read whole, and then no `AllFiles`
/// check runs. A check of texts runs once, with each text that it reports
/// in, and not at all when there is none. A check of types runs as a check
/// of modules, and not at all when the run has no types.
fn run_check(
  rule rule: Rule,
  all all: List(File),
  checked checked: List(#(File, List(Rule))),
  texts texts: #(List(#(TextFile, List(Rule))), List(String)),
  types types: Option(PublicTypes),
) -> CheckRun {
  let start = get_microseconds()
  let #(files, findings) = run_find(rule:, all:, checked:, texts:, types:)
  let microseconds = get_microseconds() - start
  CheckRun(
    work: RuleRun(name: rule.name, files:, microseconds:),
    findings: list.map(findings, RuleFinding(rule: rule.name, finding: _)),
  )
}

/// The count of files that the check of the rule read, and its findings. A
/// rule of messages reads no file here: its messages come from Git.
fn run_find(
  rule rule: Rule,
  all all: List(File),
  checked checked: List(#(File, List(Rule))),
  texts texts: #(List(#(TextFile, List(Rule))), List(String)),
  types types: Option(PublicTypes),
) -> #(Int, List(Finding)) {
  case rule.check, types {
    OnModules(find:), _ ->
      run_find_on_modules(get_check_batches(rule, all, checked), find:, rule:)
    OnTypes(find:), Some(types) ->
      run_find_on_types(
        get_check_batches(rule, all, checked),
        find:,
        rule:,
        types:,
      )
    OnModulesAndTexts(find:, paths:), _ ->
      run_find_on_modules_and_texts(
        get_check_batches(rule, all, checked),
        texts: Texts(
          files: filter_map(texts.0, get_named_text(_, paths)),
          paths: texts.1,
        ),
        find:,
        rule:,
      )
    OnTexts(find:, ..), _ ->
      run_find_on_texts(
        filter_map(texts.0, get_text_for(_, rule)),
        find:,
        rule:,
        paths: texts.1,
      )
    OnTypes(..), None
    | OnMessages(..), _
    | OnRepository(..), _
    | ByReader(..), _
    -> #(0, [])
  }
}

/// A check of types counts only the files that are in the public API, so a
/// rule that covers only tests or hidden modules looks at nothing.
fn run_find_on_types(
  batches: List(List(File)),
  find find: fn(Files, PublicTypes, Settings) -> List(Finding),
  rule rule: Rule,
  types types: PublicTypes,
) -> #(Int, List(Finding)) {
  #(
    batches |> flatten |> filter(is_public_file(_, types)) |> list.length,
    flat_map(batches, run_find_on_typed_files(
      _,
      find:,
      types:,
      settings: rule.settings,
    )),
  )
}

fn is_public_file(file: File, types: PublicTypes) -> Bool {
  file.snapshot.kind == Source && has_module(types, file.snapshot.name)
}

fn run_find_on_typed_files(
  files: List(File),
  find find: fn(Files, PublicTypes, Settings) -> List(Finding),
  types types: PublicTypes,
  settings settings: Settings,
) -> List(Finding) {
  find(Files(files), types, settings)
}

fn run_find_on_modules(
  batches: List(List(File)),
  find find: fn(Files, Settings) -> List(Finding),
  rule rule: Rule,
) -> #(Int, List(Finding)) {
  #(
    fold(batches, 0, add_batch_size),
    flat_map(batches, run_find_on_files(_, find, rule.settings)),
  )
}

/// A check of modules and texts gets all modules in one call, as the input
/// `AllFiles` does, with the texts.
fn run_find_on_modules_and_texts(
  batches: List(List(File)),
  texts texts: Texts,
  find find: fn(Files, Texts, Settings) -> List(Finding),
  rule rule: Rule,
) -> #(Int, List(Finding)) {
  #(
    fold(batches, 0, add_batch_size),
    flat_map(batches, run_find_on_files_and_texts(_, texts:, find:, rule:)),
  )
}

fn run_find_on_files_and_texts(
  files: List(File),
  texts texts: Texts,
  find find: fn(Files, Texts, Settings) -> List(Finding),
  rule rule: Rule,
) -> List(Finding) {
  find(Files(files), texts, rule.settings)
}

/// A text that one of the paths names. The include, the exclude and the
/// exceptions of the rule are about modules, so they do not leave a text
/// out.
fn get_named_text(
  text: #(TextFile, List(Rule)),
  paths: List(String),
) -> Result(TextFile, Nil) {
  case any(paths, glob.is_match(_, { text.0 }.path)) {
    True -> Ok(text.0)
    False -> Error(Nil)
  }
}

/// A check of texts runs when it reports in one of its texts, and a check
/// with no path runs on each run, because it reads only the paths.
fn run_find_on_texts(
  texts: List(TextFile),
  find find: fn(Texts, Settings) -> List(Finding),
  rule rule: Rule,
  paths paths: List(String),
) -> #(Int, List(Finding)) {
  case texts, get_text_paths(rule) {
    [], [_, ..] -> #(0, [])
    _, _ -> {
      let findings = find(Texts(files: texts, paths:), rule.settings)
      #(count_named_files(texts, findings), findings)
    }
  }
}

/// The texts that the check read, and each file that it named that does
/// not exist, such as a file that must be there.
fn count_named_files(texts: List(TextFile), findings: List(Finding)) -> Int {
  let read = list.map(texts, get_text_path)
  findings
  |> filter(is_missing_file_finding(_, read))
  |> list.map(get_plain_finding_path)
  |> unique
  |> list.length
  |> add(list.length(texts))
}

fn is_missing_file_finding(finding: Finding, read: List(String)) -> Bool {
  finding.place == AtFile && !list.contains(read, finding.path)
}

fn get_plain_finding_path(finding: Finding) -> String {
  finding.path
}

/// The outcome of each path that a finding about a whole file names, when
/// the run has no file there: a file that does not exist. Its report has
/// the problems and no source.
fn create_missing_outcomes(
  findings: List(RuleFinding),
  files files: List(PackageFile),
  rules rules: List(Rule),
) -> List(FileOutcome) {
  let known = list.map(files, get_report_path)
  let missing = filter(findings, is_missing_finding(_, known))
  missing
  |> list.map(get_finding_path)
  |> unique
  |> list.map(create_missing_outcome(_, findings: missing, rules:))
}

fn is_missing_finding(rule_finding: RuleFinding, known: List(String)) -> Bool {
  rule_finding.finding.place == AtFile
  && !list.contains(known, rule_finding.finding.path)
}

fn create_missing_outcome(
  path: String,
  findings findings: List(RuleFinding),
  rules rules: List(Rule),
) -> FileOutcome {
  FileOutcome(
    read_path: path,
    report: get_problems(rules:, path:, source: "", rule_findings: findings)
      |> result.map(create_missing_report),
  )
}

fn create_missing_report(problems: List(Problem)) -> LintReport {
  LintReport(source: "", problems:, exceptions: [], fixes: [])
}

/// Whether the byte is in this line: it is not past its end, or no line
/// comes after it.
fn is_in_line(
  byte: Int,
  line_bytes line_bytes: Int,
  rest rest: List(String),
) -> Bool {
  byte <= line_bytes || rest == []
}

fn get_text_for(
  text: #(TextFile, List(Rule)),
  rule: Rule,
) -> Result(TextFile, Nil) {
  case is_text_of_rule(text, rule) {
    True -> Ok(text.0)
    False -> Error(Nil)
  }
}

/// Whether the rule runs on the text file, and reads its path.
fn is_text_of_rule(text: #(TextFile, List(Rule)), rule: Rule) -> Bool {
  any(text.1, has_rule_name(_, rule.name))
  && any(get_text_paths(rule), glob.is_match(_, { text.0 }.path))
}

/// The files that each call of the check gets: all files in one call for
/// `AllFiles`, one checked file in each call for `EachFile`.
fn get_check_batches(
  rule rule: Rule,
  all all: List(File),
  checked checked: List(#(File, List(Rule))),
) -> List(List(File)) {
  case rule.input, all {
    AllFiles, [] -> []
    AllFiles, _ -> [all]
    EachFile, _ ->
      checked
      |> filter(is_run_on(_, rule))
      |> list.map(get_checked_batch)
  }
}

fn get_checked_batch(checked: #(File, List(Rule))) -> List(File) {
  [checked.0]
}

fn add_batch_size(total: Int, batch: List(File)) -> Int {
  total + list.length(batch)
}

fn get_check_findings(check: CheckRun) -> List(RuleFinding) {
  check.findings
}

fn get_check_work(check: CheckRun) -> RuleRun {
  check.work
}

fn is_run_on(checked: #(File, List(Rule)), rule: Rule) -> Bool {
  any(checked.1, has_rule_name(_, rule.name))
}

fn run_find_on_files(
  files files: List(File),
  find find: fn(Files, Settings) -> List(Finding),
  settings settings: Settings,
) -> List(Finding) {
  find(Files(files), settings)
}

/// The problems of the rules in one file, rule by rule in the order of
/// the rules. A finding at a place outside the file is an error.
fn get_problems(
  rules rules: List(Rule),
  path path: String,
  source source: String,
  rule_findings rule_findings: List(RuleFinding),
) -> Result(List(Problem), DreamError(QualityError)) {
  let lines = split(source, "\n")
  rules
  |> flat_map(get_rule_findings(_, path, rule_findings))
  |> try_map(create_problem(_, in: #(path, source), lines:))
}

fn get_rule_findings(
  rule rule: Rule,
  path path: String,
  rule_findings rule_findings: List(RuleFinding),
) -> List(#(Rule, Finding)) {
  rule_findings
  |> filter(is_finding_of(_, rule.name, path))
  |> list.map(create_rule_pair(_, rule))
}

fn is_finding_of(
  rule_finding rule_finding: RuleFinding,
  rule rule: String,
  path path: String,
) -> Bool {
  rule_finding.rule == rule && rule_finding.finding.path == path
}

fn create_rule_pair(rule_finding: RuleFinding, rule: Rule) -> #(Rule, Finding) {
  #(rule, rule_finding.finding)
}

fn create_problem(
  found: #(Rule, Finding),
  in file: #(String, String),
  lines lines: List(String),
) -> Result(Problem, DreamError(QualityError)) {
  let #(rule, finding) = found
  let #(path, source) = file
  case get_place_span(finding.place, source) {
    Ok(span) -> Ok(create_finding_problem(found, path:, span:, lines:))
    Error(place) ->
      Error(
        quality_error_to_dream_error(PlaceOutsideFile(
          path:,
          rule: rule.name,
          place:,
        )),
      )
  }
}

/// The problem of a finding at its span. A finding about the whole file
/// has the line 0 and the column 0, and no code.
fn create_finding_problem(
  found: #(Rule, Finding),
  path path: String,
  span span: Span,
  lines lines: List(String),
) -> Problem {
  let #(rule, finding) = found
  case finding.place {
    AtFile ->
      Problem(
        suggestion: None,
        part: None,
        path:,
        rule: rule.name,
        severity: rule.severity,
        span:,
        line: 0,
        column: 0,
        message: finding.message,
        code: "",
      )
    _ ->
      create_located_problem(
        lines,
        path: path,
        rule: rule.name,
        severity: rule.severity,
        span: span,
        message: finding.message,
      )
  }
}

/// The bytes of a place, when the place is in the source. The whole file
/// starts at its first byte.
fn get_place_span(place: Place, source: String) -> Result(Span, ReportedPlace) {
  case place {
    AtFile -> Ok(Span(start: 0, end: 0))
    AtSpan(span) -> validate_span(span, source)
    AtLine(line) ->
      get_line_span(lines: split(source, "\n"), line: line, start: 0)
      |> replace_error(ReportedLine(line))
  }
}

/// A span is a place in the source when it is in order, ends inside the
/// source, and starts and ends at the first byte of a UTF-8 character.
fn validate_span(span: Span, source: String) -> Result(Span, ReportedPlace) {
  let bits = from_string(source)
  case is_in_source(span, bits) {
    True -> Ok(span)
    False -> Error(ReportedBytes(start: span.start, end: span.end))
  }
}

fn is_in_source(span: Span, bits: BitArray) -> Bool {
  is_ordered_span(span) && is_inside_bits(span, bits)
}

/// Whether the span ends inside the bits, and starts and ends at the start
/// of a character.
fn is_inside_bits(span: Span, bits: BitArray) -> Bool {
  span.end <= byte_size(bits) && is_on_characters(span, bits)
}

fn is_on_characters(span: Span, bits: BitArray) -> Bool {
  is_character_start(bits, span.start) && is_character_start(bits, span.end)
}

/// Whether the byte `at` starts a UTF-8 character, or is the end of the
/// source. A byte of the form 10xxxxxx continues a character.
fn is_character_start(bits: BitArray, at: Int) -> Bool {
  case bits {
    <<_:bytes-size(at), first:int, _:bits>> ->
      bitwise_and(first, 0b1100_0000) != 0b1000_0000
    _ -> at == byte_size(bits)
  }
}

fn is_ordered_span(span: Span) -> Bool {
  0 <= span.start && span.start <= span.end
}

fn get_line_span(
  lines lines: List(String),
  line line: Int,
  start start: Int,
) -> Result(Span, Nil) {
  case lines, line {
    [first, ..], 1 ->
      Ok(Span(start: start, end: start + byte.get_utf8_byte_count(first)))
    [first, ..rest], _ if line > 1 ->
      get_line_span(
        lines: rest,
        line: line - 1,
        start: start + byte.get_utf8_byte_count(first) + 1,
      )
    _, _ -> Error(Nil)
  }
}

/// `line_start` is the byte where the current line starts.
fn get_position_in_lines(
  lines lines: List(String),
  byte byte: Int,
  line line: Int,
  line_start line_start: Int,
) -> #(Int, Int) {
  case lines {
    [] -> #(line, byte - line_start + 1)
    [first, ..rest] -> get_position_in_line(first, rest, byte, line, line_start)
  }
}

fn get_position_in_line(
  first first: String,
  rest rest: List(String),
  byte byte: Int,
  line line: Int,
  line_start line_start: Int,
) -> #(Int, Int) {
  // Line boundaries and the line prefix are found by bytes. The column
  // counts graphemes in the prefix, the product decision of the position
  // contract.
  let line_bytes = byte.get_utf8_byte_count(first)
  case byte <= line_start + line_bytes {
    True -> #(line, get_prefix_grapheme_count(first, byte - line_start) + 1)
    False ->
      get_position_in_lines(rest, byte, line + 1, line_start + line_bytes + 1)
  }
}

fn get_prefix_grapheme_count(line: String, prefix_bytes: Int) -> Int {
  string.length(byte.get_utf8_slice(line, 0, prefix_bytes))
}

fn source_to_package_file(file: SourceFile) -> PackageFile {
  case is_module_path(file.path) {
    True ->
      CheckedFile(
        read_path: file.path,
        report_path: file.path,
        skipped_rules: file.skipped_rules,
      )
    False ->
      CheckedText(
        read_path: file.path,
        report_path: file.path,
        skipped_rules: file.skipped_rules,
      )
  }
}

fn is_module_path(path: String) -> Bool {
  ends_with(path, ".gleam")
}

fn parse_source_file(
  file: SourceFile,
) -> Result(Loaded, DreamError(QualityError)) {
  case is_module_path(file.path) {
    True -> {
      use ast <- try(parse_file(file.path, file.source))
      Ok(
        LoadedModule(create_snapshot(
          path: file.path,
          source: file.source,
          ast: ast,
        )),
      )
    }
    False ->
      Ok(LoadedText(
        path: file.path,
        source: file.source,
        skipped_rules: file.skipped_rules,
      ))
  }
}

/// A file that the run opens: each file but a `ListedFile`.
fn is_read_file(file: PackageFile) -> Bool {
  case file {
    ListedFile(..) -> False
    _ -> True
  }
}

/// The paths of all files of the package, each one time, in order.
fn get_package_paths(files: List(PackageFile)) -> List(String) {
  files
  |> list.map(get_report_path)
  |> unique
  |> sort(compare)
}

fn get_report_path(file: PackageFile) -> String {
  file.report_path
}

fn run_loaded_files(
  files: List(PackageFile),
  loaded loaded: List(Result(Loaded, DreamError(QualityError))),
  rules rules: List(Rule),
  paths paths: List(String),
  types types: Option(PublicTypes),
) -> PackageOutcome {
  let modules = filter_map(loaded, get_loaded_module)
  let all = case list.all(loaded, is_text_or_parsed) {
    True -> list.map(modules, File)
    False -> []
  }
  let running = filter(rules, is_on)
  let checked = get_checked_files(files, loaded, running)
  let texts = get_checked_texts(loaded, running)
  let checks =
    list.map(running, run_check(
      rule: _,
      all:,
      checked:,
      texts: #(texts, paths),
      types:,
    ))
  let findings = flat_map(checks, get_check_findings)
  PackageOutcome(
    files: append(
      create_file_outcomes(
        files,
        loaded,
        running,
        group_by_path(findings),
        get_known_names(rules),
      ),
      create_missing_outcomes(findings, files:, rules: running),
    ),
    rules: list.map(checks, get_check_work),
  )
}

fn get_loaded_module(
  loaded: Result(Loaded, DreamError(QualityError)),
) -> Result(ModuleSnapshot, Nil) {
  case loaded {
    Ok(LoadedModule(snapshot)) -> Ok(snapshot)
    _ -> Error(Nil)
  }
}

/// A file that the rules of the input `AllFiles` do not miss: a module that
/// parsed, or a text. A text that the run cannot read does not stop them.
fn is_text_or_parsed(loaded: Result(Loaded, DreamError(QualityError))) -> Bool {
  case loaded {
    Ok(_) -> True
    Error(error) -> is_text_error(error)
  }
}

fn is_text_error(error: DreamError(QualityError)) -> Bool {
  case get_cause(error) {
    FileUnreadable(path:, ..) -> !is_module_path(path)
    _ -> False
  }
}

fn get_checked_files(
  files files: List(PackageFile),
  loaded loaded: List(Result(Loaded, DreamError(QualityError))),
  rules rules: List(Rule),
) -> List(#(File, List(Rule))) {
  case files, loaded {
    [CheckedFile(skipped_rules:, ..), ..files_rest],
      [Ok(LoadedModule(snapshot)), ..rest]
    -> [
      #(File(snapshot), filter(rules, is_unskipped(_, skipped_rules))),
      ..get_checked_files(files_rest, rest, rules)
    ]
    [_, ..files_rest], [_, ..rest] -> get_checked_files(files_rest, rest, rules)
    _, _ -> []
  }
}

/// Each text that the run read, with the rules that report in it.
fn get_checked_texts(
  loaded loaded: List(Result(Loaded, DreamError(QualityError))),
  rules rules: List(Rule),
) -> List(#(TextFile, List(Rule))) {
  case loaded {
    [Ok(LoadedText(path:, source:, skipped_rules:)), ..rest] -> [
      #(
        TextFile(path:, text: source),
        filter(rules, is_unskipped(_, skipped_rules)),
      ),
      ..get_checked_texts(rest, rules)
    ]
    [_, ..rest] -> get_checked_texts(rest, rules)
    [] -> []
  }
}

fn get_known_names(rules: List(Rule)) -> List(String) {
  get_rule_names(rules)
}

fn load_package_file(
  file: PackageFile,
) -> Result(Loaded, DreamError(QualityError)) {
  case file {
    CheckedText(read_path:, report_path:, skipped_rules:) -> {
      use source <- result.map(load_source(read_path))
      LoadedText(path: report_path, source:, skipped_rules:)
    }
    _ ->
      load_module(file.read_path, file.report_path)
      |> result.map(LoadedModule)
  }
}

fn load_module(
  read_path: String,
  report_path: String,
) -> Result(ModuleSnapshot, DreamError(QualityError)) {
  use source <- try(load_source(read_path))
  use ast <- try(parse_file(read_path, source))
  Ok(create_snapshot(path: report_path, source: source, ast: ast))
}

fn create_snapshot(
  path path: String,
  source source: String,
  ast ast: Module,
) -> ModuleSnapshot {
  ModuleSnapshot(
    path: path,
    name: path_to_module_name(path),
    kind: path_to_module_kind(path),
    source: source,
    ast: ast,
  )
}

fn is_unskipped(rule: Rule, skipped_rules: List(Rule)) -> Bool {
  !any(skipped_rules, has_rule_name(_, rule.name))
}

fn has_rule_name(rule: Rule, name: String) -> Bool {
  rule.name == name
}

/// The findings of each path, in the order of the findings. Each file
/// then reads only its own findings.
fn group_by_path(
  rule_findings: List(RuleFinding),
) -> Dict(String, List(RuleFinding)) {
  rule_findings
  |> reverse
  |> group(get_finding_path)
}

fn get_finding_path(rule_finding: RuleFinding) -> String {
  rule_finding.finding.path
}

fn get_path_findings(run: FileRun, path path: String) -> List(RuleFinding) {
  get(run.rule_findings, path) |> unwrap([])
}

fn create_file_outcomes(
  files files: List(PackageFile),
  loaded loaded: List(Result(Loaded, DreamError(QualityError))),
  rules rules: List(Rule),
  rule_findings rule_findings: Dict(String, List(RuleFinding)),
  known_names known_names: List(String),
) -> List(FileOutcome) {
  case files, loaded {
    [file, ..files_rest], [module, ..loaded_rest] -> [
      FileOutcome(
        read_path: file.read_path,
        report: try(module, create_file_report(
          _,
          file,
          FileRun(rules:, rule_findings:, known_names:),
        )),
      ),
      ..create_file_outcomes(
        files_rest,
        loaded_rest,
        rules,
        rule_findings,
        known_names,
      )
    ]
    _, _ -> []
  }
}

fn create_file_report(
  loaded loaded: Loaded,
  file file: PackageFile,
  run run: FileRun,
) -> Result(LintReport, DreamError(QualityError)) {
  case file, loaded {
    CheckedFile(skipped_rules:, ..), LoadedModule(snapshot) ->
      create_lint_report(
        snapshot,
        filter(run.rules, is_module_rule_for(_, skipped_rules)),
        get_path_findings(run, path: snapshot.path),
        run.known_names,
      )
    _, LoadedText(path:, source:, skipped_rules:) ->
      create_text_report(run, path:, source:, skipped_rules:)
    _, LoadedModule(snapshot) ->
      Ok(
        LintReport(
          source: snapshot.source,
          problems: [],
          exceptions: [],
          fixes: [],
        ),
      )
  }
}

/// The report of a text file: the problems of the text rules that run on
/// it.
fn create_text_report(
  run: FileRun,
  path path: String,
  source source: String,
  skipped_rules skipped_rules: List(Rule),
) -> Result(LintReport, DreamError(QualityError)) {
  let rules = filter(run.rules, is_text_rule_for(_, skipped_rules, path:))
  let rule_findings = get_path_findings(run, path:)
  use problems <- result.map(get_problems(
    rules:,
    path:,
    source:,
    rule_findings:,
  ))
  let covered =
    run_text_exceptions(
      source:,
      path:,
      problems:,
      ran_rules: append(
        rules,
        filter(run.rules, is_exception_rule_for(_, skipped_rules)),
      ),
      known_names: run.known_names,
    )
  LintReport(
    source:,
    problems: covered.problems,
    exceptions: covered.exceptions,
    fixes: covered.problems
      |> flat_map(get_problem_fixes(_, rule_findings))
      |> unique,
  )
}

/// A rule about exceptions reports the wrong comments of a text too.
fn is_exception_rule_for(rule: Rule, skipped_rules: List(Rule)) -> Bool {
  list.contains(exception_rules.names, rule.name)
  && is_unskipped(rule, skipped_rules)
}

fn is_module_rule_for(rule: Rule, skipped_rules: List(Rule)) -> Bool {
  !is_text_rule(rule) && is_unskipped(rule, skipped_rules)
}

fn is_text_rule_for(
  rule: Rule,
  skipped_rules: List(Rule),
  path path: String,
) -> Bool {
  is_text_reporter(rule, path) && is_unskipped(rule, skipped_rules)
}

/// A rule that reports in the text: a check of texts, or a check of modules
/// and texts whose paths name it.
fn is_text_reporter(rule: Rule, path: String) -> Bool {
  is_text_rule(rule) || is_named_text_of(rule, path)
}

fn is_named_text_of(rule: Rule, path: String) -> Bool {
  case rule.check {
    OnModulesAndTexts(paths:, ..) -> any(paths, glob.is_match(_, path))
    OnTexts(..)
    | OnModules(..)
    | OnTypes(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> False
  }
}

fn is_text_rule(rule: Rule) -> Bool {
  case rule.check {
    OnTexts(..) -> True
    OnModules(..)
    | OnModulesAndTexts(..)
    | OnTypes(..)
    | OnMessages(..)
    | OnRepository(..)
    | ByReader(..) -> False
  }
}

fn create_lint_report(
  snapshot snapshot: ModuleSnapshot,
  rules rules: List(Rule),
  rule_findings rule_findings: List(RuleFinding),
  known_names known_names: List(String),
) -> Result(LintReport, DreamError(QualityError)) {
  use problems <- result.map(get_problems(
    rules:,
    path: snapshot.path,
    source: snapshot.source,
    rule_findings:,
  ))
  let covered =
    run_exceptions(
      source: snapshot.source,
      ast: snapshot.ast,
      path: snapshot.path,
      problems: problems,
      ran_rules: rules,
      known_names: known_names,
    )
  LintReport(
    source: snapshot.source,
    problems: covered.problems,
    exceptions: covered.exceptions,
    fixes: covered.problems
      |> flat_map(get_problem_fixes(_, rule_findings))
      |> unique,
  )
}

/// The fixes of the findings of the rule of the problem at its span. Two
/// findings at one place with one message make two problems that are the
/// same, so the report keeps each fix of them once.
fn get_problem_fixes(
  problem: Problem,
  rule_findings: List(RuleFinding),
) -> List(ProblemFix) {
  rule_findings
  |> filter(is_finding_of_problem(_, problem))
  |> flat_map(get_finding_fixes)
  |> list.map(ProblemFix(problem:, fix: _))
}

fn is_finding_of_problem(rule_finding: RuleFinding, problem: Problem) -> Bool {
  rule_finding.rule == problem.rule
  && is_at_problem(rule_finding.finding, problem)
}

/// A finding at a line or on a whole file has the place of its problem
/// by the line, as `create_located_problem` gives it.
fn is_at_problem(finding: Finding, problem: Problem) -> Bool {
  is_at_place(finding.place, problem) && finding.message == problem.message
}

fn is_at_place(place: Place, problem: Problem) -> Bool {
  case place {
    AtSpan(span) -> span == problem.span
    AtLine(line) -> line == problem.line
    AtFile -> problem.line == 0
  }
}

fn get_finding_fixes(rule_finding: RuleFinding) -> List(Fix) {
  rule_finding.finding.fixes
}

/// Apply the nolint exceptions to the problems from one file. `nolint:`
/// covers one line, `nolint-definition:` the function, type or constant
/// after it, and `nolint-file:` the whole file. An exception removes the
/// problems of its rule whose span starts on a line that it covers, and
/// keeps each of them as an exception with its reason. A rule that allows
/// no exception reports each comment for it, and the comment removes
/// nothing. An exception whose rule ran and found
/// nothing there is a problem of `Exceptions.Unused`. An exception for a
/// rule that did not run, turned off by the config or excluded for the
/// file, is inert: the rule was never invited, and nothing is reported. An
/// unknown rule, a missing reason and a repeated exception are problems
/// of `Exceptions.UnknownRule`, `Exceptions.NoReason` and
/// `Exceptions.Repeated`.
///
/// Each directive holds the word `nolint`. A source without it has no
/// directive, so the run skips the lexer for that file.
fn run_exceptions(
  source source: String,
  ast ast: Module,
  path path: String,
  problems problems: List(Problem),
  ran_rules ran_rules: List(Rule),
  known_names known_names: List(String),
) -> Applied {
  case string.contains(source, "nolint") {
    False -> Applied(problems: problems, exceptions: [])
    True ->
      apply_exceptions(
        parse_module_scan(
          source,
          ast:,
          known_names:,
          strict_names: get_rule_names(filter(ran_rules, is_forbidding)),
        ),
        source:,
        path:,
        problems:,
        ran_rules:,
      )
  }
}

fn parse_module_scan(
  source: String,
  ast ast: Module,
  known_names known_names: List(String),
  strict_names strict_names: List(String),
) -> Scan {
  parse_exceptions(
    source,
    ScanFile(
      known_rules: known_names,
      strict_rules: strict_names,
      definitions: get_definition_lines(source, ast),
      line_count: list.length(split(source, "\n")),
      syntax: GleamComments,
    ),
  )
}

/// Apply the nolint exceptions to the problems from one text file, as
/// `run_exceptions` does for a module. Only Markdown and the files with
/// `#` comments have exceptions in the file.
fn run_text_exceptions(
  source source: String,
  path path: String,
  problems problems: List(Problem),
  ran_rules ran_rules: List(Rule),
  known_names known_names: List(String),
) -> Applied {
  case string.contains(source, "nolint") {
    False -> Applied(problems: problems, exceptions: [])
    True ->
      apply_exceptions(
        parse_text_exceptions(
          source,
          path:,
          known_rules: known_names,
          strict_rules: get_rule_names(filter(ran_rules, is_forbidding)),
        ),
        source:,
        path:,
        problems:,
        ran_rules:,
      )
  }
}

fn apply_exceptions(
  scan: Scan,
  source source: String,
  path path: String,
  problems problems: List(Problem),
  ran_rules ran_rules: List(Rule),
) -> Applied {
  let ran_names = get_rule_names(ran_rules)
  let forbidding_names = get_rule_names(filter(ran_rules, is_forbidding))
  let lines = split(source, "\n")
  let #(forbidden, allowed) =
    partition(scan.exceptions, is_forbidden(_, forbidding_names))
  let #(covered, surviving) = partition(problems, is_covered(_, allowed))
  let unused = filter(allowed, is_unused(_, problems, ran_names))
  Applied(
    problems: flatten([
      surviving,
      filter_map(unused, create_unused_exception_problem(
        _,
        lines:,
        path:,
        rules: ran_rules,
      )),
      filter_map(scan.problems, create_comment_problem(
        _,
        lines:,
        path:,
        rules: ran_rules,
      )),
      filter_map(forbidden, create_forbidden_problem(
        _,
        lines:,
        path:,
        rules: ran_rules,
      )),
    ]),
    exceptions: list.map(covered, create_exception(_, allowed)),
  )
}

/// The exception of a covered problem, with the reason of the first
/// comment that covers it.
fn create_exception(
  problem problem: Problem,
  exceptions exceptions: List(ExceptionComment),
) -> Exception {
  let reason =
    list.find(exceptions, is_match(problem, _))
    |> result.map(get_reason)
    |> unwrap("")
  Exception(problem: problem, reason: reason)
}

fn get_reason(exception: ExceptionComment) -> String {
  exception.reason
}

fn get_rule_names(rules: List(Rule)) -> List(String) {
  case rules {
    [] -> []
    [rule, ..rest] -> [rule.name, ..get_rule_names(rest)]
  }
}

fn is_covered(
  problem problem: Problem,
  exceptions exceptions: List(ExceptionComment),
) -> Bool {
  any(exceptions, is_match(problem, _))
}

/// An exception is unused when its rule ran and no problem of that rule
/// starts on the line that it covers.
fn is_unused(
  exception exception: ExceptionComment,
  problems problems: List(Problem),
  ran_names ran_names: List(String),
) -> Bool {
  list.contains(ran_names, exception.rule)
  && !any(problems, is_match(_, exception))
}

/// An exception matches a problem when the rule is the same and the
/// problem starts on a line that the exception covers. A file exception
/// also covers a problem about the whole file, at line 0.
fn is_match(
  problem problem: Problem,
  exception exception: ExceptionComment,
) -> Bool {
  problem.rule == exception.rule && is_line_covered(problem.line, exception)
}

fn is_line_covered(line: Int, exception: ExceptionComment) -> Bool {
  case exception.level {
    OneFile -> True
    _ -> exception.first_line <= line && line <= exception.last_line
  }
}

/// The lines of each top-level definition of the module. Functions, types
/// and constants can have a definition exception, and imports cannot.
fn get_definition_lines(source: String, ast: Module) -> List(DefinitionLines) {
  flatten([
    list.map(ast.functions, get_function_lines(_, source)),
    list.map(ast.custom_types, get_custom_type_lines(_, source)),
    list.map(ast.type_aliases, get_type_alias_lines(_, source)),
    list.map(ast.constants, get_constant_lines(_, source)),
    list.map(ast.imports, get_import_lines(_, source)),
  ])
}

fn get_function_lines(
  definition: Definition(Function),
  source: String,
) -> DefinitionLines {
  create_definition_lines(source, definition.definition.location, True)
}

fn get_custom_type_lines(
  definition: Definition(CustomType),
  source: String,
) -> DefinitionLines {
  create_definition_lines(source, definition.definition.location, True)
}

fn get_type_alias_lines(
  definition: Definition(TypeAlias),
  source: String,
) -> DefinitionLines {
  create_definition_lines(source, definition.definition.location, True)
}

fn get_constant_lines(
  definition: Definition(Constant),
  source: String,
) -> DefinitionLines {
  create_definition_lines(source, definition.definition.location, True)
}

fn get_import_lines(
  definition: Definition(Import),
  source: String,
) -> DefinitionLines {
  create_definition_lines(source, definition.definition.location, False)
}

/// The first and the last line of a span. The end of a span is the byte
/// after it, so the last line holds the byte before the end.
fn create_definition_lines(
  source: String,
  span span: Span,
  coverable coverable: Bool,
) -> DefinitionLines {
  let #(first_line, _) = byte_to_position(source, span.start)
  let #(last_line, _) = byte_to_position(source, max(span.start, span.end - 1))
  DefinitionLines(first_line:, last_line:, coverable:)
}

/// A problem of `Exceptions.Unused`, when that rule runs on the file.
fn create_unused_exception_problem(
  exception: ExceptionComment,
  lines lines: List(String),
  path path: String,
  rules rules: List(Rule),
) -> Result(Problem, Nil) {
  use rule <- result.map(
    list.find(rules, has_rule_name(_, exception_rules.unused)),
  )
  create_located_problem(
    lines,
    path: path,
    rule: rule.name,
    severity: rule.severity,
    span: Span(start: exception.byte, end: exception.byte),
    message: "this exception covers no problem of "
      <> exception.rule
      <> get_lines_text(exception)
      <> ": remove it",
  )
}

/// A rule that allows no exception, with `set_exceptions_allowed(False)`.
fn is_forbidding(rule: Rule) -> Bool {
  !rule.exceptions_allowed
}

fn is_forbidden(exception: ExceptionComment, names: List(String)) -> Bool {
  list.contains(names, exception.rule)
}

/// A problem of the rule itself, for an exception that the rule does not
/// allow. The rule ran, because only the names of the rules that ran are
/// on the list.
fn create_forbidden_problem(
  exception: ExceptionComment,
  lines lines: List(String),
  path path: String,
  rules rules: List(Rule),
) -> Result(Problem, Nil) {
  use rule <- result.map(list.find(rules, has_rule_name(_, exception.rule)))
  create_located_problem(
    lines,
    path: path,
    rule: rule.name,
    severity: rule.severity,
    span: Span(start: exception.byte, end: exception.byte),
    message: rule.name
      <> " allows no exception in these standards, so this comment hides nothing: remove it, and change the code",
  )
}

/// A problem of a `nolint` comment, when the rule of its kind runs on the
/// file.
fn create_comment_problem(
  problem: CommentProblem,
  lines lines: List(String),
  path path: String,
  rules rules: List(Rule),
) -> Result(Problem, Nil) {
  let name = get_problem_rule(problem.kind)
  use rule <- result.map(list.find(rules, has_rule_name(_, name)))
  create_located_problem(
    lines,
    path: path,
    rule: rule.name,
    severity: rule.severity,
    span: Span(start: problem.byte, end: problem.byte),
    message: problem.message,
  )
}

/// The lines of an exception in a message: one line, or the first and the
/// last.
fn get_lines_text(exception: ExceptionComment) -> String {
  case exception.level {
    OneLine -> " on line " <> to_string(exception.first_line)
    _ ->
      " on lines "
      <> to_string(exception.first_line)
      <> " to "
      <> to_string(exception.last_line)
  }
}

fn get_problem_rule(kind: CommentProblemKind) -> String {
  case kind {
    UnknownRule -> unknown_rule
    NoReason -> no_reason
    Repeated -> repeated
    NoDefinition -> exception_rules.unused
  }
}

fn path_to_module_name(path: String) -> String {
  let segments = split(remove_gleam_extension(path), "/")
  case get_module_place(segments) {
    Ok(#(_kind, name)) -> join(name, "/")
    Error(Nil) -> join(segments, "/")
  }
}

fn path_to_module_kind(path: String) -> ModuleKind {
  case get_module_place(split(path, "/")) {
    Ok(#(kind, _name)) -> kind
    Error(Nil) -> Source
  }
}

fn remove_gleam_extension(path: String) -> String {
  case ends_with(path, ".gleam") {
    True -> byte.get_utf8_slice(path, 0, byte.get_utf8_byte_count(path) - 6)
    False -> path
  }
}

/// The first `src`, `test` or `dev` folder with a file under it: the kind
/// that it gives, and the segments of the path after it.
fn get_module_place(
  segments: List(String),
) -> Result(#(ModuleKind, List(String)), Nil) {
  case segments {
    [] | [_] -> Error(Nil)
    ["src", ..rest] -> Ok(#(Source, rest))
    ["test", ..rest] -> Ok(#(Test, rest))
    ["dev", ..rest] -> Ok(#(Dev, rest))
    [_, ..rest] -> get_module_place(rest)
  }
}

fn load_source(path: String) -> Result(String, DreamError(QualityError)) {
  case read(path) {
    Ok(source) -> Ok(source)
    Error(cause) ->
      Error(quality_error_to_dream_error(FileUnreadable(path:, cause:)))
  }
}

fn parse_file(
  path: String,
  source: String,
) -> Result(Module, DreamError(QualityError)) {
  case glance.module(source) {
    Ok(ast) -> Ok(ast)
    Error(cause) -> {
      let #(line, column) =
        byte_to_position(source, get_parse_error_byte(source, cause))
      Error(
        quality_error_to_dream_error(SourceUnparseable(
          path:,
          line:,
          column:,
          cause:,
        )),
      )
    }
  }
}

/// The byte where the parser stopped: the unexpected token, or the end of
/// the source.
fn get_parse_error_byte(source: String, error: glance.Error) -> Int {
  case error {
    UnexpectedToken(position:, ..) -> position.byte_offset
    UnexpectedEndOfInput -> byte.get_utf8_byte_count(source)
  }
}

/// The findings of one message, with the `Nolint:` lines of the message
/// applied. A rule of the exceptions reports the wrong lines.
fn run_rules_on_message(
  source: SourceMessage,
  rules rules: List(Rule),
  known_names known_names: List(String),
) -> List(Problem) {
  let text = get_message_text(source.message)
  let lines = split(text, "\n")
  let reading_rules =
    filter(rules, is_message_rule_of_kind(_, source.message.kind))
  let reading =
    filter_map(rules, get_message_check)
    |> filter(is_check_of_kind(_, source.message.kind))
  apply_exceptions(
    parse_comment_list(
      get_trailers(lines, line: 1, byte: 0),
      ScanFile(
        known_rules: known_names,
        strict_rules: get_rule_names(filter(reading_rules, is_forbidding)),
        definitions: [],
        line_count: list.length(lines),
        syntax: MessageTrailers,
      ),
    ),
    source: text,
    path: source.place,
    problems: flat_map(reading, find_message_problems(_, source:, lines:)),
    ran_rules: append(
      reading_rules,
      filter(rules, is_exception_rule_for(_, [])),
    ),
  ).problems
}

fn get_message_check(rule: Rule) -> Result(MessageCheck, Nil) {
  case rule.check {
    OnMessages(find:, ..) -> Ok(MessageCheck(rule:, find:))
    OnModules(..)
    | OnTypes(..)
    | OnTexts(..)
    | OnModulesAndTexts(..)
    | OnRepository(..)
    | ByReader(..) -> Error(Nil)
  }
}

fn is_message_rule_of_kind(rule: Rule, kind: MessageKind) -> Bool {
  list.contains(get_message_kinds(rule), kind)
}

fn is_check_of_kind(check: MessageCheck, kind: MessageKind) -> Bool {
  is_message_rule_of_kind(check.rule, kind)
}

fn find_message_problems(
  check: MessageCheck,
  source source: SourceMessage,
  lines lines: List(String),
) -> List(Problem) {
  check.find(source.message, check.rule.settings)
  |> list.map(create_message_problem(
    _,
    rule: check.rule,
    place: source.place,
    lines:,
  ))
}

/// A line outside the message names the title.
fn create_message_problem(
  finding: MessageFinding,
  rule rule: Rule,
  place place: String,
  lines lines: List(String),
) -> Problem {
  let line = case finding.line > list.length(lines) {
    True -> 1
    False -> max(finding.line, 1)
  }
  let byte = fold(take(lines, line - 1), 0, add_line_bytes)
  Problem(
    ..create_located_problem(
      lines,
      path: place,
      rule: rule.name,
      severity: rule.severity,
      span: Span(start: byte, end: byte),
      message: finding.message,
    ),
    suggestion: finding.suggestion,
    part: finding.part,
  )
}

fn add_line_bytes(total: Int, line: String) -> Int {
  total + byte.get_utf8_byte_count(line) + 1
}

/// The text of a message: the title, then an empty line and the body when
/// there is a body.
fn get_message_text(message: Message) -> String {
  case message.body, message.below_title {
    "", _ | _, NothingBelowTitle -> message.title
    body, TextBelowTitle -> message.title <> "\n" <> body
    body, EmptyLineBelowTitle -> message.title <> "\n\n" <> body
  }
}

/// Each line that starts with `Nolint:` is an exception for the whole
/// message.
fn get_trailers(
  lines: List(String),
  line line: Int,
  byte byte: Int,
) -> List(RawComment) {
  case lines {
    [] -> []
    [text, ..rest] ->
      get_trailers(rest, line: line + 1, byte: add_line_bytes(byte, text))
      |> add_trailer(text:, line:, byte:)
  }
}

fn add_trailer(
  trailers: List(RawComment),
  text text: String,
  line line: Int,
  byte byte: Int,
) -> List(RawComment) {
  case text {
    "Nolint:" <> body -> [
      RawComment(
        text: "nolint-file:" <> body,
        byte:,
        covered_line: line,
        part_line: 0,
      ),
      ..trailers
    ]
    _ -> trailers
  }
}

fn create_example_finding(finding: MessageFinding, path: String) -> Finding {
  Finding(
    path:,
    place: AtLine(finding.line),
    message: finding.message,
    fixes: [],
  )
}

fn set_rule_off(rule: Rule, is_off: fn(Rule) -> Bool) -> Rule {
  case is_off(rule) {
    True -> Rule(..rule, severity: severity.Off)
    False -> rule
  }
}

/// The setting that the rule holds under the name of `setting`, so that a
/// value set by the name keeps the kind and the choices of the rule. A
/// setting that the rule does not hold yet is its own declaration.
fn get_declared_setting(
  stored: List(SettingValue),
  setting: TextsSetting,
) -> TextsSetting {
  case find_map(stored, get_texts_declaration(_, setting.name)) {
    Ok(declared) -> declared
    Error(Nil) -> setting
  }
}

fn get_texts_declaration(
  value: SettingValue,
  name: String,
) -> Result(TextsSetting, Nil) {
  case value {
    TextsValue(setting:, ..) if setting.name == name -> Ok(setting)
    TextsValue(..) | IntValue(..) -> Error(Nil)
  }
}

/// A value of a setting of choices that is not exactly one choice.
fn get_choice_problem(
  value: SettingValue,
  rule: String,
) -> Result(RuleProblem, Nil) {
  case value {
    TextsValue(
      setting: TextsSetting(holds: ChoiceTexts(allowed:), name:, ..),
      value:,
    ) -> get_unknown_choice(value, rule:, setting: name, allowed:)
    TextsValue(..) | IntValue(..) -> Error(Nil)
  }
}

fn get_unknown_choice(
  value: List(String),
  rule rule: String,
  setting setting: String,
  allowed allowed: List(String),
) -> Result(RuleProblem, Nil) {
  case is_one_choice(value, allowed) {
    True -> Error(Nil)
    False -> Ok(SettingValueUnknown(rule:, setting:, value:, allowed:))
  }
}

fn is_one_choice(value: List(String), allowed: List(String)) -> Bool {
  case value {
    [text] -> list.contains(allowed, text)
    [] | [_, _, ..] -> False
  }
}

fn has_release_check(rule: Rule) -> Bool {
  is_some(rule.release_check)
}

fn apply_release_check(rule: Rule) -> Rule {
  Rule(..rule, check: option.unwrap(rule.release_check, rule.check))
}
