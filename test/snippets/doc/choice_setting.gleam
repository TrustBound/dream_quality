import dream_quality.{
  type Files, type Finding, type Rule, type RuleProblem, type Settings,
  type TextsSetting, type ValidRules, OnModules, create_choice_setting,
  create_rule, set_texts, validate_rules,
}

/// Who calls the code of a package: any package, or the package itself.
pub fn get_callers_setting() -> TextsSetting {
  create_choice_setting(
    name: "callers",
    description: "Who calls the code: any for any package, own for the package itself.",
    default: "any",
    others: ["own"],
  )
}

/// The rule of a team, with the callers that the team chose.
pub fn team_callers(callers callers: String) -> Rule {
  create_rule(
    name: "Team.Callers",
    description: "The code has the callers that the team chose.",
    check: OnModules(find_nothing),
  )
  |> set_texts(setting: get_callers_setting(), value: [callers])
}

/// Error([SettingValueUnknown(rule: "Team.Callers", setting: "callers",
/// value: ["oen"], allowed: ["any", "own"])]): "oen" is not a choice.
pub fn check_misspelled_callers() -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([team_callers(callers: "oen")])
}

fn find_nothing(_files: Files, _settings: Settings) -> List(Finding) {
  []
}
