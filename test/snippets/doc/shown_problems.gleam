import dream_quality/result.{type ShownProblems, AllProblems}
import dream_quality/standards.{
  type Standards, create_standards, get_shown_problems, set_shown_problems,
}

/// The team wants each problem in the report of a pull request: also the
/// problems that the baseline holds, which do not fail the branch.
pub fn show_all_problems() -> Standards {
  create_standards()
  |> set_shown_problems(AllProblems)
}

/// What the report of a pull request shows for `show_all_problems()`:
/// AllProblems.
pub fn get_shown() -> ShownProblems {
  get_shown_problems(show_all_problems())
}
