<!-- dream_quality:agents:start doc-agents -->

Follow these rules in each change to the package `doc-agents`. `gleam run -m our_standards` checks the first list.

- `Exceptions.NoReason`: A nolint comment gives its reason after --.
- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.
- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.
- `Exceptions.Unused`: A nolint comment covers a problem of its rule.
- `Lint.NoNestedCase`: Factor a nested case into a helper. `max_depth` is `1`.
- `Functions.FewParameters`: A function with many parameters labels them, or takes a record. `max_unlabelled` is `2`. Not in `test/**`. A problem is a warning.
- `Functions.FewParametersInTests`: A function with many parameters labels them, or takes a record. `max_unlabelled` is `4`. Only in `test/**`.

<!-- dream_quality:agents:end doc-agents -->
