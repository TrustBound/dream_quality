import dream_standards/cli
import gleam/dynamic/decode
import gleam/json

/// Runs the command line with `--json` and reads the rule of each offense
/// from the JSON form.
pub fn get_offense_rules(
  path: String,
) -> Result(List(String), json.DecodeError) {
  let outcome = cli.run(["--json", path])
  let rule = decode.at(["rule"], decode.string)
  json.parse(outcome.output, decode.at(["offenses"], decode.list(rule)))
}
