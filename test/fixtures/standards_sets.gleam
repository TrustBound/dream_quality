//// The run settings that the command suites give `command_line.run_with`, as Gleam
//// values: what a package's own `main` would set.

import dream_quality.{set_exclude, set_severity}
import dream_quality/rules/code.{no_error_discard}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{type Standards}
import fixtures/rule_sets.{create_standards_with, get_core_rules}

/// The kitchen-sink run: the paths are `src`, the run leaves out
/// whole_file.gleam, NoErrorDiscard is off, and NoModulePrefix is a
/// warning that skips the named folder.
pub fn get_kitchen_sink_standards() -> Standards {
  create_standards_with(get_core_rules())
  |> standards.set_rule(no_error_discard() |> set_severity(Off))
  |> standards.set_rule(
    no_module_prefix()
    |> set_severity(Warn)
    |> set_exclude(["**/named/**"]),
  )
  |> standards.set_paths(["src"])
  |> standards.set_exclude(["**/whole_file.gleam"])
}

/// The core rules with NoModulePrefix a warning; `warn_fails` says
/// whether the warning fails the run.
pub fn get_warning_standards(warn_fails: Bool) -> Standards {
  create_standards_with(get_core_rules())
  |> standards.set_rule(no_module_prefix() |> set_severity(Warn))
  |> standards.set_warn_fails(warn_fails)
}

/// The core rules, with the run leaving out the files that the patterns
/// match.
pub fn get_excluding_standards(patterns: List(String)) -> Standards {
  create_standards_with(get_core_rules())
  |> standards.set_exclude(patterns)
}
