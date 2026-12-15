//// The deliberately small glob language: literal path prefixes, `*` within
//// one segment, `**` across segments. No negation, no character classes, no
//// escaping. A segment with `*` in it is anchored: the pattern's first part
//// must start the segment, its last part must end the segment, and the
//// middle parts must occur in order between them. A segment without `*`
//// matches only itself, so an empty segment matches only an empty segment.
//// Every failed (pattern, path) state is memoized, so several `**` segments
//// cannot backtrack exponentially.

import gleam/list
import gleam/string

/// One matching state: the pattern segments left and the path segments left.
/// A state that failed once is remembered and never walked again.
type State {
  State(pattern: List(String), path: List(String))
}

/// Does the pattern match the path? Both are slash-separated relative paths.
pub fn matches(pattern: String, path: String) -> Bool {
  match_with_memo(string.split(pattern, "/"), string.split(path, "/"), []).0
}

/// The match and the memo grown along the way: a state already known to fail
/// is False without re-walking it.
fn match_with_memo(
  pattern: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case
    list.any(memo, fn(entry) { entry.pattern == pattern && entry.path == path })
  {
    True -> #(False, memo)
    False -> attempt(pattern, path, memo)
  }
}

/// One state: an empty pattern matches an empty path; a `**` stands for any
/// number of whole segments; anything else is one anchored segment against
/// one path segment.
fn attempt(
  pattern: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case pattern {
    [] -> #(list.is_empty(path), memo)
    [first, ..rest] -> dispatch(first, pattern, rest, path, memo)
  }
}

fn dispatch(
  first: String,
  pattern: List(String),
  rest: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case first {
    "**" -> double_star(pattern, rest, path, memo)
    segment -> literal(pattern, segment, rest, path, memo)
  }
}

/// One literal pattern segment against one path segment, then the rest. A
/// failure remembers the state, so a later `**` cannot re-walk it.
fn literal(
  pattern: List(String),
  segment: String,
  rest: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case path {
    [] -> #(False, [State(pattern: pattern, path: path), ..memo])
    [path_first, ..path_rest] ->
      continue_literal(pattern, segment, rest, path_first, path_rest, memo)
  }
}

fn continue_literal(
  pattern: List(String),
  segment: String,
  rest: List(String),
  path_first: String,
  path_rest: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case segment_matches(segment, path_first) {
    True -> match_with_memo(rest, path_rest, memo)
    False -> #(False, [
      State(pattern: pattern, path: [path_first, ..path_rest]),
      ..memo
    ])
  }
}

/// `**` stands for any number of whole segments. Zero segments: the rest of
/// the pattern matches the path as it stands. One or more: consume one
/// segment and try the same pattern again on the shorter path. The memo keeps
/// each (pattern, path) pair from being walked twice, so several `**` in one
/// pattern cannot backtrack exponentially.
fn double_star(
  pattern: List(String),
  rest: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case match_with_memo(rest, path, memo) {
    #(True, memo_zero) -> #(True, memo_zero)
    #(False, memo_zero) -> consume_step(pattern, rest, path, memo_zero)
  }
}

/// The consume step: the same pattern on the path without its first segment.
/// When both branches fail, the state is remembered as a failure.
fn consume_step(
  pattern: List(String),
  rest: List(String),
  path: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case path {
    [] -> #(False, memo)
    [_, ..path_rest] -> continue_consuming(pattern, rest, path, path_rest, memo)
  }
}

fn continue_consuming(
  pattern: List(String),
  rest: List(String),
  path: List(String),
  path_rest: List(String),
  memo: List(State),
) -> #(Bool, List(State)) {
  case match_with_memo(list.prepend(rest, "**"), path_rest, memo) {
    #(True, memo_after) -> #(True, memo_after)
    #(False, memo_after) -> #(False, [
      State(pattern: pattern, path: path),
      ..memo_after
    ])
  }
}

/// One pattern segment against one path segment, anchored at both ends. A
/// pattern without `*` matches only itself, so an empty segment matches only
/// an empty segment and `pool` does not match `xpoolx`. A pattern with stars
/// is anchored: the part before the first star starts the segment, the part
/// after the last star ends it, and the parts between occur in order in the
/// region between them.
fn segment_matches(pattern: String, segment: String) -> Bool {
  case string.split_once(pattern, "*") {
    Error(Nil) -> segment == pattern
    Ok(#(first, rest)) -> anchored(first, rest, segment)
  }
}

/// The pattern has at least one star. The part before the first star starts
/// the segment. The rest either holds a single last part (no more stars) or
/// more middle parts before the last.
fn anchored(first: String, rest: String, segment: String) -> Bool {
  case string.split_once(rest, "*") {
    Error(Nil) -> anchored_ends(first, [], rest, segment)
    Ok(#(middle, tail)) -> collect_middles(first, [middle], tail, segment)
  }
}

/// Walk the tail until it holds no more stars; the tail is then the segment's
/// last part, and the middles collected along the way occur in order between.
fn collect_middles(
  first: String,
  middles: List(String),
  tail: String,
  segment: String,
) -> Bool {
  case string.split_once(tail, "*") {
    Error(Nil) -> anchored_ends(first, list.reverse(middles), tail, segment)
    Ok(#(middle, next_tail)) ->
      collect_middles(first, [middle, ..middles], next_tail, segment)
  }
}

/// The anchors fit: the segment starts with the first part, ends with the
/// last part, and the middle parts occur in order in the region between.
fn anchored_ends(
  first: String,
  middles: List(String),
  last: String,
  segment: String,
) -> Bool {
  case
    #(
      string.starts_with(segment, first),
      string.ends_with(segment, last),
      region_between(first, last, segment),
    )
  {
    #(True, True, Ok(region)) -> parts_in_order(middles, region)
    #(_, _, _) -> False
  }
}

/// The region between the anchor parts: everything after the first part and
/// before the last. A negative length means the anchors overlap, and the
/// segment does not fit.
fn region_between(
  first: String,
  last: String,
  segment: String,
) -> Result(String, Nil) {
  let middle_length =
    string.length(segment) - string.length(first) - string.length(last)
  case middle_length >= 0 {
    True ->
      Ok(string.slice(
        from: segment,
        at_index: string.length(first),
        length: middle_length,
      ))
    False -> Error(Nil)
  }
}

/// The parts occur in order as substrings of the region, each after the one
/// before it.
fn parts_in_order(parts: List(String), region: String) -> Bool {
  case parts {
    [] -> True
    [first, ..rest] -> split_and_continue(first, rest, region)
  }
}

fn split_and_continue(
  first: String,
  rest: List(String),
  region: String,
) -> Bool {
  case string.split(region, first) {
    // The part does not occur at all.
    [_only] -> False
    // Everything after the first occurrence continues the match.
    more -> parts_in_order(rest, string.join(list.drop(more, 1), first))
  }
}
