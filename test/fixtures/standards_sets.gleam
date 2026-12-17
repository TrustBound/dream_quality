//// The run settings that the command suites give `cli.run_with`, as Gleam
//// values: what a package's own `main` would set.

import dream_standards.{
  default_rules, no_error_reason_discard, no_module_prefix, set_exclude,
  set_severity,
}
import dream_standards/severity.{Off, Warn}
import dream_standards/standards.{type Standards}

/// The kitchen-sink run: the paths are `src`, the run leaves out
/// whole_file.gleam, NoErrorReasonDiscard is off, and NoModulePrefix is a
/// warning that skips the named folder.
pub fn get_kitchen_sink_standards() -> Standards {
  standards.create_standards(default_rules())
  |> standards.set_rule(no_error_reason_discard() |> set_severity(Off))
  |> standards.set_rule(
    no_module_prefix()
    |> set_severity(Warn)
    |> set_exclude(["**/named/**"]),
  )
  |> standards.set_paths(["src"])
  |> standards.set_exclude(["**/whole_file.gleam"])
}

/// The default rules with NoModulePrefix a warning; `warn_fails` says
/// whether the warning fails the run.
pub fn get_warning_standards(warn_fails: Bool) -> Standards {
  standards.create_standards(default_rules())
  |> standards.set_rule(no_module_prefix() |> set_severity(Warn))
  |> standards.set_warn_fails(warn_fails)
}

/// The default rules, with the run leaving out the files that the patterns
/// match.
pub fn get_excluding_standards(patterns: List(String)) -> Standards {
  standards.create_standards(default_rules())
  |> standards.set_exclude(patterns)
}
