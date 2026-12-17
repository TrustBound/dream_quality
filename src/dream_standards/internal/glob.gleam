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
pub fn is_match(pattern: String, path: String) -> Bool {
  match_with_memo(string.split(pattern, "/"), string.split(path, "/"), []).0
}

/// The match and the memo grown along the way: a state already known to fail
/// is False without re-walking it.
fn match_with_memo(
  pattern pattern: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case list.contains(memo, State(pattern:, path:)) {
    True -> #(False, memo)
    False -> match_state(pattern, path, memo)
  }
}

/// One state: an empty pattern matches an empty path; a `**` stands for any
/// number of whole segments; anything else is one anchored segment against
/// one path segment.
fn match_state(
  pattern pattern: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case pattern {
    [] -> #(list.is_empty(path), memo)
    [first, ..rest] -> match_segment_kind(first, pattern, rest, path, memo)
  }
}

fn match_segment_kind(
  first first: String,
  pattern pattern: List(String),
  rest rest: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case first {
    "**" -> match_double_star(pattern, rest, path, memo)
    segment -> match_literal(pattern, segment, rest, path, memo)
  }
}

/// One literal pattern segment against one path segment, then the rest. A
/// failure remembers the state, so a later `**` cannot re-walk it.
fn match_literal(
  pattern pattern: List(String),
  segment segment: String,
  rest rest: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case path {
    [] -> #(False, [State(pattern: pattern, path: path), ..memo])
    [path_first, ..path_rest] ->
      match_literal_rest(pattern, segment, rest, path_first, path_rest, memo)
  }
}

fn match_literal_rest(
  pattern pattern: List(String),
  segment segment: String,
  rest rest: List(String),
  path_first path_first: String,
  path_rest path_rest: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case is_segment_match(segment, path_first) {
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
fn match_double_star(
  pattern pattern: List(String),
  rest rest: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case match_with_memo(rest, path, memo) {
    #(True, memo_zero) -> #(True, memo_zero)
    #(False, memo_zero) -> match_after_consuming(pattern, rest, path, memo_zero)
  }
}

/// The consume step: the same pattern on the path without its first segment.
/// When both branches fail, the state is remembered as a failure.
fn match_after_consuming(
  pattern pattern: List(String),
  rest rest: List(String),
  path path: List(String),
  memo memo: List(State),
) -> #(Bool, List(State)) {
  case path {
    [] -> #(False, memo)
    [_, ..path_rest] -> match_consumed(pattern, rest, path, path_rest, memo)
  }
}

fn match_consumed(
  pattern pattern: List(String),
  rest rest: List(String),
  path path: List(String),
  path_rest path_rest: List(String),
  memo memo: List(State),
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
fn is_segment_match(pattern: String, segment: String) -> Bool {
  case string.split_once(pattern, "*") {
    Error(Nil) -> segment == pattern
    Ok(#(first, rest)) -> is_anchored_match(first, rest, segment)
  }
}

/// The pattern has at least one star. The part before the first star starts
/// the segment. The rest either holds a single last part (no more stars) or
/// more middle parts before the last.
fn is_anchored_match(
  first first: String,
  rest rest: String,
  segment segment: String,
) -> Bool {
  case string.split_once(rest, "*") {
    Error(Nil) -> is_anchors_fit(first, [], rest, segment)
    Ok(#(middle, tail)) ->
      is_anchored_with_middles(first, [middle], tail, segment)
  }
}

/// Walk the tail until it holds no more stars; the tail is then the segment's
/// last part, and the middles collected along the way occur in order between.
fn is_anchored_with_middles(
  first first: String,
  middles middles: List(String),
  tail tail: String,
  segment segment: String,
) -> Bool {
  case string.split_once(tail, "*") {
    Error(Nil) -> is_anchors_fit(first, list.reverse(middles), tail, segment)
    Ok(#(middle, next_tail)) ->
      is_anchored_with_middles(first, [middle, ..middles], next_tail, segment)
  }
}

/// The anchors fit: the segment starts with the first part, ends with the
/// last part, and the middle parts occur in order in the region between.
fn is_anchors_fit(
  first first: String,
  middles middles: List(String),
  last last: String,
  segment segment: String,
) -> Bool {
  case
    string.starts_with(segment, first),
    string.ends_with(segment, last),
    get_region_between(first, last, segment)
  {
    True, True, Ok(region) -> is_in_order(middles, region)
    _, _, _ -> False
  }
}

/// The region between the anchor parts: everything after the first part and
/// before the last. A negative length means the anchors overlap, and the
/// segment does not fit.
fn get_region_between(
  first first: String,
  last last: String,
  segment segment: String,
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
fn is_in_order(parts: List(String), region: String) -> Bool {
  case parts {
    [] -> True
    [first, ..rest] -> is_rest_in_order(first, rest, region)
  }
}

fn is_rest_in_order(
  first first: String,
  rest rest: List(String),
  region region: String,
) -> Bool {
  case string.split(region, first) {
    // The part does not occur at all.
    [_only] -> False
    // Everything after the first occurrence continues the match.
    more -> is_in_order(rest, string.join(list.drop(more, 1), first))
  }
}
