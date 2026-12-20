import dream_quality/result.{
  type RuleFacts, type RuleInput, AllModules, EachModule, Messages, Reader,
  Repository, TextFiles, create_rule_facts, get_fact_description,
  get_fact_exclude, get_fact_guidance, get_fact_include, get_fact_input,
  get_fact_link, get_fact_name, get_fact_part_guidances, get_fact_settings,
  get_fact_severity, get_fact_why, get_rule_facts, set_fact_exclude,
  set_fact_guidance, set_fact_include, set_fact_link, set_fact_part_guidances,
  set_fact_settings, set_fact_severity, set_fact_why,
}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{type Severity, Error, Off, Warn}
import gleam/int.{to_string}
import gleam/list.{length}
import gleam/option.{unwrap}
import gleam/string.{join}

/// Builds the facts of a rule that a saved run names, as `report` does,
/// with the settings of a real rule.
pub fn create_saved_facts() -> RuleFacts {
  create_rule_facts(
    name: "Team.ShortNames",
    description: "Names have at most 20 letters.",
    input: TextFiles(paths: ["README.md"]),
  )
  |> set_fact_severity(Warn)
  |> set_fact_why("A short name fits on one line.")
  |> set_fact_link("https://example.com/short-names")
  |> set_fact_include(["src/**"])
  |> set_fact_exclude(["src/generated/**"])
  |> set_fact_guidance("Name the thing, not its type.")
  |> set_fact_part_guidances([#("## Why", "Say what was wrong.")])
  |> set_fact_settings(
    get_fact_settings(get_rule_facts(no_nested_case(max_depth: 1))),
  )
}

/// Describes the facts of a rule in one line, with every reader.
pub fn describe_facts(facts: RuleFacts) -> String {
  join(
    [
      get_fact_name(facts),
      get_fact_description(facts),
      describe_input(get_fact_input(facts)),
      describe_severity(get_fact_severity(facts)),
      unwrap(get_fact_why(facts), "no reason"),
      unwrap(get_fact_link(facts), "no link"),
      "include " <> join(get_fact_include(facts), " "),
      "exclude " <> join(get_fact_exclude(facts), " "),
      unwrap(get_fact_guidance(facts), "no guidance"),
      to_string(length(get_fact_part_guidances(facts))) <> " part guidances",
      to_string(length(get_fact_settings(facts))) <> " settings",
    ],
    "; ",
  )
}

fn describe_input(input: RuleInput) -> String {
  case input {
    EachModule -> "each module"
    AllModules -> "all modules"
    TextFiles(paths:) -> "texts " <> join(paths, " ")
    Messages(kinds:) -> to_string(length(kinds)) <> " kinds of message"
    Reader(steps:, ..) -> to_string(length(steps)) <> " steps for a reader"
    Repository(paths:) -> "the files of Git, asks " <> join(paths, " ")
  }
}

fn describe_severity(severity: Severity) -> String {
  case severity {
    Error -> "error"
    Warn -> "warn"
    Off -> "off"
  }
}
