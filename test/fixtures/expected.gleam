//// The exact output the command line prints for the common cases, so the
//// tests compare whole outputs without repeating them.

/// A source with one nested case, at line 3, column 10.
pub const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

/// The output of a run that finds nothing.
pub const no_problems = "No problems."

/// The output of a run whose exclude pattern matches no file of the package:
/// the diagnostic first, then the group of the problems of the run, which
/// goes on, then the last line, which says that the run stopped.
pub fn format_unmatched_exclude(pattern: String, group: String) -> String {
  "exclude pattern \""
  <> pattern
  <> "\" matches no file of the package\n\n"
  <> group
  <> "\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem."
}

/// The group of the nested case of `nested_source` in the file at the
/// path, with the severity given: `error` or `warn`.
pub fn format_nested_group(
  root root: String,
  path path: String,
  severity severity: String,
) -> String {
  let count = case severity {
    "warn" -> "1 warning"
    _ -> "1 error"
  }
  "Lint.NoNestedCase, "
  <> count
  <> "\n"
  <> root
  <> "/"
  <> path
  <> ":3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper"
}

/// The output of a run that finds the nested case of `nested_source` in the
/// file at the path, with the severity given, and nothing else.
pub fn format_nested_problem(
  root root: String,
  path path: String,
  severity severity: String,
) -> String {
  format_nested_group(root:, path:, severity:) <> "\n\n1 problem."
}
