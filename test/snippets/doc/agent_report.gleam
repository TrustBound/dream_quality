import dream_quality/command.{run_standards}
import dream_quality/reporter.{create_agent_reporter, format_result}
import dream_quality/standards.{type Standards}

/// The short report of the run for a coding agent, to give it in a prompt.
pub fn format_agent_report(standards: Standards) -> String {
  standards
  |> run_standards
  |> format_result(create_agent_reporter(), _)
}
