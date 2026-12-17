import dream_quality.{
  type Input, type Rule, get_exclude, get_include, get_input, get_severity,
}
import dream_quality/severity.{type Severity}

/// Reads back how a rule runs: its severity, its input, the files that it
/// reports on, and the files that it skips.
pub fn get_rule_run_settings(
  rule: Rule,
) -> #(Severity, Input, List(String), List(String)) {
  #(get_severity(rule), get_input(rule), get_include(rule), get_exclude(rule))
}
