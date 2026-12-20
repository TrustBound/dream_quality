<!-- dream_quality:start -->

## Exceptions

### Exceptions.NoReason

A nolint comment gives its reason after --.

**Why?** A reviewer can only check an exception that says why the rule does not hold here.

*A problem fails the check*

### Exceptions.UnknownRule

A nolint comment names a rule of the run.

**Why?** A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays.

*A problem fails the check*

### Exceptions.Repeated

A nolint comment does not repeat another for the same rule and line.

**Why?** Two reasons for one exception leave a reviewer to guess which one is true.

*A problem fails the check*

### Exceptions.Unused

A nolint comment covers a problem of its rule.

**Why?** When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.

*A problem fails the check*

## Lint

### Lint.NoNestedCase

Cases are nested at most `max_depth` levels deep.

**Why?** Each level adds a condition that the reader must remember. A function gives that condition a name.

❌ **Bad**

```gleam
// src/shop/cart.gleam
pub fn get_price(open: Bool, member: Bool) -> Int {
  case open {
    True ->
      case member {
        True -> 1
        False -> 2
      }
    False -> 0
  }
}
```

✅ **Good**

````gleam
// src/shop/cart.gleam
pub fn get_price(open: Bool, member: Bool) -> Int {
  case open, member {
    True, True -> 1
    True, False -> 2
    False, _ -> 0
  }
}

pub fn get_fence() -> String {
  "
```gleam
"
}
````

*A problem fails the check · `max_depth` is `1`*

More: <https://example.com/shop/nested-case>

## Functions

### Functions.FewParameters

A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.

*A problem is a warning · `max_unlabelled` is `2` · not in `test/**`*

### Functions.FewParametersInTests

A function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.

*A problem fails the check · `max_unlabelled` is `4` · only in `test/**`*

## Rules that are off

This repository does not ask for these: `Lint.NoPanic`.

<!-- dream_quality:end -->
