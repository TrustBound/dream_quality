//// Runs `gleam export package-interface` in a package, and reads the file
//// that it writes. The file goes into the `build` folder of the package
//// under a name that no other run uses, and the reader deletes it.

import dream_quality/internal/types/interface_file.{parse_interface}
import dream_quality/types.{
  type PublicTypes, type TypesError, ExportFailed, ExportUnreadable,
  GleamMissing,
}
import gleam/result.{map_error, try, unwrap}
import simplifile.{delete, read}
import tom.{get_string, parse}

/// The exit code of `env` when the `PATH` has no such program.
const program_missing = 127

/// Runs the compiler in the folder of a package, and gives the types of its
/// public API. The command checks the types and makes no Erlang code.
pub fn load_public_types(root: String) -> Result(PublicTypes, TypesError) {
  let name = "build/dream_quality_types_" <> get_unique_name() <> ".json"
  let #(exit_code, output) =
    run_program(
      "gleam",
      arguments: ["export", "package-interface", "--out", name],
      folder: root,
    )
  case exit_code {
    0 -> read_interface(root <> "/" <> name, target: read_target(root))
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

/// The compiler already read `gleam.toml`, so it parses here.
fn read_target(root: String) -> String {
  read(root <> "/gleam.toml")
  |> result.replace_error(Nil)
  |> try(parse_toml)
  |> try(get_target_value)
  |> unwrap("erlang")
}

fn parse_toml(text: String) {
  parse(text) |> result.replace_error(Nil)
}

fn get_target_value(toml) -> Result(String, Nil) {
  get_string(toml, ["target"]) |> result.replace_error(Nil)
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)

@external(erlang, "dream_quality_types", "get_unique_name")
fn get_unique_name() -> String
