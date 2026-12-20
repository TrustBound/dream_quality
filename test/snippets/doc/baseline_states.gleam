import dream_quality.{type Problem}
import dream_quality/result.{
  type GonePlace, type RunResult, GoneFile, GoneItem, create_run_result,
  get_gone_places, get_recorded_problems, set_gone_places, set_recorded_problems,
}
import gleam/int.{to_string}
import gleam/list.{length, map}

/// A run with the problems that the baseline has, and two places of the
/// baseline that are gone.
pub fn create_recorded_run(recorded: List(Problem)) -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_recorded_problems(recorded)
  |> set_gone_places([
    GoneFile(path: "src/shop/old_cart.gleam", lines: 3),
    GoneItem(path: "src/shop/cart.gleam", lines: 1, place: "fn load_cart"),
  ])
}

/// "2 problems are in the baseline", for a team that shows the number.
pub fn describe_recorded(run: RunResult) -> String {
  to_string(length(get_recorded_problems(run)))
  <> " problems are in the baseline"
}

/// One line for each place that is gone, with the number of its lines.
pub fn describe_gone(run: RunResult) -> List(String) {
  map(get_gone_places(run), describe_place)
}

fn describe_place(gone: GonePlace) -> String {
  case gone {
    GoneFile(path:, lines:) -> path <> ": " <> to_string(lines) <> " lines"
    GoneItem(path:, lines:, place:) ->
      path <> ":" <> place <> ": " <> to_string(lines) <> " lines"
  }
}
