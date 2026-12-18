//// The search for the fixes that pass each proof, after a try of all of
//// them failed. It tries each half, and then each half of a half that
//// fails, until one group of fixes is alone. A group that fails alone, or
//// with the groups that passed before it, stays out. So one wrong group
//// costs about two tries for each halving, and the others are kept.

import gleam/list.{append, length, map, split}

/// What the search found: the groups that pass together, the result of
/// the last try that passed, which is the try of exactly those groups, each
/// group that stays out with the error of its try, and the number of tries
/// with the first one.
pub type Search(group, passed, error) {
  Search(
    good: List(group),
    passed: Result(passed, Nil),
    bad: List(#(group, error)),
    tries: Int,
  )
}

/// Searches the groups after a try of all of them failed with `error`.
/// `try_groups` tries a list of groups together.
pub fn search_after_failure(
  groups: List(group),
  error error: error,
  try_groups try_groups: fn(List(group)) -> Result(passed, error),
) -> Search(group, passed, error) {
  split_failed(
    groups,
    error:,
    search: Search(good: [], passed: Error(Nil), bad: [], tries: 1),
    try_groups:,
  )
}

/// A group that fails alone stays out. More groups are tried in two
/// halves, the second with each group of the first that passed.
fn split_failed(
  groups: List(group),
  error error: error,
  search search: Search(group, passed, error),
  try_groups try_groups: fn(List(group)) -> Result(passed, error),
) -> Search(group, passed, error) {
  case length(groups) > 1 {
    False ->
      Search(
        ..search,
        bad: append(search.bad, map(groups, pair_error(_, error))),
      )
    True -> {
      let #(first, second) = split(groups, length(groups) / 2)
      try_part(first, search:, try_groups:)
      |> try_part(second, search: _, try_groups:)
    }
  }
}

fn pair_error(group: group, error: error) -> #(group, error) {
  #(group, error)
}

/// Tries the groups with the groups that passed before them.
fn try_part(
  groups: List(group),
  search search: Search(group, passed, error),
  try_groups try_groups: fn(List(group)) -> Result(passed, error),
) -> Search(group, passed, error) {
  let tried = append(search.good, groups)
  let search = Search(..search, tries: search.tries + 1)
  case try_groups(tried) {
    Ok(passed) -> Search(..search, good: tried, passed: Ok(passed))
    Error(error) -> split_failed(groups, error:, search:, try_groups:)
  }
}
