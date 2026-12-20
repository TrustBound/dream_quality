import dream_quality.{type Rule, get_description, get_link, get_name, get_why}
import gleam/option.{map, unwrap}

/// Describes a rule in one line, as a help page can show it. A rule with
/// no why and no link gives only its name and description.
pub fn describe_rule(rule: Rule) -> String {
  let why = unwrap(get_why(rule), "")
  let link = map(get_link(rule), add_see) |> unwrap("")
  get_name(rule) <> ": " <> get_description(rule) <> " " <> why <> link
}

fn add_see(link: String) -> String {
  " See " <> link
}
