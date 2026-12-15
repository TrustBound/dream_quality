//// The nolint scanner: comment tokens in, suppressions out. glance discards
//// comments, but the lexer beneath it, glexer, does not, and its positions
//// are byte offsets, the same units as glance spans. So a suppression
//// anchors to a line without a second coordinate system, and suppressions
//// inside strings never count, because the scanner works on tokens, not on
//// blind line search.

import dream_standards/internal/byte
import gleam/list
import gleam/string
import glexer
import glexer/token.{CommentNormal}

/// One parsed nolint directive: the rule it suppresses, the byte and line
/// the comment sits on, and the reason that must accompany it.
pub type Suppression {
  Suppression(byte: Int, line: Int, rule: String, reason: String)
}

/// A dishonest suppression: an unknown rule name, a missing reason, or a
/// duplicate on the same line. Each is an offense of its own.
pub type Problem {
  Problem(byte: Int, line: Int, message: String)
}

/// The scan result: the valid suppressions and the problems, in source
/// order.
pub type Scan {
  Scan(suppressions: List(Suppression), problems: List(Problem))
}

/// Scan the source's comment tokens for nolint directives. The known rule
/// names decide which directives are valid; anything else is a problem. One
/// comment can carry several directives: `// nolint:A -- x nolint:B -- y`
/// suppresses both rules, and a repeated rule in one comment is a duplicate.
pub fn scan(source: String, known_rules: List(String)) -> Scan {
  list.fold(
    comment_directives(source),
    Scan(suppressions: [], problems: []),
    fn(acc, directive) {
      let #(text, byte) = directive
      // The first segment is what precedes the first directive; the rest are
      // the directives. A comment with no directive drops to an empty list.
      let segments = list.drop(string.split(text, "nolint:"), 1)
      list.fold(segments, acc, fn(scan_acc, segment) {
        directive_to_scan(source, known_rules, scan_acc, segment, byte)
      })
    },
  )
}

/// The normal comments in the source, with their byte offsets. Doc comments
/// and module comments are not nolint sites; the syntax is `//`.
fn comment_directives(source: String) -> List(#(String, Int)) {
  list.filter_map(glexer.lex(glexer.new(source)), fn(entry) {
    let #(token, position) = entry
    case token {
      CommentNormal(text) -> Ok(#(text, position.byte_offset))
      _ -> Error(Nil)
    }
  })
}

fn directive_to_scan(
  source: String,
  known_rules: List(String),
  acc: Scan,
  rest: String,
  byte: Int,
) -> Scan {
  let line = line_at_byte(source, byte)
  let #(rule, reason) = split_reason(rest)
  case list.contains(known_rules, rule) {
    False ->
      add_problem(
        acc,
        Problem(
          byte: byte,
          line: line,
          message: "unknown rule " <> rule <> " in nolint",
        ),
      )
    True ->
      case reason {
        "" ->
          add_problem(
            acc,
            Problem(
              byte: byte,
              line: line,
              message: "nolint needs a reason after --",
            ),
          )
        _ ->
          case
            list.any(acc.suppressions, fn(suppression) {
              suppression.line == line && suppression.rule == rule
            })
          {
            True ->
              add_problem(
                acc,
                Problem(
                  byte: byte,
                  line: line,
                  message: "duplicate nolint suppression for " <> rule,
                ),
              )
            False ->
              Scan(
                suppressions: list.append(acc.suppressions, [
                  Suppression(
                    byte: byte,
                    line: line,
                    rule: rule,
                    reason: reason,
                  ),
                ]),
                problems: acc.problems,
              )
          }
      }
  }
}

fn add_problem(acc: Scan, problem: Problem) -> Scan {
  Scan(
    suppressions: acc.suppressions,
    problems: list.append(acc.problems, [problem]),
  )
}

/// The directive body splits at the first `--`: the rule before it, the
/// reason after. No `--` means no reason, which is a problem, not a rule
/// named the whole rest.
fn split_reason(rest: String) -> #(String, String) {
  case string.split_once(rest, "--") {
    Ok(#(rule_part, reason_part)) -> #(
      string.trim(rule_part),
      string.trim(reason_part),
    )
    Error(Nil) -> #(string.trim(rest), "")
  }
}

/// The 1-based line a byte offset sits on: the prefix before the byte holds
/// one fewer newlines than the line number, and slicing by bytes matches the
/// engine's position contract.
fn line_at_byte(source: String, byte: Int) -> Int {
  list.length(string.split(byte.slice_utf8(source, 0, byte), "\n"))
}
