# Dream Quality 1.0.1 Release Notes

**Release Date:** Unreleased

## Key Highlights

When a target cannot be inspected, the CLI reports the path and the operating system's reason even outside a Gleam package.

## What's New

Discovery retains the target error while it looks for an enclosing package. If it finds a package, the file walk retries the target. If an ancestor manifest is unreadable, its error still stops discovery. No exception is needed for this path.

## Testing

On a Mac13,1 running macOS 27.2.1, all 3,558 tests passed and covered all 11,635 executable source lines.

The suite checks a link cycle inside a package and an overlong filename outside one. A clean run with the lines reporter exits successfully with empty standard output and error. Coverage includes all nine executable lines of the Erlang entry point.

## Upgrading

### Migration Guide

Update the development dependency to 1.0.1. Existing public APIs and the SARIF schema stay the same. A script that matched the missing-package message for an unreadable path should use the diagnostic for that path instead.

## Documentation

Read the [CLI and configuration guide](https://github.com/TrustBound/dream_quality/blob/1.0.1/docs/guides/configuration.md) or the [API reference](https://hexdocs.pm/dream_quality/1.0.1/).

## Community

[Report a problem](https://github.com/TrustBound/dream_quality/issues) or [ask a question](https://github.com/TrustBound/dream/discussions).
