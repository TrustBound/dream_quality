//// Optional rules about Erlang files, such as the foreign functions of a
//// Gleam package. No rule is on until a team adds it to its standards.

import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts, OnTexts,
  create_rule, create_text_span_finding, get_text, get_text_files,
}
import dream_quality/internal/syntax/erlang_tokens.{
  type Token, Mark, Word, get_form_starts, parse_erlang_tokens,
}
import glance.{Span}
import gleam/list.{any, filter_map, flat_map, reverse}
import gleam/string.{starts_with}

/// The message for `fun(X) -> ... end`.
const anonymous_message =
  "this is an anonymous function: write a named function, and pass it with fun name/arity"

/// The message for `fun Loop(X) -> ... end`.
const named_message =
  "this is an anonymous function with a name: write a named function, and pass it with fun name/arity"

/// The first letters of an Erlang variable that the rule knows. A variable
/// can also start with a capital outside ASCII, and then the rule misses it.
const capitals = [
  "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P",
  "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "_",
]

/// Makes the rule `Erlang.NoAnonymousFun`: an Erlang file has an anonymous
/// function, `fun(X) -> ... end`, or one with a name for itself,
/// `fun Loop(X) -> ... end`.
///
/// Returns the rule. It has no setting. It reads each `.erl` file of the
/// package. A reference to a named function, as `fun format_name/1` or
/// `fun lists:reverse/1`, is correct. The rule skips each attribute, as
/// `-spec` and `-define`, because a type such as `fun((A) -> B)` is there.
/// So a macro that holds an anonymous function gets no report. The rule
/// stops at the first sigil or triple-quoted string of a file, because
/// their text can hold any character.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/rules/no_anonymous_fun.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/erlang.{no_anonymous_fun}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team that writes named functions in Erlang too.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(no_anonymous_fun())
/// }
/// ```
pub fn no_anonymous_fun() -> Rule {
  create_rule(
    name: "Erlang.NoAnonymousFun",
    description: "Erlang code passes named functions, not anonymous ones.",
    check: OnTexts(paths: ["**/*.erl"], find: find_anonymous_funs),
  )
}

fn find_anonymous_funs(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_file_funs)
}

fn find_file_funs(file: TextFile) -> List(Finding) {
  get_text(file)
  |> parse_erlang_tokens
  |> get_form_starts
  |> flat_map(get_form_funs)
  |> filter_map(create_fun_finding(file, _))
}

/// The tokens of one form, when the form is a function and not an
/// attribute. An attribute starts with `-`.
fn get_form_funs(form: List(Token)) -> List(List(Token)) {
  case form {
    [Mark("-", _), ..] -> []
    _ -> get_tails(form, [])
  }
}

/// Each tail of the list, from the longest, so that each token can be read
/// with the tokens after it.
fn get_tails(
  tokens: List(Token),
  tails: List(List(Token)),
) -> List(List(Token)) {
  case tokens {
    [] -> reverse(tails)
    [_, ..rest] -> get_tails(rest, [tokens, ..tails])
  }
}

/// A finding when the tokens start with an anonymous function: `fun (`, or
/// `fun` with a variable and `(`.
fn create_fun_finding(
  file: TextFile,
  tokens: List(Token),
) -> Result(Finding, Nil) {
  case tokens {
    [Word("fun", _, start), Mark("(", _), ..] ->
      Ok(create_finding(file, start:, message: anonymous_message))
    [Word("fun", _, start), Word(name, _, _), Mark("(", _), ..] ->
      create_named_finding(file, start:, name:)
    _ -> Error(Nil)
  }
}

/// A finding when the name after `fun` is a variable, as in
/// `fun Loop(X) -> ... end`. A variable starts with a capital or `_`.
fn create_named_finding(
  file: TextFile,
  start start: Int,
  name name: String,
) -> Result(Finding, Nil) {
  case is_variable(name) {
    True -> Ok(create_finding(file, start:, message: named_message))
    False -> Error(Nil)
  }
}

fn is_variable(name: String) -> Bool {
  any(capitals, starts_with(name, _))
}

fn create_finding(
  file: TextFile,
  start start: Int,
  message message: String,
) -> Finding {
  create_text_span_finding(file, at: Span(start:, end: start + 3), message:)
}
