//// The deliberately small glob language: literal path prefixes, `*` within
//// one segment, `**` across segments. No negation, no character classes, no
//// anchoring rules, no escaping. If a pattern and a path share no segment
//// structure, they do not match.

import gleam/list
import gleam/string

/// Does the pattern match the path? Both are slash-separated relative paths.
pub fn matches(pattern: String, path: String) -> Bool {
  match_segments(string.split(pattern, "/"), string.split(path, "/"))
}

fn match_segments(pattern: List(String), path: List(String)) -> Bool {
  case pattern {
    [] -> list.is_empty(path)
    [first, ..rest] -> match_one_segment(first, rest, path)
  }
}

fn match_one_segment(
  first: String,
  rest: List(String),
  path: List(String),
) -> Bool {
  case first {
    "**" -> match_double_star(first, rest, path)
    segment -> match_literal(segment, rest, path)
  }
}

/// `**` stands for any number of whole segments. Zero segments: the rest of
/// the pattern matches the path as it stands. One or more: consume one
/// segment and try again; the path shrinks, so this terminates, and when the
/// path runs out the zero-segment case decides whether the rest still
/// matches.
fn match_double_star(
  first: String,
  rest: List(String),
  path: List(String),
) -> Bool {
  case match_segments(rest, path) {
    True -> True
    False -> consume_one_segment(list.prepend(rest, first), path)
  }
}

fn consume_one_segment(pattern: List(String), path: List(String)) -> Bool {
  case path {
    [] -> False
    [_, ..path_rest] -> match_segments(pattern, path_rest)
  }
}

fn match_literal(
  segment: String,
  rest: List(String),
  path: List(String),
) -> Bool {
  case path {
    [] -> False
    [path_first, ..path_rest] ->
      continue_after_segment(segment, rest, path_first, path_rest)
  }
}

fn continue_after_segment(
  segment: String,
  rest: List(String),
  path_first: String,
  path_rest: List(String),
) -> Bool {
  case segment_matches(segment, path_first) {
    True -> match_segments(rest, path_rest)
    False -> False
  }
}

fn segment_matches(pattern: String, segment: String) -> Bool {
  let parts =
    list.filter(string.split(pattern, "*"), fn(part) { !string.is_empty(part) })
  case parts {
    // A pattern of only stars matches any segment.
    [] -> True
    _ -> parts_in_order(parts, segment)
  }
}

fn parts_in_order(parts: List(String), segment: String) -> Bool {
  case parts {
    [] -> True
    [first, ..rest] -> split_and_continue(first, rest, segment)
  }
}

fn split_and_continue(
  first: String,
  rest: List(String),
  segment: String,
) -> Bool {
  case string.split(segment, first) {
    // The part does not occur at all.
    [_only] -> False
    // Everything after the first occurrence continues the match.
    more -> parts_in_order(rest, string.join(list.drop(more, 1), first))
  }
}
