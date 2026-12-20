import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{
  type Mismatch, create_expected_problem, create_sample, run_rule,
  validate_problems,
}

/// Checks that the rule reports a name that repeats the module name, and
/// nothing else.
pub fn validate_cart_total() -> Result(Nil, Mismatch) {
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
}
