import dream_quality.{
  type Rule, type Scope, get_exclude, get_include, get_scope, get_severity,
}
import dream_quality/severity.{type Severity}

/// Reads back how a rule runs: its severity, its scope, the files that it
/// reports on, and the files that it skips.
pub fn get_rule_run_settings(
  rule: Rule,
) -> #(Severity, Scope, List(String), List(String)) {
  #(get_severity(rule), get_scope(rule), get_include(rule), get_exclude(rule))
}
