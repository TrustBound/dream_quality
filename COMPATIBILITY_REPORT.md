# Dependency Compatibility Analysis Report

Rangefinder ran `gleam build` with development dependencies. The search ran 28 builds, including the combined minimum. These results describe compilation only.

**Project**: `.`
**Generated**: 2026-12-22
**Duration**: 1m 53s

## Summary

| Metric              | Value                         |
|---------------------|-------------------------------|
| Packages analyzed   | 10                            |
| Full range found    | 10                            |
| Partial range found | 0                             |
| No range found      | 0                             |
| Skipped             | 0                             |
| Versions available     | 251                           |
| Single dependency builds | 27 |
| Combined minimum builds | 1 |
| Resolution conflicts before compilation | 6 |

## Build configuration

**Build command**
  - `gleam build`

**Include dev dependencies**: Yes
**Excluded packages**: None
**Resolve only**: No

## The combined minimum build passed

All ten minimum versions compiled together.

**Resolved versions at minimums**:

| Package        | Version |
|----------------|---------|
| dream_errors   | 2.0.0   |
| dream_snippets | 1.0.0   |
| dream_test     | 3.1.0   |
| glance         | 7.0.0   |
| gleam_json     | 3.0.2   |
| gleam_regexp   | 1.0.0   |
| gleam_stdlib   | 1.0.0   |
| glexer         | 2.4.0   |
| simplifile     | 2.7.0   |
| tom            | 2.0.2   |

## Earlier versions

The following minimums can be lowered based on compilation.

| Package      | Current Min | Discovered Min | Versions Gained |
|--------------|-------------|----------------|-----------------|
| glance       | 7.0.1       | **7.0.0**      | +1              |
| tom          | 2.1.0       | **2.0.2**      | +1              |
| gleam_regexp | 1.1.0       | **1.0.0**      | +1              |

## Recommended gleam.toml

Keep the runtime and development requirements in their respective sections of `gleam.toml`.

### Runtime dependencies <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/gleam.toml#L15-L22"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
[dependencies]
gleam_stdlib = ">= 1.0.0 and < 2.0.0"
gleam_json = ">= 3.0.2 and < 4.0.0"
glance = ">= 7.0.0 and < 8.0.0"
glexer = ">= 2.4.0 and < 3.0.0"
dream_errors = ">= 2.0.0 and < 3.0.0"
simplifile = ">= 2.7.0 and < 3.0.0"
tom = ">= 2.0.2 and < 3.0.0"
```

### Development dependencies <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/gleam.toml#L24-L27"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```toml
[dev-dependencies]
dream_snippets = ">= 1.0.0 and < 2.0.0"
dream_test = ">= 3.1.0 and < 4.0.0"
gleam_regexp = ">= 1.0.0 and < 2.0.0"
```

## Bottleneck Analysis

The [constraint matrix](CONSTRAINT_ANALYSIS.md) identifies the packages responsible for each lower bound.

- **gleam_json**: Minimum >= 3.0.2 (forced by: dream_test)
- **gleam_stdlib**: Minimum >= 1.0.0 (forced by: dream_errors, dream_snippets)
- **glexer**: Minimum >= 2.0.0 (forced by: glance)
- **simplifile**: Minimum >= 2.4.0 (forced by: dream_snippets)
- **tom**: Minimum >= 2.0.2 (forced by: dream_snippets)
- **gleam_regexp**: Minimum >= 1.0.0 (forced by: dream_test)

## Individual dependency builds

The input column records the original requirement. Builds count the individual pins that reached the compiler, including failed builds. The minimum and maximum columns give the endpoints that compiled. Available versions include releases the search did not need to try.

| Package        | Input constraint   | Lowest | Highest | Available | Builds | Status |
|----------------|----------------------|--------|---------|-----------|--------|--------|
| dream_errors | >= 2.0.0 and < 3.0.0 | 2.0.0 | 2.0.0 | 2 | 2 | ✅ |
| glance | >= 7.0.1 and < 8.0.0 | 7.0.0 | 7.0.1 | 31 | 5 | ✅ |
| gleam_json | >= 3.0.0 and < 4.0.0 | 3.0.2 | 3.1.0 | 18 | 2 | ✅ |
| gleam_stdlib | >= 1.0.0 and < 2.0.0 | 1.0.0 | 1.3.2 | 106 | 2 | ✅ |
| glexer | >= 2.0.0 and < 3.0.0 | 2.4.0 | 2.5.0 | 21 | 2 | ✅ |
| simplifile | >= 2.7.0 and < 3.0.0 | 2.7.0 | 2.7.0 | 45 | 4 | ✅ |
| tom | >= 2.1.0 and < 3.0.0 | 2.0.2 | 2.1.0 | 12 | 2 | ✅ |
| dream_snippets | >= 1.0.0 and < 2.0.0 | 1.0.0 | 1.0.0 | 1 | 1 | ✅ |
| dream_test | >= 3.1.0 and < 4.0.0 | 3.1.0 | 3.1.0 | 12 | 5 | ✅ |
| gleam_regexp | >= 1.1.0 and < 2.0.0 | 1.0.0 | 1.1.1 | 3 | 2 | ✅ |

## Resolved Dependencies at Boundaries

The following lists give the direct Hex versions resolved at each endpoint.

### dream_errors

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### glance

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.0
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### gleam_json

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.0.2
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### gleam_stdlib

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.0.0
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### glexer

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.4.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### simplifile

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### tom

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.0.2

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### dream_snippets

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### dream_test

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

### gleam_regexp

**At lowest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.0.0
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

**At highest**:
  - dream_errors: 2.0.0
  - dream_snippets: 1.0.0
  - dream_test: 3.1.0
  - glance: 7.0.1
  - gleam_json: 3.1.0
  - gleam_regexp: 1.1.1
  - gleam_stdlib: 1.3.2
  - glexer: 2.5.0
  - simplifile: 2.7.0
  - tom: 2.1.0

## Reproduction

Rangefinder used Gleam 1.19.2 with development dependencies included. Run `gleam run -m dream_rangefinder -- --project <checkout> --include-dev-deps --test-command "gleam build"` from the Rangefinder checkout. The measured release commit was `49a09a60e95cbf395a69133853cd1e725bf42184`. The versions available on Hex can change.

Check the combined minimums with a fresh build. An incremental compilation can reuse a module that disappeared when a dependency changed.
