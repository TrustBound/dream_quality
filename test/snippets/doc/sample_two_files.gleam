import dream_quality/sample.{
  type ExpectedProblem, type Sample, add_file, create_expected_problem,
  create_sample, set_path,
}

/// A source module and its test module, with the same function in both.
pub fn create_cart_and_test_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub fn cart_total() { 1 }",
  )
  |> add_file(path: "test/cart.gleam", source: "pub fn cart_total() { 1 }")
}

/// The problem in the source module only.
pub fn expect_source_problem() -> ExpectedProblem {
  create_expected_problem(
    at: "pub fn cart_total",
    message: "the function name starts with the module name cart: remove it, or name the module after its subject",
  )
  |> set_path("src/shop/cart.gleam")
}
