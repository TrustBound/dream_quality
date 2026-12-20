import dream_quality.{type Example, type Rule, Example, get_examples}
import gleam/list.{map}

/// The path of each example of the rule, in order.
pub fn get_example_paths(rule: Rule) -> List(String) {
  get_examples(rule)
  |> map(get_example_path)
}

fn get_example_path(example: Example) -> String {
  let Example(path:, ..) = example
  path
}
