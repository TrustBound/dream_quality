import dream_quality/reporter.{create_github_reporter, format_result}
import dream_quality/result.{type RunResult}

/// The requests of the check run, as JSON text, for a workflow that sends
/// them with `gh api`.
pub fn get_check_requests(run: RunResult) -> String {
  format_result(create_github_reporter(), run)
}
