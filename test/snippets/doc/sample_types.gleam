import dream_quality/sample.{
  type ExpectedProblem, type Sample, add_file, create_expected_file_problem,
  create_expected_problem, create_sample,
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

/// A package with two public modules and a hidden one. The rule of the
/// size of the public API reports only on the public modules.
pub fn create_cart_api_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub type Cart {\n  Cart(items: List(Int))\n}\n\npub const empty = Cart([])\n\npub fn add(cart: Cart, item: Int) -> Cart {\n  Cart([item, ..cart.items])\n}\n\npub fn get_size(_cart: Cart) -> Int {\n  0\n}\n",
  )
  |> add_file(
    path: "src/shop/price.gleam",
    source: "pub fn get_price() -> Int {\n  1\n}\n",
  )
  |> add_file(
    path: "src/shop/internal/secret.gleam",
    source: "pub fn get_secret() -> Int {\n  2\n}\n",
  )
}

/// The size of each public module, on the module itself.
pub fn expect_cart_api_problems() -> List(ExpectedProblem) {
  [
    create_expected_file_problem(
      path: "src/shop/cart.gleam",
      message: "shop/cart of shop on erlang, 1 of 2 public modules: 2 functions, 1 type, 0 aliases, 1 constant. Its functions use Cart, Int. It has the type Cart.",
    ),
    create_expected_file_problem(
      path: "src/shop/price.gleam",
      message: "shop/price of shop on erlang, 1 of 2 public modules: 1 function, 0 types, 0 aliases, 0 constants. Its functions use Int.",
    ),
  ]
}
