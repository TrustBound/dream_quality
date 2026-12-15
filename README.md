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
| `Lint.NoErrorDiscard` | Never discard errors. An `Error` pattern with an unbound payload loses the reason. |
| `Naming.NoModulePrefix` | The module is the namespace. `pool_open` in module `pool` fails. |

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