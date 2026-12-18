import dream_quality/rules/tests.{test_file_for_module}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Tests.TestFileForModule`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(test_file_for_module())
}
