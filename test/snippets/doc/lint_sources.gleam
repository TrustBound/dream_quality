import dream_quality.{type FileOutcome, SourceFile, run_rules_on_sources}
import dream_quality/rules/code.{no_nested_case}

/// Lints a module that is not saved to a file.
pub fn lint_unsaved(text: String) -> List(FileOutcome) {
  run_rules_on_sources(
    [SourceFile(path: "src/shop/cart.gleam", source: text, skipped_rules: [])],
    [no_nested_case(max_depth: 1)],
  )
}
