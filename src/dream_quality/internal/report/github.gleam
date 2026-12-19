//// The `github` reporter: the requests of a check run of the Checks API,
//// as one JSON array. A workflow sends the first with `POST` and each
//// other with `PATCH`, after it adds `head_sha` from the event. The tool
//// holds no token and names no address.
////
//// Each request has at most 50 annotations, the most that GitHub takes in
//// one request. Only the last request completes the check. Each request
//// has the same title and summary, because GitHub replaces them each time.
////
//// The summary lists each problem as text, so a reader sees all of them
//// when the page folds annotations. GitHub takes at most 65,535
//// characters, so a longer list stops and says how many it left out. Text
//// of the code is put in `<code>`, with each HTML character and each
//// Markdown character escaped, so a message cannot add a link, an
//// element or a mention of a person.
////
//// With `AllProblems`, the check also has the problems that do not fail
//// the branch, as notices, after the others. Each one says why it does
//// not fail.

import dream_quality.{type Problem, get_suggestion}
import dream_quality/internal/report/lines.{format_count, format_recorded}
import dream_quality/internal/report/numbers.{
  type NumberLine, get_no_comparison, get_number_lines,
}
import dream_quality/result.{
  type Diagnostic, type RunResult, AllProblems, NewProblems, get_diagnostics,
  get_exit_code, get_old_problems, get_package_folder, get_problems,
  get_recorded_problems, get_shown_problems,
}
import dream_quality/severity.{Warn}
import gleam/bit_array.{byte_size, from_string}
import gleam/int.{to_string}
import gleam/json.{type Json, array, int, object, preprocessed_array, string}
import gleam/list.{
  append, filter_map, flatten, fold, length, map, partition, reverse,
  sized_chunk,
}
import gleam/option.{type Option, None, Some}
import gleam/string.{concat, join, to_graphemes}

/// One annotation of the check: a place in a file and its message.
type Annotation {
  Annotation(
    path: String,
    line: Int,
    column: Option(Int),
    level: String,
    title: String,
    message: String,
  )
}

/// A problem that the check shows and that does not fail the branch, with
/// the reason.
type KeptProblem {
  KeptProblem(problem: Problem, reason: String)
}

/// What each request of the check has.
type Head {
  Head(title: String, summary: String, conclusion: String)
}

/// The list of problems in the summary, as far as it fits, and the number
/// that it left out.
type Fitted {
  Fitted(lines: List(String), bytes: Int, left_out: Int)
}

/// The name of the check on the page of the pull request.
const check_name = "Standards"

/// The most annotations in one request.
const annotations_per_request = 50

/// The most characters of a summary. The reporter counts bytes, which are
/// never fewer than characters.
const summary_limit = 65_535

/// Why a problem that the baseline holds does not fail the branch.
const recorded_reason = "The baseline holds it, so it does not fail this branch."

/// Why an old problem with no line in the baseline does not fail the
/// branch.
const old_reason =
  "It was there before this branch, with no line in the baseline, so it does not fail this branch."

/// The room that the summary keeps for the line that says how many
/// problems it left out.
const left_out_room = 300

/// The requests of the check run of `run`, as a JSON array.
pub fn format_github(run: RunResult) -> String {
  let annotations = get_annotations(run)
  let title = get_title(run)
  let summary = create_summary(run)
  let chunks = case sized_chunk(annotations, annotations_per_request) {
    [] -> [[]]
    chunks -> chunks
  }
  create_requests(
    chunks,
    Head(title:, summary:, conclusion: get_conclusion(run)),
    [],
  )
  |> preprocessed_array
  |> json.to_string
}

/// Each request of the chunks, the last one completed.
fn create_requests(
  chunks: List(List(Annotation)),
  head head: Head,
  requests requests: List(Json),
) -> List(Json) {
  case chunks {
    [] -> reverse(requests)
    [last] ->
      reverse([create_request(last, head:, completed: True), ..requests])
    [chunk, ..rest] ->
      create_requests(rest, head:, requests: [
        create_request(chunk, head:, completed: False),
        ..requests
      ])
  }
}

