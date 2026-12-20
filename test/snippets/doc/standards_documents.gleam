import dream_quality/standards.{
  create_standards, get_agent_document, get_document, set_agent_document,
  set_document,
}
import gleam/option.{type Option}

/// The files that a full run keeps up to date from the rules: the full text
/// for people, and the file with the section for agents, as
/// `#(Some("STANDARDS.md"), Some("AGENTS.md"))`.
pub fn get_document_files() -> #(Option(String), Option(String)) {
  let standards =
    create_standards()
    |> set_document("STANDARDS.md")
    |> set_agent_document("AGENTS.md")
  #(get_document(standards), get_agent_document(standards))
}
