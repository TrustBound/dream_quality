//// Finds the package of a run: the nearest folder with a gleam.toml, at or
//// above each path. One run lints one package.

import gleam/list
import gleam/result
import gleam/string
import simplifile

/// What can stop the run from finding its package.
pub type DiscoveryError {
  /// A gleam.toml could not be checked.
  Unreadable(path: String, cause: simplifile.FileError)
  /// No gleam.toml was found at or above the path.
  NoPackage(path: String)
  /// Command-line paths that belong to different packages.
  DifferentPackages(path: String)
}

/// The package root of the paths. With no paths, the package is found from
/// the current directory. Paths of different packages are an error, not a
/// merge.
pub fn get_package_root(paths: List(String)) -> Result(String, DiscoveryError) {
  case paths {
    [] -> get_repo_root(".")
    [first, ..rest] -> {
      use root <- result.try(get_repo_root(first))
      use _ <- result.try(validate_same_package(root, rest))
      Ok(root)
    }
  }
}

/// The path that an error names, and the error in words.
pub fn format_error(error: DiscoveryError) -> #(String, String) {
  case error {
    Unreadable(path, cause) -> #(
      path,
      "could not read: " <> simplifile.describe_error(cause),
    )
    NoPackage(path) -> #(
      path,
      "no gleam.toml in this folder or in a folder above it",
    )
    DifferentPackages(path) -> #(
      path,
      "belongs to a different package than the first path",
    )
  }
}

/// Finds the repo root: the path itself when it is a directory, then its
/// ancestors, the nearest with a gleam.toml wins. A directory target that is
/// itself a package finds its own manifest; a file target starts at its
/// directory.
fn get_repo_root(path: String) -> Result(String, DiscoveryError) {
  get_first_root(get_root_candidates(path), path)
}

/// The candidate directories, nearest first. A stat that fails on the path
/// itself leaves the candidates to the ancestors.
fn get_root_candidates(path: String) -> List(String) {
  case simplifile.is_directory(path) {
    Ok(True) -> [path, ..get_ancestor_directories(path)]
    Ok(False) -> get_ancestor_directories(path)
    // nolint:Lint.NoErrorReasonDiscard -- the walk stats the same path again and reports this failure with its reason
    Error(_) -> get_ancestor_directories(path)
  }
}

/// The ancestor walk: the nearest directory with a gleam.toml is the root. A
/// stat that fails is not "no gleam.toml": it is an unreadable package
/// manifest, and the walk stops with that error instead of stepping over.
fn get_first_root(
  directories: List(String),
  original: String,
) -> Result(String, DiscoveryError) {
  case directories {
    [] -> Error(NoPackage(path: original))
    [directory, ..rest] -> get_root_or_next(directory, rest, original)
  }
}

fn get_root_or_next(
  directory directory: String,
  rest rest: List(String),
  original original: String,
) -> Result(String, DiscoveryError) {
  case has_gleam_toml(directory) {
    Ok(True) -> Ok(directory)
    Ok(False) -> get_first_root(rest, original)
    Error(cause) -> Error(Unreadable(path: directory <> "/gleam.toml", cause:))
  }
}

fn has_gleam_toml(directory: String) -> Result(Bool, simplifile.FileError) {
  simplifile.exists(filepath: directory <> "/gleam.toml", follow_links: False)
}

fn get_ancestor_directories(path: String) -> List(String) {
  case string.starts_with(path, "/") {
    True -> get_absolute_ancestors(path)
    False -> get_relative_ancestors(path)
  }
}

fn get_relative_ancestors(path: String) -> List(String) {
  let segments = string.split(path, "/")
  case segments {
    [_only] -> ["."]
    _ -> {
      let directory_segments = list.take(segments, list.length(segments) - 1)
      list.append(
        [string.join(directory_segments, "/")],
        get_relative_parent_ancestors(directory_segments),
      )
    }
  }
}

fn get_relative_parent_ancestors(segments: List(String)) -> List(String) {
  case list.length(segments) {
    1 -> ["."]
    _ -> {
      let parent = list.take(segments, list.length(segments) - 1)
      [string.join(parent, "/"), ..get_relative_parent_ancestors(parent)]
    }
  }
}

fn get_absolute_ancestors(path: String) -> List(String) {
  let segments = list.drop(string.split(path, "/"), 1)
  // A leading slash splits into an empty first segment; the directory part
  // is everything but the last segment, which is empty at the root.
  let directory_segments = list.take(segments, list.length(segments) - 1)
  case directory_segments {
    [] -> ["/"]
    _ ->
      list.append(
        ["/" <> string.join(directory_segments, "/")],
        get_absolute_parent_ancestors(directory_segments),
      )
  }
}

fn get_absolute_parent_ancestors(segments: List(String)) -> List(String) {
  case list.length(segments) {
    1 -> ["/"]
    _ -> {
      let parent = list.take(segments, list.length(segments) - 1)
      ["/" <> string.join(parent, "/"), ..get_absolute_parent_ancestors(parent)]
    }
  }
}

fn validate_same_package(
  root: String,
  paths: List(String),
) -> Result(Nil, DiscoveryError) {
  case paths {
    [] -> Ok(Nil)
    [first, ..rest] -> {
      use other <- result.try(get_repo_root(first))
      validate_same_root(root, first, other, rest)
    }
  }
}

fn validate_same_root(
  root root: String,
  first first: String,
  other other: String,
  rest rest: List(String),
) -> Result(Nil, DiscoveryError) {
  case other == root {
    True -> validate_same_package(root, rest)
    False -> Error(DifferentPackages(path: first))
  }
}