fn create_request(
  annotations: List(Annotation),
  head head: Head,
  completed completed: Bool,
) -> Json {
  let output =
    object([
      #("title", string(head.title)),
      #("summary", string(head.summary)),
      #("annotations", array(annotations, create_annotation_json)),
    ])
  case completed {
    True ->
      object([
        #("name", string(check_name)),
        #("status", string("completed")),
        #("conclusion", string(head.conclusion)),
        #("output", output),
      ])
    False ->
      object([
        #("name", string(check_name)),
        #("status", string("in_progress")),
        #("output", output),
      ])
  }
}

fn create_annotation_json(annotation: Annotation) -> Json {
  object(
    flatten([
      [
        #("path", string(annotation.path)),
        #("start_line", int(annotation.line)),
        #("end_line", int(annotation.line)),
      ],
      get_column_fields(annotation.column),
      [
        #("annotation_level", string(annotation.level)),
        #("title", string(annotation.title)),
        #("message", string(annotation.message)),
      ],
    ]),
  )
}

/// GitHub takes a column only with an end column on the same line.
fn get_column_fields(column: Option(Int)) -> List(#(String, Json)) {
  case column {
    Some(column) -> [
      #("start_column", int(column)),
      #("end_column", int(column)),
    ]
    None -> []
  }
}

fn get_conclusion(run: RunResult) -> String {
  case get_exit_code(run) {
    0 -> "success"
    _ -> "failure"
  }
}

/// The files that did not parse first, then the problems, then the
/// problems that do not fail the branch. A diagnostic with no file is only
/// in the summary.
fn get_annotations(run: RunResult) -> List(Annotation) {
  flatten([
    filter_map(get_diagnostics(run), create_diagnostic_annotation(
      _,
      folder: get_package_folder(run),
    )),
    map(get_problems(run), create_problem_annotation(
      _,
      folder: get_package_folder(run),
    )),
    map(get_kept_problems(run), create_kept_annotation(
      _,
      folder: get_package_folder(run),
    )),
  ])
}

/// With `AllProblems`, the problems that the baseline holds, then the old
/// problems with no line in the baseline. Else none.
fn get_kept_problems(run: RunResult) -> List(KeptProblem) {
  case get_shown_problems(run) {
    NewProblems -> []
    AllProblems ->
      append(
        map(get_recorded_problems(run), KeptProblem(_, reason: recorded_reason)),
        map(get_old_problems(run), KeptProblem(_, reason: old_reason)),
      )
  }
}

/// A notice: GitHub shows it at its line, and it does not fail the check.
fn create_kept_annotation(
  kept: KeptProblem,
  folder folder: String,
) -> Annotation {
  Annotation(
    ..create_problem_annotation(kept.problem, folder:),
    level: "notice",
    message: kept.problem.message <> " " <> kept.reason,
  )
}

fn create_diagnostic_annotation(
  diagnostic: Diagnostic,
  folder folder: String,
) -> Result(Annotation, Nil) {
  case diagnostic.path, diagnostic.place {
    "", _ -> Error(Nil)
    path, Some(place) ->
      Ok(Annotation(
        path: get_repository_path(path, folder:),
        line: place.line,
        column: Some(place.column),
        level: "failure",
        title: "The run stopped",
        message: diagnostic.message,
      ))
    path, None ->
      Ok(Annotation(
        path: get_repository_path(path, folder:),
        line: 1,
        column: None,
        level: "failure",
        title: "The run stopped",
        message: diagnostic.message,
      ))
  }
}

fn create_problem_annotation(
  problem: Problem,
  folder folder: String,
) -> Annotation {
  let #(line, column) = get_problem_place(problem)
  Annotation(
    path: get_repository_path(problem.path, folder:),
    line:,
    column:,
    level: get_level(problem),
    title: problem.rule,
    message: problem.message,
  )
}

