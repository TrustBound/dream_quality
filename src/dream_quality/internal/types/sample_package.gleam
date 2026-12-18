//// The types of a sample of the test kit. The kit writes the sample to a
//// new folder as a package, with each package that it imports as a path
//// dependency to the `build/packages` folder of the project that runs the
//// test, and asks the compiler as a real run does. So the test needs no
//// network, and the types always come from the code of the sample.

import dream_quality/internal/types/export.{load_public_types}
import dream_quality/types.{type PublicTypes, type TypesError}
import glance.{type Definition, type Import, type Module}
import gleam/dict.{keys}
import gleam/list.{
  contains, drop, filter, filter_map, find, flat_map, map, reverse, try_each,
  unique,
}
import gleam/result.{replace_error, try, unwrap}
import gleam/string.{join, split, split_once}
import simplifile.{
  type FileError, create_directory_all, current_directory, delete, is_file, read,
  read_directory, write,
}
import tom.{get_table, parse}

/// One file of a sample: its path and its text.
pub type SampleText {
  SampleText(path: String, text: String)
}

/// Writes the files to a new folder, asks the compiler for the types of
/// the public API, and deletes the folder. A `gleam.toml` of the sample
/// gives the name, the target and the other settings of the package, but
/// no dependencies. Without one, the package has the name of the first
/// folder under `src`.
pub fn load_sample_types(
  files: List(SampleText),
) -> Result(PublicTypes, TypesError) {
  let folder = get_temp_folder()
  let packages = load_packages_folder()
  let _written = write_package(files, folder:, packages:)
  let types = load_public_types(folder)
  let _deleted = delete(folder)
  types
}

fn write_package(
  files: List(SampleText),
  folder folder: String,
  packages packages: String,
) -> Result(Nil, FileError) {
  let manifest =
    get_own_manifest(files)
    <> "\n[dependencies]\n"
    <> format_dependencies(files, packages)
  [SampleText("gleam.toml", manifest), ..filter(files, is_not_manifest)]
  |> try_each(write_file(_, folder))
}

fn write_file(file: SampleText, folder: String) -> Result(Nil, FileError) {
  let path = folder <> "/" <> file.path
  use _ <- try(create_directory_all(get_parent_folder(path)))
  write(to: path, contents: file.text)
}

fn get_parent_folder(path: String) -> String {
  path
  |> split("/")
  |> reverse
  |> drop(1)
  |> reverse
  |> join("/")
}

fn is_not_manifest(file: SampleText) -> Bool {
  file.path != "gleam.toml"
}

/// The `gleam.toml` of the sample, or a name from the first folder under
/// `src`.
fn get_own_manifest(files: List(SampleText)) -> String {
  case find(files, is_manifest) {
    Ok(manifest) -> manifest.text
    Error(Nil) -> "name = \"" <> get_package_name(files) <> "\"\n"
  }
}

fn is_manifest(file: SampleText) -> Bool {
  file.path == "gleam.toml"
}

fn get_package_name(files: List(SampleText)) -> String {
  files
  |> filter_map(get_source_root)
  |> list.first
  |> unwrap("sample")
}

/// `src/shop/cart.gleam` and `src/shop.gleam` give `shop`.
fn get_source_root(file: SampleText) -> Result(String, Nil) {
  case split(file.path, "/") {
    ["src", name] -> split_once(name, ".gleam") |> result.map(get_first)
    ["src", folder, _, ..] -> Ok(folder)
    _ -> Error(Nil)
  }
}

fn get_first(parts: #(String, String)) -> String {
  parts.0
}

/// A path dependency for each package that a module of the sample imports,
/// and for the packages that those need.
fn format_dependencies(files: List(SampleText), packages: String) -> String {
  let available = read_directory(packages) |> unwrap([])
  files
  |> flat_map(get_imported_modules)
  |> unique
  |> filter_map(find_package(_, available:, packages:))
  |> add_needed_packages(packages:, found: [])
  |> map(format_dependency(_, packages))
  |> join("\n")
}

fn get_imported_modules(file: SampleText) -> List(String) {
  // A module that does not parse stops the sample later, with its error.
  glance.module(file.text)
  |> result.map(get_import_modules)
  |> unwrap([])
}

fn get_import_modules(syntax: Module) -> List(String) {
  map(syntax.imports, get_import_module)
}

fn get_import_module(definition: Definition(Import)) -> String {
  definition.definition.module
}

fn find_package(
  module: String,
  available available: List(String),
  packages packages: String,
) -> Result(String, Nil) {
  find(available, has_module_file(_, module:, packages:))
}

fn has_module_file(
  package: String,
  module module: String,
  packages packages: String,
) -> Bool {
  is_file(packages <> "/" <> package <> "/src/" <> module <> ".gleam")
  |> unwrap(False)
}

/// The packages and each package that they need, each one time.
fn add_needed_packages(
  waiting: List(String),
  packages packages: String,
  found found: List(String),
) -> List(String) {
  case waiting {
    [] -> reverse(found)
    [first, ..rest] ->
      add_needed_packages(
        list.append(rest, get_new_needs(first, packages:, found:)),
        packages:,
        found: add_new(found, first),
      )
  }
}

/// The packages that a package needs, when it is new.
fn get_new_needs(
  package: String,
  packages packages: String,
  found found: List(String),
) -> List(String) {
  case contains(found, package) {
    True -> []
    False -> read_needed_packages(package, packages)
  }
}

fn add_new(found: List(String), package: String) -> List(String) {
  case contains(found, package) {
    True -> found
    False -> [package, ..found]
  }
}

fn read_needed_packages(package: String, packages: String) -> List(String) {
  read(packages <> "/" <> package <> "/gleam.toml")
  |> replace_error(Nil)
  |> try(parse_dependency_names)
  |> unwrap([])
}

fn parse_dependency_names(text: String) -> Result(List(String), Nil) {
  use toml <- try(parse(text) |> replace_error(Nil))
  get_table(toml, ["dependencies"])
  |> result.map(keys)
  |> replace_error(Nil)
}

fn format_dependency(package: String, packages: String) -> String {
  package <> " = { path = \"" <> packages <> "/" <> package <> "\" }"
}

/// The downloaded packages of the project that runs the test.
fn load_packages_folder() -> String {
  current_directory() |> unwrap(".") |> string.append("/build/packages")
}

@external(erlang, "dream_quality_fix", "get_temp_folder")
fn get_temp_folder() -> String
