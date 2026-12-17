import dream_quality.{type Rule, get_description, get_name, get_standards_url}

/// Describes a rule in one line, as a help page can show it.
pub fn describe_rule(rule: Rule) -> String {
  get_name(rule)
  <> ": "
  <> get_description(rule)
  <> " See "
  <> get_standards_url(rule)
}
