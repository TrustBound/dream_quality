import dream_quality/command.{run_standards}
import dream_quality/reporter.{create_sarif_reporter, format_result}
import dream_quality/standards.{type Standards}
import simplifile.{type FileError, write}

/// Writes the SARIF log of the run to `path`, for the code scanning of CI,
/// and goes on with the program.
pub fn save_sarif_log(
  standards: Standards,
  to path: String,
) -> Result(Nil, FileError) {
  standards
  |> run_standards
  |> format_result(create_sarif_reporter(), _)
  |> write(to: path)
}
