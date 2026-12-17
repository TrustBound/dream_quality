import dream_quality.{type ProblemFix}
import dream_quality/rules/modules.{no_needless_qualification}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixes, run_rule,
}
import gleam/list
import gleam/result.{map}

/// Runs a rule on a sample, and gives the title of each fix.
pub fn list_fix_titles() -> Result(List(String), SampleError) {
  create_sample(
    path: "src/shop/cart.gleam",
    source: "import gleam/list\n\npub fn get_count(items: List(Int)) -> Int {\n  list.length(items)\n}\n",
  )
  |> run_rule(no_needless_qualification())
  |> map(get_fixes)
  |> map(list.map(_, get_fix_title))
}

fn get_fix_title(found: ProblemFix) -> String {
  found.fix.title
}
