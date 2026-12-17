import dream_quality/reporter.{get_name}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  type Standards, add_reporter, add_rule, create_standards, get_reporters,
}
import gleam/list.{map}
import snippets/doc/count_reporter.{count_reporter}

/// The standards of a team with a reporter of its own, which
/// `--reporter=count` chooses.
pub fn get_counted_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_reporter(count_reporter())
}

/// Gets the names of the reporters of the team.
pub fn get_team_reporter_names(standards: Standards) -> List(String) {
  map(get_reporters(standards), get_name)
}
