import dream_quality/sample.{type Sample, create_sample}

/// A sample of one source module.
pub fn create_cart_sample() -> Sample {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub fn cart_total() { 1 }",
  )
}
