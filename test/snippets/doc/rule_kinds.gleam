import dream_quality.{type Rule, format_message_kind, get_message_kinds}
import gleam/list.{map}

/// The kinds of message that a rule reads, in the words of the tool.
pub fn format_message_kinds(rule: Rule) -> List(String) {
  map(get_message_kinds(rule), format_message_kind)
}
