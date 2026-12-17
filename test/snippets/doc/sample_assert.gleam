import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{
  create_expected_problem, create_sample, format_mismatch, run_rule,
  validate_problems,
}
import gleam/result.{map_error}

/// A gleeunit test: plain `assert`, with the text of a mismatch when the
/// rule reports something else.
pub fn reports_a_name_that_repeats_the_module_test() {
  let outcome =
    create_sample(
      path: "src/shop/cart.gleam",
      source: "pub fn cart_total() { 1 }",
    )
    |> run_rule(no_module_prefix())
    |> validate_problems([
      create_expected_problem(
        at: "pub fn cart_total",
        message: "the function name starts with the module name cart: remove it, or name the module after its subject",
      ),
    ])
    |> map_error(format_mismatch)
  assert outcome == Ok(Nil)
}
