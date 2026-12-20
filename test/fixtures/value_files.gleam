//// The two files that name what the checks of this repository use:
//// `scripts/base-branch`, the branch that a check starts from, and
//// `scripts/dream-standards-ref`, the ref of the rule package. Each value
//// has one file, and the workflows, the Makefile and the scripts read it
//// from there.

import gleam/list.{filter, flat_map, flatten, map}
import gleam/string.{contains, split, trim}
import simplifile.{read}

/// The places that name the base or the ref in another way than by its
/// file, each as `<path>: <what is wrong>`. An empty list says that each
/// value is read from its own file.
pub fn find_misread_values() -> List(String) {
  let base = load_value("scripts/base-branch")
  let ref = load_value("scripts/dream-standards-ref")
  flatten([
    find_base_lines_without(".github/workflows/ci.yml", "scripts/base-branch"),
    find_base_lines_without(
      ".github/workflows/publish.yml",
      "scripts/base-branch",
    ),
    find_base_lines_without("Makefile", "$(STANDARDS_BASE)"),
    find_missing_text(
      "Makefile",
      "STANDARDS_BASE = origin/$(shell tr -d '[:space:]' < scripts/base-branch)",
    ),
    find_missing_text(
      "scripts/check-standards.sh",
      "branch=$(tr -d '[:space:]' <\"$quality/scripts/base-branch\")",
    ),
    find_present_text("scripts/check-standards.sh", "dream-standards-ref)"),
    find_missing_text(
      ".github/workflows/standards.yml",
      "< scripts/dream-standards-ref",
    ),
    find_present_text(".github/workflows/standards.yml", "base-branch"),
    find_missing_text(
      "scripts/get-dream-standards.sh",
      "/scripts/dream-standards-ref\")",
    ),
    find_present_text("scripts/get-dream-standards.sh", "base-branch"),
    flat_map(read_paths, find_base_names(_, base:)),
    flat_map(read_paths, find_present_text(_, "ref: " <> ref)),
  ])
}

const read_paths = [
  ".github/workflows/ci.yml", ".github/workflows/publish.yml",
  ".github/workflows/standards.yml", "Makefile", "scripts/check-standards.sh",
  "scripts/get-dream-standards.sh",
]

fn load_value(path: String) -> String {
  load_text(path) |> trim
}

fn load_text(path: String) -> String {
  let assert Ok(text) = read(path)
  text
}

/// Each line that gives `--base=` without reading the base from `source`.
fn find_base_lines_without(path: String, source: String) -> List(String) {
  load_text(path)
  |> split("\n")
  |> filter(contains(_, "--base="))
  |> filter(is_without(_, source))
  |> map(format_line_problem(_, path:, source:))
}

fn is_without(line: String, source: String) -> Bool {
  !contains(line, source)
}

fn format_line_problem(
  line: String,
  path path: String,
  source source: String,
) -> String {
  path <> ": the base is not read from " <> source <> ": " <> trim(line)
}

/// Each line of `path` that names `origin/<base>`, other than the fetch of
/// main by the release preflight.
fn find_base_names(path: String, base base: String) -> List(String) {
  load_text(path)
  |> split("\n")
  |> filter(contains(_, "origin/" <> base))
  |> filter(is_not_main_fetch(_, path:))
  |> map(format_name_problem(_, path:, base:))
}

/// The release preflight of publish.yml fetches main, because a tag must be
/// on main. That line names main whatever the base is, so it gives no base.
fn is_not_main_fetch(line: String, path path: String) -> Bool {
  #(path, trim(line)) != #(".github/workflows/publish.yml", main_fetch)
}

const main_fetch =
  "git fetch --no-tags origin +refs/heads/main:refs/remotes/origin/main"

fn format_name_problem(
  line: String,
  path path: String,
  base base: String,
) -> String {
  path <> ": names origin/" <> base <> ": " <> trim(line)
}

fn find_missing_text(path: String, text: String) -> List(String) {
  case contains(load_text(path), text) {
    True -> []
    False -> [path <> ": does not have " <> text]
  }
}

fn find_present_text(path: String, text: String) -> List(String) {
  case contains(load_text(path), text) {
    True -> [path <> ": names " <> text]
    False -> []
  }
}
