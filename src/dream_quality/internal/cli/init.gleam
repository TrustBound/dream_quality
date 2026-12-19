//// The word `init`: writes the first `dev/our_standards.gleam` of a
//// package, a `STANDARDS.md` with the two markers, and an `AGENTS.md` with
//// the two markers of the section of the package. It starts blank, or
//// from a rule package. It never changes a file that exists.

import dream_quality.{byte_to_position}
import dream_quality/internal/cli/command_line.{type CliOutcome, CliOutcome}
import dream_quality/internal/document/agent_place.{load_package_name}
import dream_quality/internal/document/standards_document.{
  type Markers, create_agent_markers, end_marker, start_marker,
}
import dream_quality/internal/syntax/byte
import dream_quality/internal/syntax/calls.{get_last_segment}
import dream_quality/internal/system/failure.{type Failure, format_failure}
import glance.{
  type AssignmentName, type Definition, type Function, type Import, type Module,
  type UnqualifiedImport, Discarded, Named, NamedType, Public,
  UnexpectedEndOfInput, UnexpectedToken,
}
import gleam/dict.{type Dict}
import gleam/int.{to_string}
import gleam/list.{
  all, append, contains, filter, filter_map, find, flat_map, flatten, fold,
  reverse, sort,
}
import gleam/option.{type Option, None, Some, then, unwrap, values}
import gleam/order.{type Order}
import gleam/result.{map_error, replace_error, try}
import gleam/string.{
  drop_start, length, pop_grapheme, replace, split, starts_with, to_graphemes,
}
import simplifile.{
  type FileError, Enoent, create_directory_all, describe_error, exists, is_file,
  read, write,
}
import tom.{
  type GetError, type ParseError, type Toml, KeyAlreadyInUse, NotFound,
  Unexpected, WrongType, as_table, get_array, get_string, parse,
}

/// What the arguments after `init` ask for.
type Request {
  Request(package: Option(String), root: Option(String))
}

/// What stops `init`, with what the person can do.
type InitError {
  WrongArgument(argument: String)
  NoPackageHere
  NoPackageAtRoot(root: String)
  FileExists
  NoManifest
  ManifestUnparseable(cause: ParseError)
  ManifestWrongShape(cause: GetError)
  NotDependency(package: String)
  FileUnreadable(path: String, cause: FileError)
  PackageUnparseable(path: String, line: Int, column: Int)
  NoPackageFunction(path: String)
  ManyPackageFunctions(path: String, names: List(String))
  NotWritten(path: String, cause: FileError)
  NoGleamName(name: String)
  SystemFailed(failure: Failure)
}

/// What the file starts from: nothing, or a rule package with the name of
/// its module, its function that gives the package, and the names of its
/// functions that give a rule.
type Start {
  Blank
  FromPackage(package: String, function: String, rules: List(String))
}

const target = "dev/our_standards.gleam"

const document = "STANDARDS.md"

const agent_document = "AGENTS.md"

/// The folder of the baseline, which the first full run writes.
const baseline_folder = "standards_baseline"

/// Which of the two files of text `init` wrote, and the markers of the
/// section for agents. A file that exists stays as it is.
type Written {
  Written(document: Bool, agents: Bool, markers: Markers)
}

/// Runs `init` in `folder`, the folder of the package, with the arguments
/// after the word. Returns exit code 0 and the next steps when it wrote the
/// file, and exit code 2 and the reason when it wrote nothing.
pub fn run_init(arguments: List(String), folder: String) -> CliOutcome {
  case run_init_steps(arguments, folder) {
    Ok(text) -> CliOutcome(exit_code: 0, output: text)
    Error(error) -> CliOutcome(exit_code: 2, output: format_error(error))
  }
}

