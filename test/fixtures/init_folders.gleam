//// The folders of the tests of the word `init`: packages, rule packages
//// beside them, and the texts that the guides show.

import fixtures/packages.{create_directory_if_missing, save_file}
import gleam/list.{drop, filter, find, flatten, index_map, length, take}
import gleam/string.{drop_end, drop_start, join, replace, split, starts_with}
import simplifile.{read, set_permissions_octal}

/// A manifest with one package of this source, and its path when the path
/// is not empty.
pub fn create_manifest(
  name: String,
  source source: String,
  path path: String,
) -> String {
  "packages = [\n  { name = \""
  <> name
  <> "\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \""
  <> source
  <> "\""
  <> case path {
    "" -> ""
    _ -> ", path = \"" <> path <> "\""
  }
  <> " },\n]\n"
}

/// The source of the rule package `shop_standards`.
pub fn shop_source() -> String {
  read_text("test/shop_standards.gleam")
}

/// The text of the file. The test stops when it cannot read it.
pub fn read_text(path: String) -> String {
  let assert Ok(text) = read(path)
  text
}

/// The output of test/snippets/output/<name>.txt, without its last line
/// break.
pub fn read_output(name: String) -> String {
  read_text("test/snippets/output/" <> name <> ".txt")
  |> drop_end(1)
}

/// The arguments of init in a script of the guides.
pub fn get_init_arguments(script: String) -> List(String) {
  let lines =
    split(
      read_text("test/snippets/commands/" <> script <> ".sh"),
      "
",
    )
  let assert Ok(line) =
    find(lines, starts_with(_, "gleam run -m dream_quality -- init"))
  drop(split(line, " "), 6)
}

/// The arguments after `--` of the command `gleam run -m our_standards` in
/// a script of the guides. A part in double quotes is one argument.
pub fn get_command_arguments(script: String) -> List(String) {
  let lines =
    split(read_text("test/snippets/commands/" <> script <> ".sh"), "\n")
  let assert Ok(line) =
    find(lines, starts_with(_, "gleam run -m our_standards -- "))
  split(drop_start(line, 30), "\"")
  |> index_map(split_unquoted)
  |> flatten
}

/// Saves the file, and makes its folders first.
/// Writes the file at `path` again with `\r\n` at the end of each line,
/// as Git on Windows writes it with `core.autocrlf`.
pub fn set_windows_line_ends(path: String) -> Nil {
  save_file(path, replace(read_text(path), each: "\n", with: "\r\n"))
}

pub fn save_nested(path: String, content: String) -> Nil {
  let parts = split(path, "/")
  create_directory_if_missing(join(take(parts, length(parts) - 1), "/"))
  save_file(path, content)
}

/// Makes the file or folder read-only.
pub fn set_read_only(path: String) -> Nil {
  let assert Ok(Nil) = set_permissions_octal(path, 0o555)
  Nil
}

fn split_unquoted(part: String, index: Int) -> List(String) {
  case index % 2 {
    0 -> filter(split(part, " "), is_word)
    _ -> [part]
  }
}

fn is_word(part: String) -> Bool {
  part != ""
}
