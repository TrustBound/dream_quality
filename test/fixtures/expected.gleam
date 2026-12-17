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
pub const no_offenses = "0 offense(s)"

/// The output of a run whose exclude pattern matches no file of the package:
/// the diagnostic first, then the report of the run, which goes on.
pub fn format_unmatched_exclude(pattern: String, report: String) -> String {
  "exclude pattern \""
  <> pattern
  <> "\" matches no file of the package\n"
  <> report
  <> "\n1 diagnostic(s)"
}

/// The output of a run that finds the nested case of `nested_source` in the
/// file at the path, with the severity given.
pub fn format_nested_offense(
  root root: String,
  path path: String,
  severity severity: String,
) -> String {
  root
  <> "/"
  <> path
  <> ":3:10: [Lint.NoNestedCase: "
  <> severity
  <> "] case nested inside case, factor it into a helper\n1 offense(s)"
}
