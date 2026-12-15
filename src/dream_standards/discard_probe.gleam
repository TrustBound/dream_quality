/// The raw Result adapter: collapse any failure to a fallback, dropping
/// the reason. The repo's own config turns Lint.NoErrorDiscard off, and
/// this module is the probe that proves the config's severity reaches a
/// no-argument run: with the rule on, the run would report the discard.
pub fn default_on_failure(result: Result(a, e), fallback: a) -> a {
  case result {
    Error(_) -> fallback
    Ok(value) -> value
  }
}
