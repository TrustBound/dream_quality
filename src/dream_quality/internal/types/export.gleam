//// Runs `gleam export package-interface` in a package, and reads the file
//// that it writes. The file goes into the `build` folder of the package
//// under a name that no other run uses, and the reader deletes it.

import dream_quality/internal/cli/files.{get_canonical_path}
import dream_quality/internal/types/interface_file.{parse_interface}
import dream_quality/types.{
  type PublicTypes, type TypesError, ConfigUnparseable, ExportFailed,
  ExportUnreadable, GleamMissing, ManifestLeft, PackageFileUnreadable,
  TargetNotText,
}
import gleam/result.{map_error, try}
import gleam/string.{replace}
import simplifile.{type FileError, Enoent, delete, is_file, read}
import tom.{type GetError, NotFound, WrongType, get_string, parse}

/// The exit code of `env` when the `PATH` has no such program.
const program_missing = 127

/// Runs the compiler in the folder of a package, and gives the types of its
/// public API. The command checks the types and makes no Erlang code.
///
/// A package that was never built has no `manifest.toml`, and the compiler
/// writes one. A check must not leave a file that Git sees, so the reader
/// removes it again. The `build` folder stays.
///
/// The compiler names each file with its full path. The error names the
/// path in the package, as the problems do: the package can be a copy in a
/// temporary folder that is gone when the reader sees the error.
pub fn load_public_types(root: String) -> Result(PublicTypes, TypesError) {
  let manifest = root <> "/manifest.toml"
  use had_manifest <- try(
    is_file(manifest) |> map_error(PackageFileUnreadable(manifest, _)),
  )
  let types = export_public_types(root)
  use Nil <- try(remove_new_manifest(manifest, had_manifest:))
  map_error(types, remove_root(_, get_full_path(root)))
}

/// Deletes the manifest that the compiler wrote for a package that had
/// none. The compiler writes none when it stops early, so a manifest that
/// is not there is already gone.
fn remove_new_manifest(
  manifest: String,
  had_manifest had_manifest: Bool,
) -> Result(Nil, TypesError) {
  case had_manifest, delete_new(manifest, had_manifest:) {
    True, _ -> Ok(Nil)
    False, Ok(Nil) | False, Error(Enoent) -> Ok(Nil)
    False, Error(cause) -> Error(ManifestLeft(manifest, cause))
  }
}

fn delete_new(
  manifest: String,
  had_manifest had_manifest: Bool,
) -> Result(Nil, FileError) {
  case had_manifest {
    True -> Ok(Nil)
    False -> delete(manifest)
  }
}

/// On macOS the compiler gives the real path of a temporary folder, which
/// starts with `/private`.
fn remove_root(error: TypesError, root: String) -> TypesError {
  case error {
    ExportFailed(exit_code:, output:) ->
      ExportFailed(
        exit_code:,
        output: output
          |> replace(each: "/private" <> root <> "/", with: "")
          |> replace(each: root <> "/", with: ""),
      )
    _ -> error
  }
}

fn get_full_path(root: String) -> String {
  case root {
    "/" <> _ -> root
    _ -> get_canonical_path(get_current_folder() <> "/" <> root)
  }
}

fn export_public_types(root: String) -> Result(PublicTypes, TypesError) {
  let name = "build/dream_quality_types_" <> get_unique_name() <> ".json"
  let #(exit_code, output) =
    run_program(
      "gleam",
      arguments: ["export", "package-interface", "--out", name],
      folder: root,
    )
  load_exported_types(exit_code, output:, root:, name:)
}

/// The public types of the interface that the export wrote, or why the
/// export failed.
fn load_exported_types(
  exit_code: Int,
  output output: String,
  root root: String,
  name name: String,
) -> Result(PublicTypes, TypesError) {
  case exit_code {
    0 -> read_exported_interface(root:, name:)
    code if code == program_missing -> Error(GleamMissing)
    code -> Error(ExportFailed(exit_code: code, output:))
  }
}

/// The file is deleted before it is parsed, so no error leaves it behind.
/// When it cannot be deleted, it stays in `build`, where nobody reads it.
fn read_interface(
  path: String,
  target target: String,
) -> Result(PublicTypes, TypesError) {
  let text = read(path)
  let _deleted = delete(path)
  use text <- try(map_error(text, ExportUnreadable(path:, cause: _)))
  parse_interface(text, target:)
}

/// The target that `gleam.toml` names. A file that names none has the
/// target of Gleam when it names none: Erlang.
fn read_exported_interface(
  root root: String,
  name name: String,
) -> Result(PublicTypes, TypesError) {
  use target <- try(read_target(root))
  read_interface(root <> "/" <> name, target:)
}

fn read_target(root: String) -> Result(String, TypesError) {
  let path = root <> "/gleam.toml"
  use text <- try(read(path) |> map_error(PackageFileUnreadable(path, _)))
  use document <- try(parse(text) |> map_error(ConfigUnparseable(path, _)))
  get_string(document, ["target"]) |> create_target(path:)
}

/// No target means Erlang, the target that Gleam uses when none is named.
fn create_target(
  found: Result(String, GetError),
  path path: String,
) -> Result(String, TypesError) {
  case found {
    Ok(target) -> Ok(target)
    Error(NotFound(..)) -> Ok("erlang")
    Error(WrongType(got:, ..)) -> Error(TargetNotText(path:, got:))
  }
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_types", "get_unique_name")
fn get_unique_name() -> String

@external(erlang, "dream_quality_main", "get_current_folder")
fn get_current_folder() -> String