/// A problem about a whole file has line 0. GitHub takes lines from 1, so
/// such a problem points at line 1 with no column.
fn get_problem_place(problem: Problem) -> #(Int, Option(Int)) {
  case problem.line {
    0 -> #(1, None)
    line -> #(line, Some(problem.column))
  }
}

fn get_level(problem: Problem) -> String {
  case problem.severity {
    Warn -> "warning"
    _ -> "failure"
  }
}

fn get_title(run: RunResult) -> String {
  case length(get_diagnostics(run)), length(get_problems(run)) {
    0, 0 -> "No problems"
    0, count -> format_count(count, singular: "problem", plural: "problems")
    stopped, _ ->
      "The run stopped with "
      <> format_count(stopped, singular: "diagnostic", plural: "diagnostics")
  }
}

/// The counts, then the diagnostics and the problems as a list, then the
/// numbers of the rules. The problems come before the numbers, so that a
/// reviewer reads them first.
fn create_summary(run: RunResult) -> String {
  let head =
    flatten([
      ["**" <> get_title(run) <> "**"],
      get_old_lines(run),
      get_recorded_lines(run),
    ])
    |> join("\n\n")
  let numbers = format_numbers(run)
  let items =
    flatten([
      map(get_diagnostics(run), format_diagnostic_item(
        _,
        folder: get_package_folder(run),
      )),
      map(get_problems(run), format_problem_item(
        _,
        folder: get_package_folder(run),
      )),
      map(get_kept_problems(run), format_kept_item(
        _,
        folder: get_package_folder(run),
      )),
    ])
  case items {
    [] -> head <> numbers
    _ ->
      head
      <> "\n\n"
      <> format_fitted_items(
        items,
        used: get_size(head) + 2 + get_size(numbers),
      )
      <> numbers
  }
}

fn get_old_lines(run: RunResult) -> List(String) {
  case length(get_old_problems(run)) {
    0 -> []
    count -> [
      "Before this branch: "
      <> format_count(count, singular: "problem", plural: "problems")
      <> " with no line in the baseline. They do not fail this branch.",
    ]
  }
}

/// The old problems that the baseline still holds, as the terminal counts
/// them.
fn get_recorded_lines(run: RunResult) -> List(String) {
  map(format_recorded(run), add_recorded_reason)
}

fn add_recorded_reason(line: String) -> String {
  line <> ". The baseline holds them, so they do not fail this branch."
}

/// The items that fit in the summary, and a line for the rest.
fn format_fitted_items(items: List(String), used used: Int) -> String {
  let fitted =
    fold(items, Fitted(lines: [], bytes: used, left_out: 0), add_item)
  let shown = join(reverse(fitted.lines), "\n")
  case fitted.left_out {
    0 -> shown
    count ->
      shown
      <> "\n\n"
      <> format_count(count, singular: "problem", plural: "problems")
      <> " more are not in this list, because a summary has at most 65,535 characters. The annotations of the check have all of them."
  }
}

fn add_item(fitted: Fitted, item: String) -> Fitted {
  let bytes = fitted.bytes + get_size(item) + 1
  case fitted.left_out, bytes > summary_limit - left_out_room {
    0, False -> Fitted(..fitted, lines: [item, ..fitted.lines], bytes:)
    _, _ -> Fitted(..fitted, left_out: fitted.left_out + 1)
  }
}

/// The numbers of the rules, after an empty line, or nothing.
fn format_numbers(run: RunResult) -> String {
  case get_numbers_lines(run) {
    [] -> ""
    lines -> "\n\n" <> join(lines, "\n\n")
  }
}

fn format_diagnostic_item(
  diagnostic: Diagnostic,
  folder folder: String,
) -> String {
  let place = format_diagnostic_place(diagnostic)
  case diagnostic.path {
    "" -> "- The run stopped: " <> code(diagnostic.message)
    path ->
      "- "
      <> code(get_repository_path(path, folder:) <> place)
      <> " The run stopped: "
      <> code(diagnostic.message)
  }
}

