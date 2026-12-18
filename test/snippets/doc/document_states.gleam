import dream_quality/result.{
  type DocumentState, type RunResult, DocumentConflicted, DocumentCreated,
  DocumentKept, DocumentNotCompared, DocumentOutOfDate, DocumentTypesNotCompared,
  DocumentUnread, DocumentUpToDate, DocumentWritten, create_run_result,
  get_document_states, set_document_states,
}
import gleam/list.{map}

/// A run that wrote STANDARDS.md, and found AGENTS.md up to date.
pub fn create_written_run() -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_document_states([
    DocumentWritten(path: "STANDARDS.md"),
    DocumentUpToDate(path: "AGENTS.md"),
  ])
}

/// One line for each file of the standards: "STANDARDS.md was updated".
pub fn describe_documents(run: RunResult) -> List(String) {
  map(get_document_states(run), describe_document)
}

fn describe_document(state: DocumentState) -> String {
  case state {
    DocumentWritten(path:) -> path <> " was updated"
    DocumentCreated(path:) -> path <> " was written"
    DocumentUpToDate(path:) -> path <> " is up to date"
    DocumentKept(path:) -> path <> " was not written"
    DocumentOutOfDate(path:) -> path <> " is out of date"
    DocumentConflicted(path:, caused: _) -> path <> " has conflict signs"
    DocumentNotCompared(path:, reason: _) -> path <> " was not compared"
    DocumentTypesNotCompared(path:, reason: _) ->
      path <> " was not compared for the rules that read types"
    DocumentUnread(path:, problems: _) -> path <> " was not read"
  }
}
