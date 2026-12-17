//// The arguments of the command line: the word, the flags and the paths.
//// A flag that the tool does not know is an error, never a path, and a
//// value flag keeps each value that it gets, so a second value is an error
//// and not a silent choice.

import gleam/int
import gleam/list
import gleam/result
import gleam/string

/// The parsed command line: the word `explain` with its rule names, the
/// switches, the values of `--only` and `--reporter`, and the paths. A
/// value flag keeps each value that it got, so a second one is an error
/// and not a silent choice.
pub type Parsed {
  Parsed(
    explain: Bool,
    names: List(String),
    help: Bool,
    quiet: Bool,
    exceptions: Bool,
    times: Bool,
    only: List(String),
    reporters: List(String),
    paths: List(String),
    fix: Bool,
    unsafe: Bool,
    show: Bool,
    allow_uncommitted: Bool,
    rules: List(String),
  )
}

/// Splits the arguments at the first `--`, then parses the word and the
/// flags. A flag that is not the tool's is an error, not a silently ignored
/// argument. With the word `explain`, the plain arguments before the
/// separator are rule names.
pub fn parse_arguments(arguments: List(String)) -> Result(Parsed, String) {
  let #(before, after) = parse_separator(arguments)
  use <- refuse_init(before)
  let #(explain, fix, flags) = case before {
    ["explain", ..rest] -> #(True, False, rest)
    ["fix", ..rest] -> #(False, True, rest)
    _ -> #(False, False, before)
  }
  use parsed <- result.try(parse_flags(
    flags,
    Parsed(..empty_parsed, explain:, fix:),
  ))
  let parsed = case explain {
    True -> Parsed(..parsed, names: parsed.paths, paths: after)
    False -> Parsed(..parsed, paths: list.append(parsed.paths, after))
  }
  check_parsed(parsed)
}

/// `init` belongs to `gleam run -m dream_quality`, which has no standards
/// yet. The module of a package already has its standards.
fn refuse_init(
  before: List(String),
  next: fn() -> Result(Parsed, String),
) -> Result(Parsed, String) {
  case before {
    ["init", ..] ->
      Error(
        "init writes the first standards of a package, and starts with gleam run -m dream_quality -- init",
      )
    _ -> next()
  }
}

const empty_parsed =
  Parsed(
    explain: False,
    names: [],
    help: False,
    quiet: False,
    exceptions: False,
    times: False,
    only: [],
    reporters: [],
    paths: [],
    fix: False,
    unsafe: False,
    show: False,
    allow_uncommitted: False,
    rules: [],
  )

/// The arguments before the first `--`, and after it.
pub fn parse_separator(
  arguments: List(String),
) -> #(List(String), List(String)) {
  case arguments {
    [] -> #([], [])
    ["--", ..rest] -> #([], rest)
    [first, ..rest] -> {
      let #(before, after) = parse_separator(rest)
      #([first, ..before], after)
    }
  }
}

