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

Phase 1 ships three rules:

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

Exit codes: `0` clean, `1` offenses, `2` config, I/O, or parse failure.

## License

MIT. See [LICENSE.md](LICENSE.md).