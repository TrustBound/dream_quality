# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 0.1.x   | ✅ Active support  |

## What dream_standards Is

dream_standards is a linter for Gleam source. It reads the Gleam files and the `dream_standards.toml` of the package you point it at, and prints what it finds. It opens no connections, runs none of the code it reads, and writes no files.

## What dream_standards Is Responsible For

- **Reading**: it reads only the files under the paths you give it, or under the `paths` of the config.
- **Parsing**: source or config that it cannot parse is a diagnostic, not a crash of the run.
- **The output**: it prints paths, positions, rule names and messages. It does not print the source it read.

## What You Are Responsible For

- **The paths**: run it on the packages you mean to check.
- **Rules of your own**: a rule you write runs with the rights of the run. Review it like any other code.
- **The output**: paths in the output can show the layout of your machine. Treat CI logs that hold them like other logs.

## Reporting a Vulnerability

**Do not report security vulnerabilities through public GitHub issues.**

Email: **engineering@trustbound.ai**

### What to Include

- **Type of vulnerability**
- **Location** in dream_standards's code (file and function)
- **Steps to reproduce** with a minimal example
- **Impact**: what can an attacker do?
- **Proof of concept** if you have one

Report vulnerabilities in **dream_standards's code**, not in your application code or in a rule you wrote.

### What to Expect

1. **Acknowledgment** within 48 hours
2. **Assessment** within 7 days
3. **Fix** coordinated with you on timing
4. **Release** with a security advisory
5. **Credit** in the advisory, if you want it

## Known Non-Issues

These are not dream_standards vulnerabilities:

- An offense that a `nolint` comment or the config hides. That is a choice of the package.
- Behavior of a rule that you wrote yourself.

## Dependencies

- **gleam_stdlib**, **gleam_json**, **glance**, **glexer**, **dream_errors**, **simplifile**, **tom**

## Questions?

- **Security questions**: engineering@trustbound.ai
- **Other issues**: [GitHub Issues](https://github.com/TrustBound/dream_standards/issues)
- **General discussion**: [GitHub Discussions](https://github.com/TrustBound/dream/discussions)