/// The flags. The switches set their field, `--only=` and `--reporter=`
/// keep their value, a bare argument is a path, and anything else starting
/// with a dash is an unknown option: an option is never a path. The lists
/// gather in reverse and turn around at the end.
fn parse_flags(
  arguments: List(String),
  parsed: Parsed,
) -> Result(Parsed, String) {
  case arguments {
    [] ->
      Ok(
        Parsed(
          ..parsed,
          paths: list.reverse(parsed.paths),
          only: list.reverse(parsed.only),
          reporters: list.reverse(parsed.reporters),
          rules: list.reverse(parsed.rules),
        ),
      )
    ["--exceptions", ..rest] ->
      parse_flags(rest, Parsed(..parsed, exceptions: True))
    ["--quiet", ..rest] -> parse_flags(rest, Parsed(..parsed, quiet: True))
    ["--times", ..rest] -> parse_flags(rest, Parsed(..parsed, times: True))
    ["--unsafe", ..rest] -> parse_flags(rest, Parsed(..parsed, unsafe: True))
    ["--show", ..rest] -> parse_flags(rest, Parsed(..parsed, show: True))
    ["--allow-uncommitted", ..rest] ->
      parse_flags(rest, Parsed(..parsed, allow_uncommitted: True))
    ["--rule=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, rules: [name, ..parsed.rules]))
    ["--rule", ..] -> Error(rule_needs_name)
    ["--help", ..rest] | ["-h", ..rest] ->
      parse_flags(rest, Parsed(..parsed, help: True))
    ["--only=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, only: [name, ..parsed.only]))
    ["--reporter=" <> name, ..rest] ->
      parse_flags(rest, Parsed(..parsed, reporters: [name, ..parsed.reporters]))
    ["--only", ..] -> Error(only_needs_name)
    ["--reporter", ..] -> Error(reporter_needs_name)
    [first, ..rest] -> parse_plain_argument(first, rest, parsed)
  }
}

const only_needs_name =
  "--only needs a rule name after =, such as --only=Lint.NoNestedCase"

const rule_needs_name =
  "--rule needs a rule name after =, such as --rule=Modules.Order"

const reporter_needs_name =
  "--reporter needs a name after =, such as --reporter=agent"

/// One argument that is not a flag: an option is an error, anything else is
/// a path.
fn parse_plain_argument(
  first first: String,
  rest rest: List(String),
  parsed parsed: Parsed,
) -> Result(Parsed, String) {
  case string.starts_with(first, "-") {
    True -> Error("unknown option: " <> first)
    False -> parse_flags(rest, Parsed(..parsed, paths: [first, ..parsed.paths]))
  }
}

/// The flags must make sense together. `--help` answers with the usage
/// text whatever else is there.
fn check_parsed(parsed: Parsed) -> Result(Parsed, String) {
  case parsed.help {
    True -> Ok(parsed)
    False -> {
      use _ <- result.try(check_explain(parsed))
      use _ <- result.try(check_fix(parsed))
      use _ <- result.try(check_values(
        parsed.only,
        flag: "--only can name one rule",
        empty: only_needs_name,
      ))
      use _ <- result.try(check_values(
        parsed.reporters,
        flag: "--reporter can name one reporter",
        empty: reporter_needs_name,
      ))
      Ok(parsed)
    }
  }
}

/// `explain` prints one rule, so it takes one name, and no flag or path.
fn check_explain(parsed: Parsed) -> Result(Nil, String) {
  let has_flag =
    parsed.quiet
    || parsed.exceptions
    || parsed.times
    || parsed.only != []
    || parsed.reporters != []
    || parsed.paths != []
  case parsed.explain, parsed.names, has_flag {
    False, _, _ -> Ok(Nil)
    True, _, True -> Error("explain takes one rule name, and no flag or path")
    True, [], False ->
      Error("explain needs a rule name, such as explain Lint.NoNestedCase")
    True, [_], False -> Ok(Nil)
    True, _, False -> Error("explain takes one rule name")
  }
}

/// The flags of `fix` go only with `fix`. A rule name is not empty, and
/// `fix` takes `--rule` in place of `--only`.
fn check_fix(parsed: Parsed) -> Result(Nil, String) {
  let has_fix_flag =
    parsed.unsafe
    || parsed.show
    || parsed.allow_uncommitted
    || parsed.rules != []
  let empty_rule = list.contains(parsed.rules, "")
  case parsed.fix, has_fix_flag, parsed.only, empty_rule {
    False, True, _, _ ->
      Error(
        "--unsafe, --show, --allow-uncommitted and --rule go only with the word fix",
      )
    True, _, [_, ..], _ -> Error("fix takes --rule=<name> in place of --only")
    _, _, _, True -> Error(rule_needs_name)
    _, _, _, False -> Ok(Nil)
  }
}

/// A value flag names one thing, and the value is not empty.
fn check_values(
  values values: List(String),
  flag flag: String,
  empty empty: String,
) -> Result(Nil, String) {
  case values {
    [] -> Ok(Nil)
    [""] -> Error(empty)
    [_] -> Ok(Nil)
    _ ->
      Error(
        flag
        <> ", and it is given "
        <> int.to_string(list.length(values))
        <> " times",
      )
  }
}
