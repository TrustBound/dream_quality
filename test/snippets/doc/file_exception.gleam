import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type FileException, type Standards, add_exception, add_rule, create_standards,
  get_file_exceptions,
}

/// Standards with an exception for a file that a tool writes again from a
/// grammar, so a comment in it does not stay. The rule is made one time,
/// and the same value is added and excepted.
pub fn get_generated_standards() -> Standards {
  let nested_case = no_nested_case(max_depth: 1)
  create_standards()
  |> add_rule(nested_case)
  |> add_exception(
    nested_case,
    file: "src/shop/generated/parser.gleam",
    reason: "a tool writes this file from the grammar",
  )
}

/// The exceptions of the standards, for a report of the team.
pub fn get_generated_exceptions() -> List(FileException) {
  get_file_exceptions(get_generated_standards())
}
