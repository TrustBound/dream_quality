//// Packages and standards of the tests of the root of the standards.

import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_root,
}
import fixtures/projects.{create_package_with}

/// A function with a case nested inside a case.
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

/// A package with a nested case in src/grade.gleam and in
/// src/other/grade.gleam.
pub fn create_root_package(name: String) -> String {
  create_package_with(name, [
    #("src/grade.gleam", nested_source),
    #("src/other/grade.gleam", nested_source),
  ])
}

/// The rule `Lint.NoNestedCase` at depth 1, with the root at `root`.
pub fn create_rooted_standards(root: String) -> Standards {
  create_standards()
  |> set_root(root)
  |> add_rule(no_nested_case(max_depth: 1))
}

/// The line of the terminal for the nested case of the file at `path`.
pub fn get_nested_line(path: String) -> String {
  path
  <> ":3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper"
}