fn format_problem_item(problem: Problem, folder folder: String) -> String {
  "- "
  <> code(
    get_repository_path(problem.path, folder:)
    <> ":"
    <> to_string(problem.line)
    <> ":"
    <> to_string(problem.column),
  )
  <> " "
  <> code(problem.rule)
  <> " "
  <> code(problem.message)
  <> format_better_item(get_suggestion(problem))
}

/// The better text of a problem of messages, after its message.
fn format_better_item(better: Option(String)) -> String {
  case better {
    Some(text) -> " Better: " <> code(text)
    None -> ""
  }
}

fn format_kept_item(kept: KeptProblem, folder folder: String) -> String {
  format_problem_item(kept.problem, folder:) <> " " <> kept.reason
}

/// Text in `<code>`: each HTML character as an entity, each other ASCII
/// mark with a backslash, and each line break as a space. GitHub makes no
/// mention or link in code.
fn code(text: String) -> String {
  "<code>" <> concat(map(to_graphemes(text), serialize_grapheme)) <> "</code>"
}

fn serialize_grapheme(grapheme: String) -> String {
  case grapheme {
    "&" -> "&amp;"
    "<" -> "&lt;"
    ">" -> "&gt;"
    "\"" -> "&quot;"
    "\n" | "\r" | "\r\n" | "\t" -> " "
    "\\"
    | "`"
    | "*"
    | "_"
    | "{"
    | "}"
    | "["
    | "]"
    | "("
    | ")"
    | "#"
    | "+"
    | "-"
    | "."
    | "!"
    | "|"
    | "~"
    | "'"
    | "@"
    | ":"
    | "/"
    | "="
    | "$"
    | "%"
    | "^"
    | ","
    | ";"
    | "?" -> "\\" <> grapheme
    _ -> grapheme
  }
}

/// The size of a text in UTF-8 bytes.
fn get_size(text: String) -> Int {
  byte_size(from_string(text))
}

/// A path from the root of the repository: GitHub needs it so. An
/// absolute path stays as it is.
fn get_repository_path(path: String, folder folder: String) -> String {
  case path {
    "/" <> _ -> path
    _ -> folder <> path
  }
}

/// The numbers of each rule as a list, and why there is no comparison. A
/// run with no numbers, such as a run of no rule, gives no line.
/// The line and the column of the place of the diagnostic, or nothing.
fn format_diagnostic_place(diagnostic: Diagnostic) -> String {
  case diagnostic.place {
    Some(place) ->
      ":" <> to_string(place.line) <> ":" <> to_string(place.column)
    None -> ""
  }
}

fn get_numbers_lines(run: RunResult) -> List(String) {
  case get_number_lines(run) {
    [] -> []
    lines -> append(format_number_groups(lines), get_no_comparison_lines(run))
  }
}

/// The sentence that tells why the run has no numbers to compare with.
fn get_no_comparison_lines(run: RunResult) -> List(String) {
  case get_no_comparison(run) {
    Some(sentence) -> [sentence]
    None -> []
  }
}

/// The rules that changed, or that the run did not compare, as a list. The
/// rules with no change are inside a `<details>` element, so that a long
/// list does not push the problems out of sight.
/// The lines of the rules whose numbers changed, as one item.
fn format_shown_numbers(shown: List(NumberLine)) -> List(String) {
  case shown {
    [] -> []
    _ -> [join(map(shown, format_number_item), "\n")]
  }
}

fn format_number_groups(lines: List(NumberLine)) -> List(String) {
  let #(unchanged, shown) = partition(lines, is_unchanged_line)
  let first = format_shown_numbers(shown)
  case unchanged {
    [] -> first
    _ ->
      append(first, [
        "<details><summary>"
        <> format_count(
          length(unchanged),
          singular: "rule with no change",
          plural: "rules with no change",
        )
        <> "</summary>\n\n"
        <> join(map(unchanged, format_number_item), "\n")
        <> "\n\n</details>",
      ])
  }
}

fn is_unchanged_line(line: NumberLine) -> Bool {
  line.unchanged
}

fn format_number_item(line: NumberLine) -> String {
  "- " <> code(line.rule) <> " " <> join(line.parts, ", ")
}
