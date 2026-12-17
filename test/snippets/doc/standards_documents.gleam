import dream_quality/standards.{
  create_standards, get_document, get_short_document, set_document,
  set_short_document,
}
import gleam/option.{type Option}

/// The files that a full run writes from the rules: the full text and the
/// short text, as `#(Some("STANDARDS.md"), Some("STANDARDS_SHORT.md"))`.
pub fn get_document_files() -> #(Option(String), Option(String)) {
  let standards =
    create_standards()
    |> set_document("STANDARDS.md")
    |> set_short_document("STANDARDS_SHORT.md")
  #(get_document(standards), get_short_document(standards))
}
