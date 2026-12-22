# Constraint Matrix Analysis

## What Each Package Requires

This table shows the version constraints each package places on shared dependencies.

| Package (version)            | dream_errors | glance | gleam_json | gleam_stdlib | glexer   | simplifile | tom      | dream_snippets | dream_test | gleam_regexp |
|------------------------------|--------------|--------|------------|--------------|----------|------------|----------|----------------|------------|--------------|
| dream_errors (2.0.0)         | -            | -      | -          | >= 1.0.0     | -        | -          | -        | -              | -          | -            |
| glance (7.0.1)               | -            | -      | -          | >= 0.28.0    | >= 2.0.0 | -          | -        | -              | -          | -            |
| gleam_json (3.1.0)           | -            | -      | -          | >= 0.51.0    | -        | -          | -        | -              | -          | -            |
| gleam_stdlib (1.3.2)         | -            | -      | -          | -            | -        | -          | -        | -              | -          | -            |
| glexer (2.5.0)               | -            | -      | -          | >= 0.43.0    | -        | -          | -        | -              | -          | -            |
| simplifile (2.7.0)           | -            | -      | -          | >= 0.34.0    | -        | -          | -        | -              | -          | -            |
| tom (2.1.0)                  | -            | -      | -          | >= 0.53.0    | -        | -          | -        | -              | -          | -            |
| dream_snippets (1.0.0) [dev] | -            | -      | -          | >= 1.0.0     | -        | >= 2.4.0   | >= 2.0.2 | -              | -          | -            |
| dream_test (3.1.0) [dev]     | -            | -      | >= 3.0.2   | >= 0.60.0    | -        | -          | -        | -              | -          | >= 1.0.0     |
| gleam_regexp (1.1.1) [dev]   | -            | -      | -          | >= 0.34.0    | -        | -          | -        | -              | -          | -            |

## Bottleneck Analysis

Rangefinder identified the following lower bounds in the dependency versions shown above.

- **gleam_json**: Minimum >= 3.0.2 (forced by: dream_test)
- **gleam_stdlib**: Minimum >= 1.0.0 (forced by: dream_errors, dream_snippets)
- **glexer**: Minimum >= 2.0.0 (forced by: glance)
- **simplifile**: Minimum >= 2.4.0 (forced by: dream_snippets)
- **tom**: Minimum >= 2.0.2 (forced by: dream_snippets)
- **gleam_regexp**: Minimum >= 1.0.0 (forced by: dream_test)

## Interpretation

- If you want to support older versions of a dependency, you need to also
  support older versions of the packages that force it higher.
- Packages marked with `-` don't have a direct dependency on that column's package.
- Packages marked with `[dev]` are dev-dependencies.
