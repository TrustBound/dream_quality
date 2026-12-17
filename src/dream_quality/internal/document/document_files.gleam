//// The files of the standards that a full run writes: the file of
//// `set_document`, the file of `set_short_document`, and the template of a
//// pull request when it holds the checklist. The run writes
//// only the part between the markers, and only when its text changed.

import dream_quality.{type Rule}
import dream_quality/internal/checklist/checklist_place.{get_template_path}
import dream_quality/internal/checklist/checklist_text.{
  create_template_part, get_items,
}
import dream_quality/internal/document/standards_document.{
  type MarkerError, MarkersOutOfOrder, NoMarkers, TwoMarkers,
  create_document_part, create_marked_file, create_short_part, end_marker,
  replace_part, start_marker,
}
import dream_quality/internal/files/line_ends.{is_same_text}
import dream_quality/internal/files/root_paths.{get_folder, join_root}
import dream_quality/result.{
  type Diagnostic, type DocumentState, Diagnostic, DocumentOutOfDate,
  DocumentUpToDate, DocumentWritten,
}
import dream_quality/standards.{type Standards}
import gleam/list.{filter_map, map}
import gleam/option.{type Option, None, Some, values}
import simplifile.{
  type FileError, Enoent, create_directory_all, describe_error, read, write,
}

/// One file of the standards: its path from the root, the part that the
/// rules give it, and whether the run writes it or only compares.
type Document {
  Document(path: String, part: String, writes: Bool)
}

/// Writes each file of the standards whose part changed, under `root`.
///
/// Returns the state of each file, in the order full, short, template, and a
/// diagnostic for each file that the run could not write. A file that does
/// not exist is made with the markers. A file with no markers, or with
/// markers in a wrong place, is not changed.
pub fn write_documents(
  standards: Standards,
  root root: String,
) -> #(List(DocumentState), List(Diagnostic)) {
  update_documents(standards, root:, writes: True)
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
  update_documents(standards, root:, writes: False)
}

fn update_documents(
  standards: Standards,
  root root: String,
  writes writes: Bool,
) -> #(List(DocumentState), List(Diagnostic)) {
  let rules = standards.get_rules(standards)
  let written =
    [
      create_document(
        standards.get_document(standards),
        rules:,
        create_part: create_document_part,
        writes:,
      ),
      create_document(
        standards.get_short_document(standards),
        rules:,
        create_part: create_short_part,
        writes:,
      ),
      create_document(
        get_template_path(standards),
        rules: get_items(rules),
        create_part: create_template_part,
        writes:,
      ),
    ]
    |> values
    |> map(write_document(_, root))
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

fn create_document(
  path: Option(String),
  rules rules: List(Rule),
  create_part create_part: fn(List(Rule)) -> String,
  writes writes: Bool,
) -> Option(Document) {
  case path {
    Some(path) -> Some(Document(path:, part: create_part(rules), writes:))
    None -> None
  }
}

fn write_document(
  document: Document,
  root: String,
) -> Result(DocumentState, Diagnostic) {
  write_at(document, full_path: join_root(root, document.path))
}

fn write_at(
  document: Document,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case read(full_path) {
    Ok(text) -> update_text(document, text:, full_path:)
    Error(Enoent) ->
      save_text(document, text: create_marked_file(document.part), full_path:)
    Error(error) -> Error(create_file_diagnostic(document, error))
  }
}

fn update_text(
  document: Document,
  text text: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case replace_part(text, document.part) {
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
    False -> save_text(document, text: new, full_path:)
  }
}

fn save_text(
  document: Document,
  text text: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case document.writes {
    True -> write_text(document, text:, full_path:)
    False -> Ok(DocumentOutOfDate(path: document.path))
  }
}

/// A new file, such as the template of a pull request, can need its
/// folder too.
fn write_text(
  document: Document,
  text text: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case create_directory_all(get_folder(full_path)) {
    Ok(Nil) -> write_file(document, text:, full_path:)
    Error(error) -> Error(create_file_diagnostic(document, error))
  }
}

fn write_file(
  document: Document,
  text text: String,
  full_path full_path: String,
) -> Result(DocumentState, Diagnostic) {
  case write(to: full_path, contents: text) {
    Ok(Nil) -> Ok(DocumentWritten(path: document.path))
    Error(error) -> Error(create_file_diagnostic(document, error))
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
    message: get_marker_message(error),
  )
}

fn get_marker_message(error: MarkerError) -> String {
  case error {
    NoMarkers ->
      "this file does not have both markers, so the run did not change it: add the line "
      <> start_marker
      <> " and, after it, the line "
      <> end_marker
      <> " where the text of the rules goes"
    TwoMarkers ->
      "this file has more than one start marker or end marker, so the run did not change it: keep one "
      <> start_marker
      <> " and one "
      <> end_marker
    MarkersOutOfOrder ->
      "this file has "
      <> end_marker
      <> " before "
      <> start_marker
      <> ", so the run did not change it: put the start marker first"
  }
}
