//// Packages for the tests of the command `fix`. Each one has no
//// dependency, so it builds with no download, and lives in its own folder
//// under build/, so tests that run at the same time never share a file.

import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, save_file,
}
import gleam/list
import gleam/string

/// Writes the package `shop` under build/test-fix/<name>, with the files of
/// `files` as #(path, text), and returns its root.
pub fn create_fix_package(
  name name: String,
  files files: List(#(String, String)),
) -> String {
  let root = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_empty_directory(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\nversion = \"1.0.0\"\n")
  list.each(files, save_package_file(_, root))
  root
}

/// Writes the package `shop` in a new folder for temporary files, outside
/// any Git repository, and returns its root.
pub fn create_outside_package(files files: List(#(String, String))) -> String {
  let root = get_temp_folder()
  create_directory_if_missing(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\nversion = \"1.0.0\"\n")
  list.each(files, save_package_file(_, root))
  root
}

fn save_package_file(file: #(String, String), root: String) -> Nil {
  let path = root <> "/" <> file.0
  let folder =
    string.split(path, "/")
    |> list.reverse
    |> list.drop(1)
    |> list.reverse
    |> string.join("/")
  create_directory_if_missing(folder)
  save_file(path, file.1)
}

/// Makes the package a Git repository with one commit of all its files.
pub fn commit_package(root: String) -> Nil {
  let assert #(0, _) = run_program("git", ["init", "--quiet"], root)
  let assert #(0, _) = run_program("git", ["add", "--all"], root)
  let assert #(0, _) =
    run_program(
      "git",
      [
        "-c", "user.name=Test", "-c", "user.email=test@example.com", "-c",
        "commit.gpgsign=false", "commit", "--quiet", "--message", "Start",
      ],
      root,
    )
  Nil
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_fix", "get_temp_folder")
fn get_temp_folder() -> String
