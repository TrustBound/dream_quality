# dream_standards

The linter for the Dream ecosystem. It parses Gleam source with
[glance](https://hexdocs.pm/glance), runs the Dream coding standards over it
as data plus functions, and reports offenses with file, line, column, rule,
and severity.

It is the Dream answer to RuboCop:

* A full tool, not a thin layer. It owns its engine.
* No embedded DSL. Config is a TOML data file. A rule is a Gleam value: a
  record of metadata plus a check function.
* Every rule links back to the prose it enforces in the
  [Dream standards](https://github.com/TrustBound/dream/blob/release/3.0.0/docs/).

## Rules

Phase 1 ships four rules:

| Rule | Standard |
| --- | --- |
| `Lint.NoNestedCase` | Factor a nested `case` into a helper. |
| `Lint.NoErrorDiscard` | Never swallow a failure. An `Error` pattern with an unbound payload and a `Nil` body drops the reason entirely. |
| `Lint.NoErrorReasonDiscard` | Never discard the reason. An `Error` clause that recovers with a value must bind the payload or pass the reason up. |
| `Naming.NoModulePrefix` | The module is the namespace. `pool_open` in module `pool` fails. |

Both Error rules cover `Error` patterns in case-clause alternatives, at any
depth: tuple patterns, list patterns, as patterns, nested variants, and case
subjects. They match on the constructor's name, so a custom one-payload
constructor named `Error` is flagged too. Each repo sets its own severity or
turns either rule off in `dream_standards.toml`.

## Usage

Add it as a dev dependency:

```toml
[dev-dependencies]
dream_standards = ">= 0.1.0 and < 0.2.0"
```

Then run the gate:

```console
gleam run -m dream_standards -- src test
```

`--help` (or `-h`) prints the usage. `--json` switches the output to the
JSON form: schema version, diagnostics, and offenses. In the human form,
each offense line shows the rule and its severity:

```text
src/pool.gleam:1:1: [Naming.NoModulePrefix: error] the function name repeats the module segment pool
```

## Configuration

`dream_standards.toml` at the package root configures the run:

```toml
[standards]
paths = ["src", "test"]
exclude = ["test/fixtures/**"]
warn_fails = false

[standards.Lint.NoErrorDiscard]
severity = "off"
```

* `paths`: the directories and files to lint when the command line names no
  paths.
* `exclude`: glob patterns, relative to the package root, that keep files
  out of the run.
* `warn_fails`: whether a warning counts toward the exit code. The default
  is `false`: a run with only warnings exits `0`.
* Per department and per rule, `severity` (`"error"`, `"warn"`, or `"off"`)
  and `exclude` globs.

Exit codes: `0` clean, or only warnings with `warn_fails` off; `1`
offenses, or warnings with `warn_fails` on; `2` config, I/O, or parse
failure.

## License

MIT. See [LICENSE.md](LICENSE.md).