fn run_init_steps(
  arguments: List(String),
  folder: String,
) -> Result(String, InitError) {
  use request <- try(parse_request(arguments, Request(None, None)))
  use _ <- try(validate_package(folder, NoPackageHere))
  use name <- try(load_package_name(folder) |> map_error(SystemFailed))
  use team <- try(get_team_function(name))
  use _ <- try(validate_root(folder, request.root))
  use _ <- try(validate_target(folder))
  use start <- try(find_start(folder, request.package))
  let exclude = get_project_exclude(folder, request.root)
  use _ <- try(save_target(
    folder,
    format_source(start:, team:, root: request.root, exclude:),
  ))
  use written <- try(save_documents(join(folder, unwrap(request.root, "."))))
  Ok(format_next_steps(start:, root: request.root, exclude:, written:))
}

fn parse_request(
  arguments: List(String),
  request: Request,
) -> Result(Request, InitError) {
  case arguments {
    [] -> Ok(request)
    ["--package=" <> name, ..rest] if name != "" ->
      parse_request(rest, Request(..request, package: Some(name)))
    ["--root=" <> root, ..rest] if root != "" ->
      parse_request(rest, Request(..request, root: Some(root)))
    [argument, ..] -> Error(WrongArgument(argument))
  }
}

fn validate_package(
  folder: String,
  missing: InitError,
) -> Result(Nil, InitError) {
  let path = join(folder, "gleam.toml")
  validate_package_file(is_file(path), path:, missing:)
}

fn validate_package_file(
  found: Result(Bool, FileError),
  path path: String,
  missing missing: InitError,
) -> Result(Nil, InitError) {
  case found {
    Ok(True) -> Ok(Nil)
    Ok(False) -> Error(missing)
    Error(cause) -> Error(FileUnreadable(path:, cause:))
  }
}

fn validate_root(
  folder: String,
  root: Option(String),
) -> Result(Nil, InitError) {
  case root {
    None -> Ok(Nil)
    Some(root) -> validate_package(join(folder, root), NoPackageAtRoot(root))
  }
}

fn validate_target(folder: String) -> Result(Nil, InitError) {
  let path = join(folder, target)
  validate_target_presence(exists(filepath: path, follow_links: False), path:)
}

fn validate_target_presence(
  found: Result(Bool, FileError),
  path path: String,
) -> Result(Nil, InitError) {
  case found {
    Ok(False) -> Ok(Nil)
    Ok(True) -> Error(FileExists)
    Error(cause) -> Error(FileUnreadable(path:, cause:))
  }
}

fn find_start(
  folder: String,
  package: Option(String),
) -> Result(Start, InitError) {
  case package {
    None -> Ok(Blank)
    Some(name) -> find_package_start(folder, name)
  }
}

fn find_package_start(
  folder: String,
  name: String,
) -> Result(Start, InitError) {
  use directory <- try(find_package_directory(folder, name))
  let path = join(directory, "src/" <> name <> ".gleam")
  use source <- try(
    read(join(folder, path))
    |> map_error(FileUnreadable(path, _)),
  )
  use module <- try(
    glance.module(source)
    |> map_error(create_unparseable(_, path:, source:)),
  )
  find_package_function(module, package: name, path: path)
}

fn create_unparseable(
  error: glance.Error,
  path path: String,
  source source: String,
) -> InitError {
  let byte = case error {
    UnexpectedToken(position:, ..) -> position.byte_offset
    UnexpectedEndOfInput -> byte.get_utf8_byte_count(source)
  }
  let #(line, column) = byte_to_position(source, byte)
  PackageUnparseable(path:, line:, column:)
}

/// Where the source of a dependency is: its path for a local dependency,
/// and else the folder where Gleam downloaded it.
fn find_package_directory(
  folder: String,
  name: String,
) -> Result(String, InitError) {
  use text <- try(load_manifest(folder))
  use manifest <- try(parse(text) |> map_error(ManifestUnparseable))
  use packages <- try(
    get_array(manifest, ["packages"])
    |> map_error(ManifestWrongShape),
  )
  packages
  |> filter_map(as_table)
  |> find(has_package_name(_, name))
  |> replace_error(NotDependency(name))
  |> try(get_source_directory(_, name))
}

fn load_manifest(folder: String) -> Result(String, InitError) {
  let path = join(folder, "manifest.toml")
  validate_manifest(read(path), path:)
}

