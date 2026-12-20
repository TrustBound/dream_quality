<!-- dream_quality:agents:start doc-agents -->

Follow these rules in each change to the package `doc-agents`. `gleam run -m our_standards` checks the first list.

- `Exceptions.NoReason`: A nolint comment gives its reason after --.
- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.
- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.
- `Exceptions.Unused`: A nolint comment covers a problem of its rule.
- `Lint.NoNestedCase`: Cases are nested at most `max_depth` levels deep. `max_depth` is `1`.
- `Functions.FewParameters`: A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record. `max_unlabelled` is `2`. Not in `test/**`. A problem is a warning.
- `Functions.FewParametersInTests`: A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record. `max_unlabelled` is `4`. Only in `test/**`.

<!-- dream_quality:agents:end doc-agents -->
