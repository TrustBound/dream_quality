//// Packages for the tests of the command `fix`. Each one has no
//// dependency, so it builds with no download, and lives in its own folder
//// under build/, so tests that run at the same time never share a file.

import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, get_current_directory,
  save_file,
}
import gleam/list.{drop, each, reverse}
import gleam/string.{join, split, trim}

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
  each(files, save_package_file(_, root))
  root
}

/// Writes the package `shop` in a new folder for temporary files, outside
/// any Git repository, and returns its root.
pub fn create_outside_package(files files: List(#(String, String))) -> String {
  let root = get_temp_folder()
  create_directory_if_missing(root)
  save_file(root <> "/gleam.toml", "name = \"shop\"\nversion = \"1.0.0\"\n")
  each(files, save_package_file(_, root))
  root
}

/// Writes the packages `shop`, `money` and `coin` under
/// build/test-fix/<name>, and returns the root of shop. The text of
/// `shop_links` goes at the end of the gleam.toml of shop, and the text of
/// `money_links` at the end of the gleam.toml of money, to name path
/// dependencies. Then it builds shop, so manifest.toml of shop holds the
/// paths, as in a real package.
pub fn create_linked_package(
  name name: String,
  shop_links shop_links: String,
  money_links money_links: String,
  files files: List(#(String, String)),
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_empty_directory(folder)
  save_linked(folder <> "/coin", name: "coin", links: "", files: [
    #("src/coin.gleam", "pub fn get_coin() -> Int {\n  1\n}\n"),
  ])
  save_linked(folder <> "/money", name: "money", links: money_links, files: [
    #("src/money.gleam", "pub fn get_amount() -> Int {\n  1\n}\n"),
  ])
  save_linked(folder <> "/shop", name: "shop", links: shop_links, files:)
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
}

/// Writes the package `shop` under build/test-fix/<name>/shop with a path
/// dependency on the package `dependency` in build/test-fix/<name>, as
/// `dependency = { path = "../dependency" }`. src/shop.gleam calls the
/// dependency, so the build needs it. Then it builds shop, and returns its
/// root.
pub fn create_named_link_package(
  name name: String,
  dependency dependency: String,
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_empty_directory(folder)
  save_linked(folder <> "/" <> dependency, name: dependency, links: "", files: [
    #(
      "src/" <> dependency <> ".gleam",
      "pub fn get_amount() -> Int {\n  1\n}\n",
    ),
  ])
  let links =
    "[dependencies]\n"
    <> dependency
    <> " = { path = \"../"
    <> dependency
    <> "\" }\n"
  save_linked(folder <> "/shop", name: "shop", links:, files: [
    #(
      "src/shop.gleam",
      "import "
        <> dependency
        <> "\n\npub fn get_total() -> Int {\n  "
        <> dependency
        <> ".get_amount()\n}\n",
    ),
  ])
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
}

/// Writes a Git repository under build/test-fix/<name>/repository with the
/// package `money` in its folder packages/money, and one commit. Then it
/// writes the package `shop` under build/test-fix/<name>/shop, with `money`
/// as a Git dependency on that commit, and the files of `files`. It builds
/// shop, so manifest.toml holds the dependency, and returns the root of
/// shop. Git reads the repository from its folder, so nothing is
/// downloaded.
pub fn create_git_linked_package(
  name name: String,
  files files: List(#(String, String)),
) -> String {
  let folder = "build/test-fix/" <> name
  create_directory_if_missing("build/test-fix")
  create_empty_directory(folder)
  let repository = folder <> "/repository"
  save_linked(repository <> "/packages/money", name: "money", links: "", files: [
    #("src/money.gleam", "pub fn get_amount() -> Int {\n  1\n}\n"),
  ])
  commit_package(repository)
  let assert #(0, commit) =
    run_program("git", ["rev-parse", "HEAD"], repository)
  let links =
    "[dependencies]\nmoney = { git = \""
    <> get_current_directory()
    <> "/"
    <> repository
    <> "\", ref = \""
    <> trim(commit)
    <> "\", path = \"packages/money\" }\n"
  save_linked(folder <> "/shop", name: "shop", links:, files:)
  let assert #(0, _) = run_program("gleam", ["build"], folder <> "/shop")
  folder <> "/shop"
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

fn save_linked(
  root: String,
  name name: String,
  links links: String,
  files files: List(#(String, String)),
) -> Nil {
  let toml = "name = \"" <> name <> "\"\nversion = \"1.0.0\"\n\n" <> links
  each([#("gleam.toml", toml), ..files], save_package_file(_, root))
}

fn save_package_file(file: #(String, String), root: String) -> Nil {
  let path = root <> "/" <> file.0
  let folder =
    split(path, "/")
    |> reverse
    |> drop(1)
    |> reverse
    |> join("/")
  create_directory_if_missing(folder)
  save_file(path, file.1)
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_fix", "get_temp_folder")
fn get_temp_folder() -> String
