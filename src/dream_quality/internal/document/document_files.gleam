//// The files of the standards that a full run writes: the file of
//// `set_document`, the section for agents in the file of
//// `set_agent_document`, and the template of a
//// pull request when it holds the checklist. The run writes
//// only the part between the markers, and only when its text changed.

import dream_quality.{type Rule}
import dream_quality/internal/checklist/checklist_place.{get_template_path}
import dream_quality/internal/checklist/checklist_text.{
  create_template_part, get_items,
}
import dream_quality/internal/cli/diagnostics.{create_failure_diagnostic}
import dream_quality/internal/document/agent_place.{
  get_check_command, load_package_name,
}
import dream_quality/internal/document/standards_document.{
  type MarkerError, type Markers, MarkersOutOfOrder, NoMarkers, TwoMarkers,
  create_agent_markers, create_agent_part, create_document_part,
  create_marked_file, document_markers, set_marked_part,
}
import dream_quality/internal/files/line_ends.{is_same_text}
import dream_quality/internal/files/root_paths.{get_folder, join_root}
import dream_quality/result.{
  type Diagnostic, type DocumentState, Diagnostic, DocumentCreated,
  DocumentOutOfDate, DocumentUpToDate, DocumentWritten,
}
import dream_quality/standards.{type Standards}
import gleam/list.{filter_map, map}
import gleam/option.{type Option, None, Some, values}
import gleam/result.{try} as _
import simplifile.{
  type FileError, Enoent, create_directory_all, describe_error, read, write,
}

/// One file of the standards: its path from the root, the part that the
/// rules give it, and whether the run writes it or only compares.
type Document {
  Document(path: String, part: String, markers: Markers, writes: Bool)
}

/// Writes each file of the standards whose part changed, under `root`.
///
/// Returns the state of each file, in the order full, agents, template, and a
/// diagnostic for each file that the run could not write. A file that does
/// not exist is made with the markers. A file with no markers, or with
/// markers in a wrong place, is not changed.
pub fn save_documents(
  standards: Standards,
  root root: String,
) -> #(List(DocumentState), List(Diagnostic)) {
  run_document_writes(standards, root:, writes: True)
}

/// Compares each file of the standards with the text of the rules, and
/// writes nothing, for `check`.
///
/// Returns `DocumentOutOfDate` for a file whose part is not the text of
/// the rules, or that does not exist, and a diagnostic for a file that the
/// run cannot read or whose markers are wrong.
pub fn compare_documents(
  standards: Standards,
  root root: String,
) -> #(List(DocumentState), List(Diagnostic)) {
  run_document_writes(standards, root:, writes: False)
}

fn run_document_writes(
  standards: Standards,
  root root: String,
  writes writes: Bool,
) -> #(List(DocumentState), List(Diagnostic)) {
  let rules = standards.get_rules(standards)
  let written =
    [
      option.map(create_full_document(standards, rules:, writes:), Ok),
      create_agent_document(standards, rules:, root:, writes:),
      option.map(create_template_document(standards, rules:, writes:), Ok),
    ]
    |> values
    |> map(save_ready_document(_, root))
  #(filter_map(written, get_state), filter_map(written, get_diagnostic))
}

fn get_state(
  written: Result(DocumentState, Diagnostic),
) -> Result(DocumentState, Nil) {
  case written {
    Ok(state) -> Ok(state)
    Error(_diagnostic) -> Error(Nil)
  }
}

fn get_diagnostic(
  written: Result(DocumentState, Diagnostic),
) -> Result(Diagnostic, Nil) {
  case written {
    Ok(_state) -> Error(Nil)
    Error(diagnostic) -> Ok(diagnostic)
  }
}

fn create_full_document(
  standards: Standards,
  rules rules: List(Rule),
  writes writes: Bool,
) -> Option(Document) {
  case standards.get_document(standards) {
    Some(path) ->
      Some(Document(
        path:,
        part: create_document_part(rules),
        markers: document_markers,
        writes:,
      ))
    None -> None
  }
}

/// The section of this package in the file for agents, which other
/// packages of the repository can share.
fn create_agent_document(
  standards: Standards,
  rules rules: List(Rule),
  root root: String,
  writes writes: Bool,
) -> Option(Result(Document, Diagnostic)) {
  case standards.get_agent_document(standards) {
    Some(path) ->
      Some(create_named_agent_document(rules, path:, root:, writes:))
    None -> None
  }
}