fn validate_manifest(
  read: Result(String, FileError),
  path path: String,
) -> Result(String, InitError) {
  case read {
    Ok(text) -> Ok(text)
    Error(Enoent) -> Error(NoManifest)
    Error(cause) -> Error(FileUnreadable(path:, cause:))
  }
}

fn has_package_name(entry: Dict(String, Toml), name: String) -> Bool {
  get_string(entry, ["name"]) == Ok(name)
}

/// A local package is at the path that the manifest gives; a package from
/// Hex or Git is in `build/packages`.
fn get_source_directory(
  entry: Dict(String, Toml),
  name: String,
) -> Result(String, InitError) {
  use source <- try(
    get_string(entry, ["source"]) |> map_error(ManifestWrongShape),
  )
  case source {
    "local" -> get_string(entry, ["path"]) |> map_error(ManifestWrongShape)
    _other -> Ok("build/packages/" <> name)
  }
}

/// The one public function of the module with no parameter that gives a
/// `RulePackage` of Dream Quality.
fn find_package_function(
  module: Module,
  package package: String,
  path path: String,
) -> Result(Start, InitError) {
  let functions =
    list.map(module.functions, get_definition)
    |> sort(compare_places)
  let package_type = get_type_names(module.imports, "RulePackage")
  let rule_type = get_type_names(module.imports, "Rule")
  validate_package_function(
    filter(functions, is_start_function(_, package_type)),
    rules: functions
      |> filter(is_start_function(_, rule_type))
      |> list.map(get_function_name),
    package:,
    path:,
  )
}

/// The start from the one function that gives the rule package. An error
/// when the module has none, or more than one.
fn validate_package_function(
  candidates: List(Function),
  rules rules: List(String),
  package package: String,
  path path: String,
) -> Result(Start, InitError) {
  case candidates {
    [function] -> Ok(FromPackage(package:, function: function.name, rules:))
    [] -> Error(NoPackageFunction(path))
    many -> Error(ManyPackageFunctions(path, list.map(many, get_function_name)))
  }
}

fn compare_places(a: Function, b: Function) -> Order {
  int.compare(a.location.start, b.location.start)
}

fn get_definition(definition: Definition(Function)) -> Function {
  definition.definition
}

fn get_function_name(function: Function) -> String {
  function.name
}

/// The ways that the module can write a type of Dream Quality: `#(None,
/// name)` for an unqualified import, and `#(Some(alias), name)` for the
/// module `dream_quality` under its alias.
fn get_type_names(
  imports: List(Definition(Import)),
  name: String,
) -> List(#(Option(String), String)) {
  imports
  |> list.map(get_definition_import)
  |> filter(is_tool_import)
  |> flat_map(get_import_type_names(_, name))
}

fn get_definition_import(definition: Definition(Import)) -> Import {
  definition.definition
}

fn is_tool_import(import_: Import) -> Bool {
  import_.module == "dream_quality"
}

fn get_import_type_names(
  import_: Import,
  name: String,
) -> List(#(Option(String), String)) {
  let qualified = get_qualified_type_names(import_.alias, name)
  let unqualified =
    import_.unqualified_types
    |> filter(is_import_of(_, name))
    |> list.map(get_local_type_name)
  append(qualified, unqualified)
}

