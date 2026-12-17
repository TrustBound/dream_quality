//// The word `init`: writes the first `dev/our_standards.gleam` of a
//// package. It starts blank, or from a rule package. It never changes a
//// file that exists.

import dream_quality
import dream_quality/internal/byte
import dream_quality/internal/cli.{type CliOutcome, CliOutcome}
import glance.{type Definition, type Function, type Import, type Module}
import gleam/dict.{type Dict}
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/result
import gleam/string
import simplifile
import tom.{type Toml}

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
  ManifestUnparseable(cause: tom.ParseError)
  ManifestWrongShape(cause: tom.GetError)
  NotDependency(package: String)
  FileUnreadable(path: String, cause: simplifile.FileError)
  PackageUnparseable(path: String, line: Int, column: Int)
  NoPackageFunction(path: String)
  ManyPackageFunctions(path: String, names: List(String))
  NotWritten(path: String, cause: simplifile.FileError)
}

/// What the file starts from: nothing, or a rule package with the name of
/// its module, its function that gives the package, and the names of its
/// functions that give a rule.
type Start {
  Blank
  FromPackage(package: String, function: String, rules: List(String))
}

const target = "dev/our_standards.gleam"

/// Runs `init` in `folder`, the folder of the package, with the arguments
/// after the word. Returns exit code 0 and the next steps when it wrote the
/// file, and exit code 2 and the reason when it wrote nothing.
pub fn run_init(arguments: List(String), folder: String) -> CliOutcome {
  case write_start(arguments, folder) {
    Ok(text) -> CliOutcome(exit_code: 0, output: text)
    Error(error) -> CliOutcome(exit_code: 2, output: format_error(error))
  }
}