fn create_named_agent_document(
  rules: List(Rule),
  path path: String,
  root root: String,
  writes writes: Bool,
) -> Result(Document, Diagnostic) {
  case load_package_name(root) {
    Error(failure) -> Error(create_failure_diagnostic(failure))
    Ok(package) ->
      Ok(Document(
        path:,
        part: create_agent_part(
          rules,
          package:,
          command: get_check_command(root, path:),
        ),
        markers: create_agent_markers(package),
        writes:,
      ))
  }
}

fn create_template_document(
  standards: Standards,
  rules rules: List(Rule),
  writes writes: Bool,
) -> Option(Document) {
  case get_template_path(standards) {
    Some(path) ->
      Some(Document(
        path:,
        part: create_template_part(get_items(rules)),
        markers: document_markers,
        writes:,
      ))
    None -> None
  }
}

fn save_ready_document(
  document: Result(Document, Diagnostic),
  root: String,
) -> Result(DocumentState, Diagnostic) {
  try(document, save_document(_, root))
}

fn save_document(
  document: Document,
  root: String,
) -> Result(DocumentState, Diagnostic) {
  save_document_at(document, full_path: join_root(root, document.path))
}

fn save_document_at(
  document: Document,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case read(full_path) {
    Ok(text) -> save_document_part(document, text:, full_path:)
    Error(Enoent) ->
      save_text(
        document,
        text: create_marked_file(document.part, markers: document.markers),
        full_path:,
        new: True,
      )
    Error(error) -> Error(create_file_diagnostic(document, error))
  }
}

fn save_document_part(
  document: Document,
  text text: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case set_marked_part(text, document.part, markers: document.markers) {
    Ok(new) -> save_changed_text(document, text:, new:, full_path:)
    Error(error) -> Error(create_marker_diagnostic(document, error))
  }
}

/// A text whose only difference is its line ends is up to date, so a
/// file that Git wrote with `\r\n` stays as it is.
fn save_changed_text(
  document: Document,
  text text: String,
  new new: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case is_same_text(new, text) {
    True -> Ok(DocumentUpToDate(path: document.path))
    False -> save_text(document, text: new, full_path:, new: False)
  }
}

fn save_text(
  document: Document,
  text text: String,
  full_path full_path: String,
  new new: Bool,
) -> Result(DocumentState, Diagnostic) {
  case document.writes {
    True -> save_text_in_folder(document, text:, full_path:, new:)
    False -> Ok(DocumentOutOfDate(path: document.path))
  }
}

/// A new file, such as the template of a pull request, can need its
/// folder too.
fn save_text_in_folder(
  document: Document,
  text text: String,
  full_path full_path: String,
  new new: Bool,
) -> Result(DocumentState, Diagnostic) {
  case create_directory_all(get_folder(full_path)) {
    Ok(Nil) -> save_document_file(document, text:, full_path:, new:)
    Error(error) -> Error(create_file_diagnostic(document, error))
  }
}

fn save_document_file(
  document: Document,
  text text: String,
  full_path full_path: String,
  new new: Bool,
) -> Result(DocumentState, Diagnostic) {
  case write(to: full_path, contents: text) {
    Ok(Nil) -> Ok(create_written_state(document.path, new:))
    Error(error) -> Error(create_file_diagnostic(document, error))
  }
}

/// A person must know when a file appeared, also outside the package.
fn create_written_state(path: String, new new: Bool) -> DocumentState {
  case new {
    True -> DocumentCreated(path:)
    False -> DocumentWritten(path:)
  }
}

fn create_file_diagnostic(document: Document, error: FileError) -> Diagnostic {
  Diagnostic(
    path: document.path,
    place: None,
    message: "the run cannot write this file: " <> describe_error(error),
  )
}

fn create_marker_diagnostic(
  document: Document,
  error: MarkerError,
) -> Diagnostic {
  Diagnostic(
    path: document.path,
    place: None,
    message: get_marker_message(error, document.markers),
  )
}

fn get_marker_message(error: MarkerError, markers: Markers) -> String {
  case error {
    NoMarkers ->
      "this file does not have both markers, so the run did not change it: add the line "
      <> markers.start
      <> " and, after it, the line "
      <> markers.end
      <> " where the text of the rules goes"
    TwoMarkers ->
      "this file has more than one start marker or end marker, so the run did not change it: keep one "
      <> markers.start
      <> " and one "
      <> markers.end
    MarkersOutOfOrder ->
      "this file has "
      <> markers.end
      <> " before "
      <> markers.start
      <> ", so the run did not change it: put the start marker first"
  }
}