/// The type written with the name of its module, as `dream_quality.Rule`.
fn get_qualified_type_names(
  alias: Option(AssignmentName),
  name: String,
) -> List(#(Option(String), String)) {
  case alias {
    None -> [#(Some("dream_quality"), name)]
    Some(Named(alias)) -> [#(Some(alias), name)]
    Some(Discarded(_)) -> []
  }
}

fn is_import_of(item: UnqualifiedImport, name: String) -> Bool {
  item.name == name
}

fn get_local_type_name(item: UnqualifiedImport) -> #(Option(String), String) {
  #(None, unwrap(item.alias, item.name))
}

fn is_start_function(
  function: Function,
  names: List(#(Option(String), String)),
) -> Bool {
  case function.publicity, function.parameters, function.return {
    Public, [], Some(NamedType(name:, module:, parameters: [], ..)) ->
      contains(names, #(module, name))
    _, _, _ -> False
  }
}

/// With `--root`, when this folder is inside the root, a pattern for this
/// folder: its files belong to the project of the standards, and not to
/// the package that the standards check.
fn get_project_exclude(folder: String, root: Option(String)) -> Option(String) {
  use root <- then(root)
  let here = get_absolute_path(folder)
  let package = get_absolute_path(join(folder, root))
  case starts_with(here, package <> "/") {
    True -> Some(drop_start(here, length(package) + 1) <> "/**")
    False -> None
  }
}

@external(erlang, "dream_quality_main", "get_current_folder")
fn get_current_folder() -> String

/// The path from the root of the file system, with no `.` or `..` part.
fn get_absolute_path(path: String) -> String {
  let full = case starts_with(path, "/") {
    True -> path
    False -> get_current_folder() <> "/" <> path
  }
  "/"
  <> {
    split(full, "/")
    |> fold([], add_path_part)
    |> reverse
    |> string.join("/")
  }
}

fn add_path_part(parts: List(String), part: String) -> List(String) {
  case part, parts {
    "", _ | ".", _ -> parts
    "..", [_, ..rest] -> rest
    "..", [] -> []
    _, _ -> [part, ..parts]
  }
}

/// The text of the file, as `gleam format` writes it: the imports in order
/// of their modules, and a line longer than 80 characters broken in two.
fn format_source(
  start start: Start,
  team team: String,
  root root: Option(String),
  exclude exclude: Option(String),
) -> String {
  let imports =
    [
      #("dream_quality/command", ["run_command_line"]),
      #(
        "dream_quality/standards",
        flatten([
          ["type Standards"],
          get_start_names(start),
          [
            "create_standards",
            "set_agent_document",
            "set_baseline",
            "set_document",
          ],
          get_option_names(exclude, "set_exclude"),
          get_option_names(root, "set_root"),
        ]),
      ),
      ..get_start_import(start, team)
    ]
    |> sort(compare_imports)
    |> list.map(format_import)
  let steps =
    flatten([
      get_start_steps(start, team),
      values([
        option.map(root, format_root_step),
        option.map(exclude, format_exclude_step),
      ]),
    ])
  flatten([
    imports,
    ["", "pub fn main() -> Nil {", format_main_call(team), "}", ""],
    [
      "/// The standards of the package, for `main`.",
      "pub fn " <> team <> "() -> Standards {",
      "  create_standards()",
    ],
    steps,
    [
      format_step("set_document", format_string(document)),
      format_step("set_baseline", format_string(baseline_folder)),
      format_step("set_agent_document", format_string(agent_document)),
    ],
    ["}", ""],
  ])
  |> string.join("\n")
}

fn get_start_names(start: Start) -> List(String) {
  case start {
    Blank -> []
    FromPackage(..) -> ["add_package"]
  }
}

fn get_option_names(value: Option(String), name: String) -> List(String) {
  case value {
    Some(_) -> [name]
    None -> []
  }
}

/// The import of the rule package. When its function has the name of the
/// function of the team, the module is imported whole, and the step calls
/// the function through it.
fn get_start_import(
  start: Start,
  team: String,
) -> List(#(String, List(String))) {
  case start {
    Blank -> []
    FromPackage(package:, function:, ..) if function == team -> [
      #(package, []),
    ]
    FromPackage(package:, function:, ..) -> [#(package, [function])]
  }
}

fn get_start_steps(start: Start, team: String) -> List(String) {
  case start {
    Blank -> []
    FromPackage(package:, function:, ..) if function == team -> [
      format_step(
        "add_package",
        get_last_segment(package) <> "." <> function <> "()",
      ),
    ]
    FromPackage(function:, ..) -> [format_step("add_package", function <> "()")]
  }
}

/// The function of the team: `create_<package>_standards`, from the name
/// of the package. A name that is not a Gleam name makes no function name.
fn get_team_function(name: String) -> Result(String, InitError) {
  case is_gleam_name(name) {
    True -> Ok("create_" <> name <> "_standards")
    False -> Error(NoGleamName(name:))
  }
}

/// Whether the name is a name of a Gleam package: a lower-case letter, then
/// lower-case letters, digits and `_`.
fn is_gleam_name(name: String) -> Bool {
  case pop_grapheme(name) {
    Ok(#(first, rest)) ->
      is_lower_letter(first) && all(to_graphemes(rest), is_name_character)
    Error(Nil) -> False
  }
}

fn is_name_character(character: String) -> Bool {
  is_lower_letter(character) || is_digit_or_underscore(character)
}

fn is_digit_or_underscore(character: String) -> Bool {
  is_digit(character) || character == "_"
}

fn is_lower_letter(character: String) -> Bool {
  string.contains("abcdefghijklmnopqrstuvwxyz", character)
}

fn is_digit(character: String) -> Bool {
  string.contains("0123456789", character)
}

/// The call in `main`, broken in two as `gleam format` breaks it when it is
/// longer than 80 characters.
fn format_main_call(team: String) -> String {
  let line = "  run_command_line(" <> team <> "())"
  case length(line) <= 80 {
    True -> line
    False -> "  run_command_line(\n    " <> team <> "(),\n  )"
  }
}

fn compare_imports(
  a: #(String, List(String)),
  b: #(String, List(String)),
) -> Order {
  string.compare(a.0, b.0)
}

fn format_import(import_: #(String, List(String))) -> String {
  case import_ {
    #(module, []) -> "import " <> module
    #(module, names) -> format_names_import(module, names)
  }
}

fn format_names_import(module: String, names: List(String)) -> String {
  let line = "import " <> module <> ".{" <> string.join(names, ", ") <> "}"
  case length(line) <= 80 {
    True -> line
    False -> "import " <> module <> ".{\n" <> format_name_lines(names) <> "\n}"
  }
}

/// The names, two spaces in and each with a comma, on lines of at most 80
/// characters, as `gleam format` fills them.
fn format_name_lines(names: List(String)) -> String {
  names
  |> fold([], add_name)
  |> reverse
  |> string.join("\n")
}

fn add_name(lines: List(String), name: String) -> List(String) {
  case lines {
    [line, ..rest] -> add_to_line(line, name:, rest:)
    [] -> ["  " <> name <> ","]
  }
}

fn add_to_line(
  line: String,
  name name: String,
  rest rest: List(String),
) -> List(String) {
  let longer = line <> " " <> name <> ","
  case length(longer) <= 80 {
    True -> [longer, ..rest]
    False -> ["  " <> name <> ",", line, ..rest]
  }
}

fn format_root_step(root: String) -> String {
  format_step("set_root", format_string(root))
}

fn format_exclude_step(pattern: String) -> String {
  let line = "  |> set_exclude([" <> format_string(pattern) <> "])"
  case length(line) <= 80 {
    True -> line
    False -> "  |> set_exclude([\n    " <> format_string(pattern) <> ",\n  ])"
  }
}

/// One step of the pipe, with one argument.
fn format_step(name: String, argument: String) -> String {
  let line = "  |> " <> name <> "(" <> argument <> ")"
  case length(line) <= 80 {
    True -> line
    False -> "  |> " <> name <> "(\n    " <> argument <> ",\n  )"
  }
}

fn format_string(text: String) -> String {
  "\""
  <> {
    text
    |> replace("\\", "\\\\")
    |> replace("\"", "\\\"")
  }
  <> "\""
}

fn save_target(folder: String, source: String) -> Result(Nil, InitError) {
  let directory = join(folder, "dev")
  let path = join(folder, target)
  use _ <- try(
    create_directory_all(directory)
    |> map_error(NotWritten(directory, _)),
  )
  write(to: path, contents: source)
  |> map_error(NotWritten(path, _))
}

/// Writes `STANDARDS.md` and `AGENTS.md` in the folder of the package,
/// each with a heading and its two markers. The first full run writes the
/// rules between them. A file that exists stays as it is.
///
/// Returns which files `init` wrote.
fn save_documents(folder: String) -> Result(Written, InitError) {
  use name <- try(load_package_name(folder) |> map_error(SystemFailed))
  let markers = create_agent_markers(name)
  use document <- try(save_new_file(
    join(folder, document),
    contents: "# Standards\n\n" <> start_marker <> "\n\n" <> end_marker <> "\n",
  ))
  use agents <- try(save_new_file(
    join(folder, agent_document),
    contents: "# Agents\n\n" <> markers.start <> "\n\n" <> markers.end <> "\n",
  ))
  Ok(Written(document:, agents:, markers:))
}

fn save_new_file(
  path: String,
  contents contents: String,
) -> Result(Bool, InitError) {
  use found <- try(
    exists(filepath: path, follow_links: False)
    |> map_error(FileUnreadable(path:, cause: _)),
  )
  case found {
    True -> Ok(False)
    False -> create_file(path, contents:)
  }
}

fn create_file(
  path: String,
  contents contents: String,
) -> Result(Bool, InitError) {
  write(to: path, contents:)
  |> map_error(NotWritten(path, _))
  |> result.replace(True)
}

/// What `init` prints after it wrote the file: what it wrote, and the
/// next steps.
fn format_next_steps(
  start start: Start,
  root root: Option(String),
  exclude exclude: Option(String),
  written written: Written,
) -> String {
  flatten([
    format_written(written),
    get_root_lines(root, exclude),
    [""],
    get_start_lines(start),
  ])
  |> string.join("\n")
}

fn format_written(written: Written) -> List(String) {
  [
    ["Wrote " <> format_names(written) <> "."],
    format_document_lines(written.document),
    format_agent_lines(written),
    baseline_lines,
  ]
  |> flatten
}

/// What a new user needs to know of the baseline, which is on from the
/// start: when a run writes it, how to accept problems, and how to have
/// none.
const baseline_lines = [
  "A full run with no problem outside the baseline writes it into "
    <> baseline_folder
    <> ". Commit that folder with your code.",
  "To accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE",
  "For no baseline, remove the line set_baseline.",
]

fn format_names(written: Written) -> String {
  case written.document, written.agents {
    True, True -> target <> ", " <> document <> " and " <> agent_document
    True, False -> target <> " and " <> document
    False, True -> target <> " and " <> agent_document
    False, False -> target
  }
}

fn format_document_lines(written: Bool) -> List(String) {
  case written {
    True -> [
      "Each full run writes the rules into "
      <> document
      <> ", between its two markers. Your own text around them stays.",
    ]
    False -> [
      document
      <> " exists, so init did not change it. Each full run writes the rules between the lines "
      <> start_marker
      <> " and "
      <> end_marker
      <> " in it, so add them if they are not there.",
    ]
  }
}

fn format_agent_lines(written: Written) -> List(String) {
  case written.agents {
    True -> [
      "Each full run writes the rules for agents into "
      <> agent_document
      <> ", between its two markers. Your own text around them stays.",
    ]
    False -> [
      agent_document
        <> " exists, so init did not change it. Each full run writes the rules for agents between these two lines in it, so add them if they are not there:",
      written.markers.start,
      written.markers.end,
    ]
  }
}

fn get_root_lines(
  root: Option(String),
  exclude: Option(String),
) -> List(String) {
  case root, exclude {
    None, _ -> []
    Some(root), None -> [
      "It checks the package in the folder \""
      <> root
      <> "\". Run it from this folder.",
    ]
    Some(root), Some(pattern) -> [
      "It checks the package in the folder \""
      <> root
      <> "\". Run it from this folder. It leaves out "
      <> pattern
      <> ", the files of this project.",
    ]
  }
}

fn get_start_lines(start: Start) -> List(String) {
  case start {
    Blank -> [
      "No rule is on yet. Next:",
      "1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html",
      "2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html",
      "3. Run the checks: gleam run -m our_standards",
      "Until you add a rule, the run says that no rule is on, and stops with exit code 2.",
    ]
    FromPackage(package:, rules:, ..) ->
      flatten([
        [
          "All rules of " <> package <> " are on. Next:",
          "1. Run the checks: gleam run -m our_standards",
        ],
        get_change_lines(package, rules),
        ["Each run shows what you changed."],
      ])
  }
}

fn get_change_lines(package: String, rules: List(String)) -> List(String) {
  case rules {
    [] -> [
      "2. Change a rule with set_rule, and give it your form of the rule.",
      "3. Turn a rule off with set_rule and set_severity(Off).",
    ]
    [first, ..] -> [
      "2. Change a rule with set_rule, and give it your form of the rule. Import set_rule from dream_quality/standards, set_severity from dream_quality, and Warn from dream_quality/severity:",
      "   |> set_rule("
        <> package
        <> "."
        <> first
        <> "() |> set_severity(Warn))",
      "3. Turn a rule off in the same way, with Off in place of Warn.",
    ]
  }
}

fn format_error(error: InitError) -> String {
  case error {
    WrongArgument(argument:) ->
      "unknown argument of init: "
      <> argument
      <> ". init takes --package=NAME and --root=FOLDER"
    NoPackageHere ->
      "this folder has no gleam.toml: run init in the folder of a Gleam package, or make one with gleam new"
    NoPackageAtRoot(root:) ->
      "the folder "
      <> root
      <> " of --root has no gleam.toml: give the folder of the package that the standards check, relative to this folder"
    FileExists ->
      target
      <> " is there already, and init never changes a file. Change it yourself, or remove it and run init again"
    NoManifest ->
      "this package has no manifest.toml yet: add the rule package with gleam add, then run init again"
    ManifestUnparseable(cause:) ->
      "manifest.toml does not parse: "
      <> format_parse_error(cause)
      <> ". Remove it, and let gleam write it again"
    ManifestWrongShape(cause:) ->
      "manifest.toml has no list of packages: "
      <> format_get_error(cause)
      <> ". Remove it, and let gleam write it again"
    NotDependency(package:) ->
      package
      <> " is not a dependency of this package: add it with gleam add --dev "
      <> package
      <> ", or with gleam add "
      <> package
      <> " in a project of its own, then run init again"
    SystemFailed(failure:) -> format_failure(failure)
    FileUnreadable(path:, cause:) ->
      "could not read " <> path <> ": " <> describe_error(cause)
    PackageUnparseable(path:, line:, column:) ->
      path
      <> " does not parse at line "
      <> to_string(line)
      <> ", column "
      <> to_string(column)
      <> ", so init wrote nothing"
    NoPackageFunction(path:) ->
      path
      <> " has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage"
    ManyPackageFunctions(path:, names:) ->
      path
      <> " has more than one public function that gives a RulePackage: "
      <> string.join(names, ", ")
      <> ". init cannot choose, so it wrote nothing. Write "
      <> target
      <> " yourself, with the one that you want"
    NoGleamName(name:) ->
      "the name of the package, \""
      <> name
      <> "\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again"
    NotWritten(path:, cause:) ->
      "could not write " <> path <> ": " <> describe_error(cause)
  }
}

fn format_parse_error(error: ParseError) -> String {
  case error {
    Unexpected(got:, expected:) ->
      "found " <> got <> " where " <> expected <> " must be"
    KeyAlreadyInUse(key:) ->
      "the key " <> string.join(key, ".") <> " is there two times"
  }
}

fn format_get_error(error: GetError) -> String {
  case error {
    NotFound(key:) -> "no key " <> string.join(key, ".")
    WrongType(key:, expected:, got:) ->
      "the key "
      <> string.join(key, ".")
      <> " is "
      <> got
      <> ", not "
      <> expected
  }
}

/// The path inside the folder. A path from the root of the file system
/// stays as it is.
fn join(folder: String, path: String) -> String {
  case folder, starts_with(path, "/") {
    _, True | ".", False -> path
    _, False -> folder <> "/" <> path
  }
}
