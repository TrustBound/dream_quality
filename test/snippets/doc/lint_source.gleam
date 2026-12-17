import dream_quality.{
  type Offense, ModuleSnapshot, Source, default_rules, run_rules,
}
import glance
import gleam/result

/// Lints Gleam source that is not in a file, as the module `app`.
pub fn lint_source(source: String) -> Result(List(Offense), glance.Error) {
  use ast <- result.map(glance.module(source))
  let snapshot =
    ModuleSnapshot(
      path: "src/app.gleam",
      name: "app",
      kind: Source,
      source: source,
      ast: ast,
    )
  run_rules(default_rules(), snapshot)
}
