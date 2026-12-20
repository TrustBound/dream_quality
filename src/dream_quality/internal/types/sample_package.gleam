//// The types of a sample of the test kit. The kit writes the sample to a
//// new folder as a package, with each package that it imports as a path
//// dependency to the `build/packages` folder of the project that runs the
//// test, and asks the compiler as a real run does. So the test needs no
//// network, and the types always come from the code of the sample.

import dream_quality/internal/syntax/tree.{get_import_module}
import dream_quality/internal/types/export.{load_public_types}
import dream_quality/types.{
  type PublicTypes, type TypesError, ConfigUnparseable, DependenciesNotTable,
  PackageFileUnreadable, SampleUnwritten,
}
import glance.{type Module}
import gleam/dict.{type Dict, keys}
import gleam/list.{
  contains, drop, filter, filter_map, find, flat_map, map, reverse, try_each,
  try_map, unique,
}
import gleam/option.{type Option, None, Some, values}
import gleam/result.{map_error, try, unwrap}
import gleam/string.{join, split, split_once}
import simplifile.{
  Enotdir, create_directory_all, current_directory, delete, is_file, read,
  read_directory, write,
}
import tom.{type GetError, type Toml, NotFound, WrongType, get_table, parse}

/// One file of a sample: its path and its text.
pub type SampleText {
  SampleText(path: String, text: String)
}

/// Writes the files to a new folder, asks the compiler for the types of
/// the public API, and deletes the folder. A `gleam.toml` of the sample
/// gives the name, the target and the other settings of the package, but
/// no dependencies. Without one, the package has the name of the first
/// folder under `src`, or the name `sample` when it has no file there.
///
/// A folder for temporary files that cannot be deleted stays there, where
/// the system deletes it, so the types do not wait for it.
pub fn load_sample_types(
  files: List(SampleText),
) -> Result(PublicTypes, TypesError) {
  let folder = get_temporary_folder()
  use packages <- try(load_packages_folder())
  use Nil <- try(save_package(files, folder:, packages:))
  let types = load_public_types(folder)
  let _deleted = delete(folder)
  types
}

fn save_package(
  files: List(SampleText),
  folder folder: String,
  packages packages: String,
) -> Result(Nil, TypesError) {
  use dependencies <- try(format_dependencies(files, packages))
  let manifest = get_own_manifest(files) <> "\n[dependencies]\n" <> dependencies
  [SampleText("gleam.toml", manifest), ..filter(files, is_not_manifest)]
  |> try_each(save_sample_file(_, folder))
}

fn save_sample_file(
  file: SampleText,
  folder: String,
) -> Result(Nil, TypesError) {
  let path = folder <> "/" <> file.path
  {
    use _ <- try(create_directory_all(get_parent_folder(path)))
    write(to: path, contents: file.text)
  }
  |> map_error(SampleUnwritten(path, _))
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
  case filter_map(files, get_source_root) {
    [name, ..] -> name
    [] -> "sample"
  }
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
fn format_dependencies(
  files: List(SampleText),
  packages: String,
) -> Result(String, TypesError) {
  use available <- try(
    read_directory(packages) |> map_error(PackageFileUnreadable(packages, _)),
  )
  use found <- try(
    files
    |> flat_map(get_imported_modules)
    |> unique
    |> try_map(find_package(_, available:, packages:)),
  )
  use needed <- try(add_needed_packages(values(found), packages:, found: []))
  Ok(join(map(needed, format_dependency(_, packages)), "\n"))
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

/// The package that has the module, or `None` when no downloaded package
/// has it, such as a module of the sample itself.
fn find_package(
  module: String,
  available available: List(String),
  packages packages: String,
) -> Result(Option(String), TypesError) {
  case available {
    [] -> Ok(None)
    [package, ..rest] -> {
      let path = packages <> "/" <> package <> "/src/" <> module <> ".gleam"
      use found <- try(load_module_presence(path))
      find_module_package(found, package:, rest:, module:, packages:)
    }
  }
}

/// Whether the module file is there. An entry of the folder of packages
/// that is a file, such as `gleam.lock`, has no module: the path goes
/// through a file, so the system gives `Enotdir`.
fn load_module_presence(path: String) -> Result(Bool, TypesError) {
  case is_file(path) {
    Ok(found) -> Ok(found)
    Error(Enotdir) -> Ok(False)
    Error(cause) -> Error(PackageFileUnreadable(path, cause))
  }
}

fn find_module_package(
  found: Bool,
  package package: String,
  rest rest: List(String),
  module module: String,
  packages packages: String,
) -> Result(Option(String), TypesError) {
  case found {
    True -> Ok(Some(package))
    False -> find_package(module, available: rest, packages:)
  }
}

/// The packages and each package that they need, each one time.
fn add_needed_packages(
  waiting: List(String),
  packages packages: String,
  found found: List(String),
) -> Result(List(String), TypesError) {
  case waiting {
    [] -> Ok(reverse(found))
    [first, ..rest] -> {
      use needs <- try(get_new_needs(first, packages:, found:))
      add_needed_packages(
        list.append(rest, needs),
        packages:,
        found: add_new(found, first),
      )
    }
  }
}

/// The packages that a package needs, when it is new.
fn get_new_needs(
  package: String,
  packages packages: String,
  found found: List(String),
) -> Result(List(String), TypesError) {
  case contains(found, package) {
    True -> Ok([])
    False -> load_needed_packages(package, packages)
  }
}

fn add_new(found: List(String), package: String) -> List(String) {
  case contains(found, package) {
    True -> found
    False -> [package, ..found]
  }
}

/// The packages that the `gleam.toml` of a package names as dependencies.
/// A file with no table of dependencies names none.
fn load_needed_packages(
  package: String,
  packages: String,
) -> Result(List(String), TypesError) {
  let path = packages <> "/" <> package <> "/gleam.toml"
  use text <- try(read(path) |> map_error(PackageFileUnreadable(path, _)))
  use toml <- try(parse(text) |> map_error(ConfigUnparseable(path, _)))
  get_table(toml, ["dependencies"]) |> create_needed_packages(path:)
}

/// No `[dependencies]` table means no dependencies.
fn create_needed_packages(
  found: Result(Dict(String, Toml), GetError),
  path path: String,
) -> Result(List(String), TypesError) {
  case found {
    Ok(table) -> Ok(keys(table))
    Error(NotFound(..)) -> Ok([])
    Error(WrongType(got:, ..)) -> Error(DependenciesNotTable(path:, got:))
  }
}

fn format_dependency(package: String, packages: String) -> String {
  package <> " = { path = \"" <> packages <> "/" <> package <> "\" }"
}

/// The downloaded packages of the project that runs the test.
fn load_packages_folder() -> Result(String, TypesError) {
  current_directory()
  |> result.map(string.append(_, "/build/packages"))
  |> map_error(PackageFileUnreadable(".", _))
}

@external(erlang, "dream_quality_fix", "get_temporary_folder")
fn get_temporary_folder() -> String