fn write_start(
  arguments: List(String),
  folder: String,
) -> Result(String, InitError) {
  use request <- result.try(parse_request(arguments, Request(None, None)))
  use _ <- result.try(check_package(folder, NoPackageHere))
  use _ <- result.try(check_root(folder, request.root))
  use _ <- result.try(check_target(folder))
  use start <- result.try(find_start(folder, request.package))
  let exclude = get_project_exclude(folder, request.root)
  use _ <- result.try(write_target(
    folder,
    format_source(start:, root: request.root, exclude:),
  ))
  Ok(format_next_steps(start:, root: request.root, exclude:))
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

fn check_package(folder: String, missing: InitError) -> Result(Nil, InitError) {
  let path = join(folder, "gleam.toml")
  case simplifile.is_file(path) {
    Ok(True) -> Ok(Nil)
    Ok(False) -> Error(missing)
    Error(cause) -> Error(FileUnreadable(path:, cause:))
  }
}

fn check_root(folder: String, root: Option(String)) -> Result(Nil, InitError) {
  case root {
    None -> Ok(Nil)
    Some(root) -> check_package(join(folder, root), NoPackageAtRoot(root))
  }
}

fn check_target(folder: String) -> Result(Nil, InitError) {
  let path = join(folder, target)
  case simplifile.exists(filepath: path, follow_links: False) {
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
  use directory <- result.try(find_package_directory(folder, name))
  let path = join(directory, "src/" <> name <> ".gleam")
  use source <- result.try(
    simplifile.read(join(folder, path))
    |> result.map_error(FileUnreadable(path, _)),
  )
  use module <- result.try(
    glance.module(source)
    |> result.map_error(create_unparseable(_, path:, source:)),
  )
  find_package_function(module, package: name, path: path)
}

fn create_unparseable(
  error: glance.Error,
  path path: String,
  source source: String,
) -> InitError {
  let byte = case error {
    glance.UnexpectedToken(position:, ..) -> position.byte_offset
    glance.UnexpectedEndOfInput -> byte.get_utf8_byte_count(source)
  }
  let #(line, column) = dream_quality.byte_to_position(source, byte)
  PackageUnparseable(path:, line:, column:)
}

/// Where the source of a dependency is: its path for a local dependency,
/// and else the folder where Gleam downloaded it.
fn find_package_directory(
  folder: String,
  name: String,
) -> Result(String, InitError) {
  use text <- result.try(read_manifest(folder))
  use manifest <- result.try(
    tom.parse(text) |> result.map_error(ManifestUnparseable),
  )
  use packages <- result.try(
    tom.get_array(manifest, ["packages"])
    |> result.map_error(ManifestWrongShape),
  )
  packages
  |> list.filter_map(tom.as_table)
  |> list.find(has_package_name(_, name))
  |> result.replace_error(NotDependency(name))
  |> result.map(get_source_directory(_, name))
}

fn read_manifest(folder: String) -> Result(String, InitError) {
  let path = join(folder, "manifest.toml")
  case simplifile.read(path) {
    Ok(text) -> Ok(text)
    Error(simplifile.Enoent) -> Error(NoManifest)
    Error(cause) -> Error(FileUnreadable(path:, cause:))
  }
}

fn has_package_name(entry: Dict(String, Toml), name: String) -> Bool {
  tom.get_string(entry, ["name"]) == Ok(name)
}

fn get_source_directory(entry: Dict(String, Toml), name: String) -> String {
  case tom.get_string(entry, ["source"]), tom.get_string(entry, ["path"]) {
    Ok("local"), Ok(path) -> path
    _, _ -> "build/packages/" <> name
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
    |> list.sort(compare_places)
  let package_type = get_type_names(module.imports, "RulePackage")
  let rule_type = get_type_names(module.imports, "Rule")
  case list.filter(functions, gives_type(_, package_type)) {
    [function] ->
      Ok(FromPackage(
        package:,
        function: function.name,
        rules: functions
          |> list.filter(gives_type(_, rule_type))
          |> list.map(get_function_name),
      ))
    [] -> Error(NoPackageFunction(path))
    many -> Error(ManyPackageFunctions(path, list.map(many, get_function_name)))
  }
}

fn compare_places(a: Function, b: Function) -> order.Order {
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
  |> list.filter(is_tool_import)
  |> list.flat_map(get_import_type_names(_, name))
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
  let qualified = case import_.alias {
    None -> [#(Some("dream_quality"), name)]
    Some(glance.Named(alias)) -> [#(Some(alias), name)]
    Some(glance.Discarded(_)) -> []
  }
  let unqualified =
    import_.unqualified_types
    |> list.filter(is_import_of(_, name))
    |> list.map(get_local_type_name)
  list.append(qualified, unqualified)
}

fn is_import_of(item: glance.UnqualifiedImport, name: String) -> Bool {
  item.name == name
}

fn get_local_type_name(
  item: glance.UnqualifiedImport,
) -> #(Option(String), String) {
  #(None, option.unwrap(item.alias, item.name))
}

fn gives_type(
  function: Function,
  names: List(#(Option(String), String)),
) -> Bool {
  case function.publicity, function.parameters, function.return {
    glance.Public,
      [],
      Some(glance.NamedType(name:, module:, parameters: [], ..))
    -> list.contains(names, #(module, name))
    _, _, _ -> False
  }
}

/// With `--root`, when this folder is inside the root, a pattern for this
/// folder: its files belong to the project of the standards, and not to
/// the package that the standards check.
fn get_project_exclude(folder: String, root: Option(String)) -> Option(String) {
  use root <- option.then(root)
  let here = get_absolute_path(folder)
  let package = get_absolute_path(join(folder, root))
  case string.starts_with(here, package <> "/") {
    True -> Some(string.drop_start(here, string.length(package) + 1) <> "/**")
    False -> None
  }
}

@external(erlang, "dream_quality_main", "get_cwd")
fn get_cwd() -> String

/// The path from the root of the file system, with no `.` or `..` part.
fn get_absolute_path(path: String) -> String {
  let full = case string.starts_with(path, "/") {
    True -> path
    False -> get_cwd() <> "/" <> path
  }
  "/"
  <> {
    string.split(full, "/")
    |> list.fold([], add_path_part)
    |> list.reverse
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
  root root: Option(String),
  exclude exclude: Option(String),
) -> String {
  let imports =
    [
      #("dream_quality/command", ["run_command"]),
      #(
        "dream_quality/standards",
        list.flatten([
          get_start_names(start),
          ["create_standards"],
          get_option_names(exclude, "set_exclude"),
          get_option_names(root, "set_root"),
        ]),
      ),
      ..get_start_import(start)
    ]
    |> list.sort(compare_imports)
    |> list.map(format_import)
  let steps =
    list.flatten([
      get_start_steps(start),
      option.values([
        option.map(root, format_root_step),
        option.map(exclude, format_exclude_step),
      ]),
    ])
  list.flatten([
    imports,
    ["", "pub fn main() -> Nil {", "  create_standards()"],
    steps,
    ["  |> run_command", "}", ""],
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

fn get_start_import(start: Start) -> List(#(String, List(String))) {
  case start {
    Blank -> []
    FromPackage(package:, function:, ..) -> [#(package, [function])]
  }
}

fn get_start_steps(start: Start) -> List(String) {
  case start {
    Blank -> []
    FromPackage(function:, ..) -> [format_step("add_package", function <> "()")]
  }
}

fn compare_imports(
  a: #(String, List(String)),
  b: #(String, List(String)),
) -> order.Order {
  string.compare(a.0, b.0)
}

fn format_import(import_: #(String, List(String))) -> String {
  let #(module, names) = import_
  let line = "import " <> module <> ".{" <> string.join(names, ", ") <> "}"
  case string.length(line) <= 80 {
    True -> line
    False ->
      "import " <> module <> ".{\n  " <> string.join(names, ", ") <> ",\n}"
  }
}

fn format_root_step(root: String) -> String {
  format_step("set_root", format_string(root))
}

fn format_exclude_step(pattern: String) -> String {
  let line = "  |> set_exclude([" <> format_string(pattern) <> "])"
  case string.length(line) <= 80 {
    True -> line
    False -> "  |> set_exclude([\n    " <> format_string(pattern) <> ",\n  ])"
  }
}

/// One step of the pipe, with one argument.
fn format_step(name: String, argument: String) -> String {
  let line = "  |> " <> name <> "(" <> argument <> ")"
  case string.length(line) <= 80 {
    True -> line
    False -> "  |> " <> name <> "(\n    " <> argument <> ",\n  )"
  }
}

fn format_string(text: String) -> String {
  "\""
  <> {
    text
    |> string.replace("\\", "\\\\")
    |> string.replace("\"", "\\\"")
  }
  <> "\""
}

fn write_target(folder: String, source: String) -> Result(Nil, InitError) {
  let directory = join(folder, "dev")
  let path = join(folder, target)
  use _ <- result.try(
    simplifile.create_directory_all(directory)
    |> result.map_error(NotWritten(directory, _)),
  )
  simplifile.write(to: path, contents: source)
  |> result.map_error(NotWritten(path, _))
}

/// What `init` prints after it wrote the file: what it wrote, and the
/// next steps.
fn format_next_steps(
  start start: Start,
  root root: Option(String),
  exclude exclude: Option(String),
) -> String {
  list.flatten([
    ["Wrote " <> target <> "."],
    get_root_lines(root, exclude),
    [""],
    get_start_lines(start),
  ])
  |> string.join("\n")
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
      list.flatten([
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
    FileUnreadable(path:, cause:) ->
      "could not read " <> path <> ": " <> simplifile.describe_error(cause)
    PackageUnparseable(path:, line:, column:) ->
      path
      <> " does not parse at line "
      <> int.to_string(line)
      <> ", column "
      <> int.to_string(column)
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
    NotWritten(path:, cause:) ->
      "could not write " <> path <> ": " <> simplifile.describe_error(cause)
  }
}

fn format_parse_error(error: tom.ParseError) -> String {
  case error {
    tom.Unexpected(got:, expected:) ->
      "found " <> got <> " where " <> expected <> " must be"
    tom.KeyAlreadyInUse(key:) ->
      "the key " <> string.join(key, ".") <> " is there two times"
  }
}

fn format_get_error(error: tom.GetError) -> String {
  case error {
    tom.NotFound(key:) -> "no key " <> string.join(key, ".")
    tom.WrongType(key:, expected:, got:) ->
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
  case folder, string.starts_with(path, "/") {
    _, True | ".", False -> path
    _, False -> folder <> "/" <> path
  }
}
