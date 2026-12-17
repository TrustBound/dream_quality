# Changelog

This file records each notable change to Dream Quality.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - Unreleased

### Added
- The engine: `Rule`, `Finding`, `Offense` and `ModuleSnapshot`, with
  `run_rules`, `run_rules_on_file` and `run_rules_on_file_at`. The
  `name` of a snapshot is the module name as an `import` writes it, and its kind is
  `Source`, `Test` or `Dev`, from the first `src`, `test` or `dev` folder.
  `Rule` is opaque: `create_rule` makes one, and `set_severity`, `set_scope`,
  `set_allowed_scopes`, `set_include` and `set_exclude` change it.
  `set_name` gives a copy of a rule a name of its own, so a package can run
  one rule more than once with different settings, severities and files.
- Rule settings in Gleam: a setting is a labelled argument of the function
  that makes the rule, such as `no_nested_case(max_depth: 2)`. The rule
  stores it with `set_int`, and the check reads it with `get_int`, so
  `--explain` and the JSON form show the value that the check uses.
  `create_int_setting` describes a setting: its name, description, default
  and least value.
- Rule scope: the `scope` of a rule is `EachFile` or `AllFiles`, and its check
  gets `Files`, the files of one call, and the `Settings` of the rule, and returns `FileFinding`s that name
  their `File`. `get_file_findings` runs a check of one snapshot on each
  file. `run_rules_on_package` reads and parses every file first, then runs
  the rules. A file that cannot be read or parsed stops the `AllFiles`
  rules.
- The command reads the whole package when an `AllFiles` rule is on, so the
  paths of a run choose only where the run reports offenses. The `exclude`
  of the run takes files out of the package. The `exclude` of a rule only stops
  the rule reporting in those files.
- `dream_quality/standards`: the settings of a whole run as a Gleam value,
  `Standards`, with `create_standards`, `set_paths`, `set_exclude` and
  `set_warn_fails`. `cli.run_command(standards)` is the whole command for the
  own module of a package. `cli.run_with` is the same run as a function.
  `standards.add_rule` adds a rule and keeps every rule that is there.
  `standards.set_rule` replaces the rule with the same name, and stops the
  run with exit code 2 when there is none.
- `validate_rules`: two rules with the same name, an empty name or one
  that a `nolint` comment cannot name, a setting below its least
  value and a scope that the rule does not allow, checked before the run
  reads a file. The command reports each one, and a pattern that matches no
  file of the package, with exit code 2.
- `Lint.NoNestedCase`: a `case` more than `max_depth` levels deep. The
  default, 1, flags any `case` inside another `case`.
- `Functions.FewParameters`: a function with more than `max_unlabelled`
  parameters without a label. It is not in `default_rules()`.
- `Lint.NoErrorDiscard`: in a `case` directly on a call, a pattern that
  drops the reason of an `Error`: `Error(_)`, `Error(_reason)`, or a `_`
  next to `Ok(..)` when no pattern names `Error`. A `case` on a name, and a
  module with its own `Error` or `Ok` constructor, get no report.
- `Naming.NoModulePrefix`: a public function in `src` whose name starts with
  the last segment of the module path and has no `_to_`.
- `nolint` comments: a comment on its own line covers the next line of
  code, and a comment after code covers its own line. A stale, unknown,
  reasonless or duplicate suppression is an offense under the rule name
  `nolint`.
- The command line: text and JSON output (schema version 3, with the rules
  of the run and their settings), `--explain`,
  `--help`, and exit codes 0, 1 and 2. Diagnostics carry the line and the
  column where the parser stopped.
- `StandardsError`, with `FileUnreadable` and `SourceUnparseable`, mapped to
  `dream_errors.Error` by `to_dream_error`.
