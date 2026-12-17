import dream_quality/rules/modules.{no_needless_qualification}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixed_source, run_rule,
}
import gleam/result

/// Runs a rule on a sample, makes its fixes, and gives the new source.
pub fn show_fixed_import() -> Result(String, SampleError) {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
  )
  |> run_rule(no_needless_qualification())
  |> result.try(get_fixed_source(_, path: "src/shop/cart.gleam"))
}
