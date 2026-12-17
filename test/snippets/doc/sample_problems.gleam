import dream_quality/rules/code.{no_nested_case}
import dream_quality/sample.{
  type SampleError, create_sample, format_problems, get_problems, run_rule,
}
import gleam/result

/// Runs a rule on a sample and shows what it reported.
pub fn show_nested_case() -> Result(String, SampleError) {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "pub fn get_total(a, b) {\n  case a {\n    _ -> case b { _ -> 1 }\n  }\n}\n",
  )
  |> run_rule(no_nested_case(max_depth: 1))
  |> result.map(get_problems)
  |> result.map(format_problems)
}
