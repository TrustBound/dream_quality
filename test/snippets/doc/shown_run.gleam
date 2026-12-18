import dream_quality/result.{
  type RunResult, AllProblems, NewProblems, create_run_result,
  get_shown_problems, set_shown_problems,
}

/// A run whose report shows each problem: also the problems that do not
/// fail the branch.
pub fn create_full_run() -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_shown_problems(AllProblems)
}

/// "all problems" for `create_full_run()`, and "new problems" for a run
/// that kept the default.
pub fn describe_shown(run: RunResult) -> String {
  case get_shown_problems(run) {
    AllProblems -> "all problems"
    NewProblems -> "new problems"
  }
}
