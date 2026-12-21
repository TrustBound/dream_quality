# Choose the rules of your team

Your team wants standards that a tool checks, and nobody agrees yet on which ones. This guide tries one rule on your own code as a warning, so nothing fails. Then your team looks at real results, and decides to keep the rule, change it or drop it.

Dream Quality has no list of rules that you should use. It runs the rules that your team adds. Only the four rules that check the `nolint` comments are on from the start.

## Contents

- [Try one rule](#try-one-rule)
- [Decide with the results](#decide-with-the-results)
- [Try rules from a test](#try-rules-from-a-test)
- [Common pitfalls](#common-pitfalls)
- [Where to go next](#where-to-go-next)

## Try one rule

1. Pick a rule to try from [the list of all rules](../rules.md). Each one says when a team wants it and when a team does not. When your idea is not there, [write the rule](writing-rules.md).
2. Add the rule to the file that `init` wrote, `dev/our_standards.gleam`: import it, and add one `add_rule` line. This is the whole file after the change, with `no_nested_case` as a warning. Put your rule in its place.

### Start with one rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/init/one_rule.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_severity}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/severity.{Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_agent_document, set_baseline,
  set_document,
}

pub fn main() -> Nil {
  run_command_line(create_shop_standards())
}

/// The standards of the package, for `main`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))
  |> set_document("STANDARDS.md")
  |> set_baseline("standards_baseline")
  |> set_agent_document("AGENTS.md")
}
```

In this example, `src/price.gleam` holds a `case` three levels deep. `max_depth: 2` allows a `case` inside a `case`, so the rule reports the third one, on line 6.

### The code that the rule checks <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/rules/price.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
pub fn get_price(size: Int, color: Int, is_sale: Bool) -> Int {
  case size {
    1 ->
      case color {
        1 ->
          case is_sale {
            True -> 5
            False -> 10
          }
        _ -> 12
      }
    _ -> 20
  }
}
```

3. Run `gleam run -m our_standards` from the package root. You get a group for the rule, with one line for each place that it finds.

### A report of one rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/one_rule.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Lint.NoNestedCase, 1 warning
src/price.gleam:6:11: [Lint.NoNestedCase] case nested inside case, factor it into a helper

1 problem. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was not written, because the run found a problem that it does not have. Each of them is a warning, which does not fail the run. To accept them, run baseline record with each rule: Lint.NoNestedCase.
```

The first line names the rule, the count and the severity. Then each place has one line: the file, the line, the column, the rule and what to do. The last line gives the count. The rule is a warning, so the command still exits with code 0. The rest of the last line is about the files of the standards. The [baseline](baseline.md) records warnings too, so a warning that it does not have keeps it from being written, and the line names `baseline record` with the rule. When the rule finds nothing, you see the count, and the files of the standards are written:

### A report with nothing to fix <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/clean.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No problems. STANDARDS.md was updated. AGENTS.md was updated. standards_baseline was written.
```

## Decide with the results

Read some of the places together. Ask one question: is the code better when we change it?

1. **Yes, nearly always.** Keep the rule. Fix the places, then remove `set_severity(Warn)`. From then on, the rule fails the run. When the team cannot fix each place now, record them first: `gleam run -m our_standards -- baseline record Lint.NoNestedCase`. Then only a new place fails, as [the baseline guide](baseline.md#accept-the-problems-of-a-rule) shows.
2. **Yes, but not here.** Keep the rule and leave those files out with `set_exclude`, or write an [exception with a reason](exceptions.md) for one line.
3. **Only in the bad cases.** Change the setting. For example, a higher `max_depth` reports only the deepest code.
4. **No.** Remove the line. A rule that your team does not believe in makes people skip the report.

Then try the next rule, or stop. One rule is a complete set of standards.

## Try rules from a test

You can also run rules on one file from your own code, for example in a test. The errors of Dream Quality are of the package `dream_errors`, so add it first to name their type: `gleam add --dev dream_errors`.

### Run two rules on one file <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/lint_one_file.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_errors.{type Error}
import dream_quality.{
  type Problem, type QualityError, type RuleProblem, type ValidRules,
  run_rules_on_file, validate_rules,
}
import dream_quality/rules/code.{no_error_discard, no_nested_case}
import gleam/list
import gleam/result

/// The two rules of the run, checked one time before any file is read.
pub fn get_rules() -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([no_nested_case(max_depth: 1), no_error_discard()])
}

/// Runs the rules over one file and returns the rule of each problem, in
/// the order of the file.
pub fn get_rule_names_in_file(
  path: String,
  rules: ValidRules,
) -> Result(List(String), Error(QualityError)) {
  use report <- result.map(run_rules_on_file(path, rules))
  list.map(report.problems, get_rule)
}

fn get_rule(problem: Problem) -> String {
  problem.rule
}
```

`run_rules_on_file` reads the file, parses it, runs the rules that you give it, and applies the `nolint` comments of the file. It takes the rules as `ValidRules`, which only `validate_rules` makes, so check them one time before you read any file. The rules are all its settings: it does not read your standards module, and it reads no other file. It runs no rule that you do not give it, also not the four rules of the exceptions. Add them with `exceptions.get_exception_rules()` from `dream_quality/rules/exceptions` to check the comments too. An error is a `dream_errors.Error(QualityError)`, with `FileUnreadable`, `SourceUnparseable` or `PlaceOutsideFile` as its cause.

## Common pitfalls

- **All rules on the first day.** Many reports with no decision behind them help nobody. Add one rule at a time.
- **No rule at all.** A run with no rule that checks the code stops with exit code 2. It checked nothing, so it must not look like a success. The [configuration guide](configuration.md#a-run-with-no-rule-) shows its output.
- **Errors while you still decide.** A rule reports errors when you add it. Use `set_severity(Warn)` until your team agrees.
- **No reason in the standards.** In a year, nobody remembers why the rule is on. Write it down with `set_why`, and link your own page with `set_link`.

## Where to go next

- [All rules](../rules.md): what each one reports, with an example.
- [Writing rules](writing-rules.md): check a standard that no rule on the list checks.
- [Configuration and the command line](configuration.md): severities, files, CI and the output.
