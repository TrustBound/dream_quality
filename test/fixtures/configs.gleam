//// The config values the discovery suite pins: the repo's own config,
//// parsed from the repo's dream_standards.toml, and the parse-or-fail step
//// the whole-value pins need.

import dream_standards/internal/config
import simplifile

/// The repo's own config, parsed from the repo's dream_standards.toml:
/// paths src and test, the test fixtures excluded, and the discard rule the
/// probe source needs turned off.
pub fn repo_config() -> config.Config {
  let assert Ok(source) = simplifile.read("dream_standards.toml")
  let assert Ok(cfg) = config.parse(source)
  cfg
}

/// Parse the config source, failing the test when it does not parse.
pub fn parse_ok(source: String) -> config.Config {
  let assert Ok(cfg) = config.parse(source)
  cfg
}
