import dream_quality/sample.{
  type ExpectedProblem, type Sample, add_file, create_expected_problem,
  create_sample,
}

/// A total with no written type. The kit asks the compiler for the types,
/// so the code of the sample must compile.
pub fn create_untyped_total_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "import shop/price\n\npub fn get_total() {\n  price.get_price() *. 2.0\n}\n",
  )
  |> add_file(
    path: "src/shop/price.gleam",
    source: "pub fn get_price() -> Float {\n  1.5\n}\n",
  )
}

/// The problem of the total, which the compiler typed as a Float.
pub fn expect_untyped_total_problem() -> ExpectedProblem {
  create_expected_problem(
    at: "pub fn get_total",
    message: "get_total returns a Float: give the cents as an Int",
  )
}
