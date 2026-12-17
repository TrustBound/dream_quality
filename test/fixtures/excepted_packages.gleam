//// Packages and standards for the tests of the exceptions of the
//// standards: each package has a nested case in two files.

import dream_quality.{type Exception, type Problem}
import dream_quality/result.{type Diagnostic}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_root,
}
import fixtures/definition_sources.{get_discard_function, get_nested_function}
import fixtures/packages.{create_package_with}
import gleam/list.{append}
import gleam/string.{join, replace}

/// A package with a nested case in src/shop/parser.gleam and in
/// src/shop/grade.gleam, and an error without its reason in
/// src/shop/parser.gleam. Gives its root.
pub fn create_excepted_package(name: String) -> String {
  create_package_with(name, [
    #(
      "src/shop/parser.gleam",
      join(
        append(get_nested_function("parse"), [
          "",
          ..get_discard_function("read")
        ]),
        "\n",
      ),
    ),
    #("src/shop/grade.gleam", join(get_nested_function("grade"), "\n")),
  ])
}

/// The standards of a test package: the nested case and the dropped
/// reason, with the root at `root`.
pub fn create_excepted_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(no_error_discard())
  |> set_root(root)
}

/// The rule of a problem, and its path relative to the root of the package.
pub fn get_problem_rule_and_path(
  problem: Problem,
  root: String,
) -> #(String, String) {
  #(problem.rule, remove_root(problem.path, root))
}

/// The path relative to the root, the line and the message of a problem.
pub fn get_problem_place(
  problem: Problem,
  root: String,
) -> #(String, Int, String) {
  #(remove_root(problem.path, root), problem.line, problem.message)
}

/// The line of code of a problem.
pub fn get_problem_code(problem: Problem) -> String {
  problem.code
}

/// The reason of an exception.
pub fn get_exception_reason(exception: Exception) -> String {
  exception.reason
}

/// A problem of `Exceptions.Unused`.
pub fn is_unused_problem(problem: Problem) -> Bool {
  problem.rule == "Exceptions.Unused"
}

/// The message of a diagnostic.
pub fn get_diagnostic_message(diagnostic: Diagnostic) -> String {
  diagnostic.message
}

fn remove_root(path: String, root: String) -> String {
  replace(path, root <> "/", "")
}
