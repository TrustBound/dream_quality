//// The search for the fixes that pass each proof, after a try of all of
//// them failed. It tries each half, and then each half of a half that
//// fails, until one group of fixes is alone. A group that fails alone, or
//// with the groups that passed before it, stays out. So one wrong group
//// costs about two tries for each halving, and the others are kept. An
//// error that says the package changed outside the fixes stops the search:
//// a later try would fail for the same reason, whatever its groups.

import gleam/list.{append, length, map, split}
import gleam/option.{type Option, None, Some}
import gleam/result

/// What the search found: the groups that pass together, the result of
/// the last try that passed, which is the try of exactly those groups, each
/// group that stays out with the error of its try, and the number of tries
/// with the first one. `stopped` holds the error that stopped the search.
pub type Search(group, passed, error) {
  Search(
    good: List(group),
    passed: Result(passed, Nil),
    bad: List(#(group, error)),
    tries: Int,
    stopped: Option(error),
  )
}

/// Searches the groups after a try of all of them failed with `error`.
/// `try_groups` tries a list of groups together, with `context`, as the
/// try with the given number. An error for which `stops` is true ends the search.
pub fn run_half_search(
  groups: List(group),
  error error: error,
  try_groups try_groups: fn(context, List(group), Int) -> Result(passed, error),
  context context: context,
  stops stops: fn(error) -> Bool,
) -> Search(group, passed, error) {
  split_failed(
    groups,
    error:,
    search: Search(
      good: [],
      passed: Error(Nil),
      bad: [],
      tries: 1,
      stopped: None,
    ),
    try_groups:,
    context:,
    stops:,
  )
}

/// A group that fails alone stays out. More groups are tried in two
/// halves, the second with each group of the first that passed.
fn split_failed(
  groups: List(group),
  error error: error,
  search search: Search(group, passed, error),
  try_groups try_groups: fn(context, List(group), Int) -> Result(passed, error),
  context context: context,
  stops stops: fn(error) -> Bool,
) -> Search(group, passed, error) {
  case length(groups) > 1 {
    False ->
      Search(
        ..search,
        bad: append(search.bad, map(groups, create_error_pair(_, error))),
      )
    True -> {
      let #(first, second) = split(groups, length(groups) / 2)
      run_part_try(first, search:, try_groups:, context:, stops:)
      |> run_part_try(second, search: _, try_groups:, context:, stops:)
    }
  }
}

fn create_error_pair(group: group, error: error) -> #(group, error) {
  #(group, error)
}

/// Tries the groups with the groups that passed before them. After a
/// stop, it tries nothing.
fn run_part_try(
  groups: List(group),
  search search: Search(group, passed, error),
  try_groups try_groups: fn(context, List(group), Int) -> Result(passed, error),
  context context: context,
  stops stops: fn(error) -> Bool,
) -> Search(group, passed, error) {
  case search.stopped {
    Some(_) -> search
    None ->
      run_try_with_good(
        groups,
        search: Search(..search, tries: search.tries + 1),
        try_groups:,
        context:,
        stops:,
      )
  }
}

fn run_try_with_good(
  groups: List(group),
  search search: Search(group, passed, error),
  try_groups try_groups: fn(context, List(group), Int) -> Result(passed, error),
  context context: context,
  stops stops: fn(error) -> Bool,
) -> Search(group, passed, error) {
  let tried = append(search.good, groups)
  try_groups(context, tried, search.tries)
  |> run_search_after_try(
    tried:,
    groups:,
    search:,
    try_groups:,
    context:,
    stops:,
  )
}

/// The search after a try of the good groups with more groups: they pass,
/// the error stops the search, or the groups are split.
fn run_search_after_try(
  result: Result(passed, error),
  tried tried: List(group),
  groups groups: List(group),
  search search: Search(group, passed, error),
  try_groups try_groups: fn(context, List(group), Int) -> Result(passed, error),
  context context: context,
  stops stops: fn(error) -> Bool,
) -> Search(group, passed, error) {
  case result, result.map_error(result, stops) {
    Ok(passed), _ -> Search(..search, good: tried, passed: Ok(passed))
    Error(error), Error(True) -> Search(..search, stopped: Some(error))
    Error(error), _ ->
      split_failed(groups, error:, search:, try_groups:, context:, stops:)
  }
}
