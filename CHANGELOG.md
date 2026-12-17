# Changelog

This file records each notable change to Dream Quality.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - Unreleased

### Added
- The engine: the opaque `Rule`, made by `create_rule(name:, description:,
  check:)`. `set_severity`, `set_scope`, `set_allowed_scopes`, `set_include`,
  `set_exclude` and `set_name` change it. `set_name` gives a copy of a rule
  a name of its own, so a package can run one rule more than once with
  different settings, severities and files.
- The check of a rule: `OnModules(find)`, where `find` gets `Files` and the
  `Settings` of the rule and returns findings. `get_files` gives each
  `File`, and `get_path`, `get_module_name`, `get_kind`, `get_source` and
  `get_syntax` read it. The kind is `Source`, `Test` or `Dev`, from the
  first `src`, `test` or `dev` folder of the path.
- The opaque `Finding`, made by `create_finding` at a span or by
  `create_line_finding` on a line. A finding at a place that is not in its
  file is the error `PlaceOutsideFile`.
- A link, a why and examples on a rule: `set_link`, `set_why` and
  `set_examples` with `create_example(path:, bad:, good:)`. `get_link` and
  `get_why` read them back.
- Rule settings in Gleam: a setting is a labelled argument of the function
  that makes the rule, such as `no_nested_case(max_depth: 2)`. The rule
  stores it with `set_int`, and the check reads it with `get_int`, so
  `--explain` and the JSON form show the value that the check uses.
  `create_int_setting` describes a setting: its name, description, default
  and least value.
- Rule scope: `EachFile` or `AllFiles`. `run_rules_on_package` reads and
  parses every file first, then runs the rules. A file that cannot be read
  or parsed stops the `AllFiles` rules. The command reads the whole package
  when an `AllFiles` rule is on, so the paths of a run choose only where
  the run reports offenses. The `exclude` of the run takes files out of the
  package. The `exclude` of a rule only stops the rule reporting in those
  files.
- `run_rules_on_file` and `run_rules_on_file_at` run rules on one file.
- `dream_quality/standards`: the settings of a whole run as a Gleam value,
  `Standards`. `create_standards()` starts with no rule. `add_rule`,
  `set_rule`, `set_paths`, `set_exclude` and `set_warn_fails` change it.
- `dream_quality/command`: `run_command(standards)` is the whole command
  for the module of a package in `dev/`.
- `validate_rules`: two rules with the same name, a name that does not
  have the form `Department.Name`, the reserved name `nolint`, a setting
  below its least value, a
  scope that the rule does not allow, and an example that the rule gets
  wrong, checked before the run reads a file. The command reports each
  one, and a pattern that matches no file of the package, with exit code 2.
- A run that checks nothing does not look clean. No Gleam file to check,
  and a rule that is on but covers no file of the package, are diagnostics
  with exit code 2. On a part of the package, a rule that covers no file
  of that part is correct.
- A run with no rule that is on stops with exit code 2, and says how to
  add the first rule.
- Optional rules, which no run has until a team adds them:
  - `dream_quality/rules/code.no_nested_case`: `Lint.NoNestedCase`, a `case`
    more than `max_depth` levels deep.
  - `dream_quality/rules/code.no_error_discard`: `Lint.NoErrorDiscard`, in a
    `case` directly on a call, a pattern that drops the reason of an
    `Error`: `Error(_)`, `Error(_reason)`, or a `_` next to `Ok(..)` when
    no pattern names `Error`. A `case` on a name, and a module with its own
    `Error` or `Ok` constructor, get no report.
  - `dream_quality/rules/code.few_parameters`: `Functions.FewParameters`, a
    function with more than `max_unlabelled` parameters without a label.
  - `dream_quality/rules/names.no_module_prefix`: `Naming.NoModulePrefix`, a
    public function in `src` whose name starts with the last segment of the
    module path and has no `_to_`.
- `nolint` comments: a comment on its own line covers the next line of
  code, and a comment after code covers its own line. A stale, unknown,
  reasonless or duplicate suppression is an offense under the rule name
  `nolint`. A known name is the name of a rule of the run.
- The command line: text and JSON output (schema version 1, with the rules
  of the run, their settings, their why and their link), `--explain`,
  `--help`, and exit codes 0, 1 and 2. Diagnostics carry the line and the
  column where the parser stopped. In the text form each offense, each
  diagnostic and each part of `--explain` is one line: a line break shows
  as a space.
- `QualityError`, with `FileUnreadable`, `SourceUnparseable` and
  `PlaceOutsideFile`, mapped to `dream_errors.Error` by `to_dream_error`.
