//// The readers of the public types of a package, through a rule that reads
//// types: the package, the target, the modules, and the items of each
//// module, also for a module or a name that the package does not have.
//// The run reports each line of the rule once, in the order of the text.

import dream_quality.{
  type Files, type Finding, type Problem, type Rule, type Settings, OnTypes,
  create_file_finding, create_rule,
}
import dream_quality/sample.{
  type Sample, type SampleError, type SampleRun, TypesUnavailable, add_file,
  create_sample, format_mismatch, get_problems, run_rule, validate_problems,
}
import dream_quality/types.{
  type PublicAlias, type PublicConstant, type PublicFunction, type PublicType,
  type PublicTypes, SampleUnwritten, get_aliases, get_constants,
  get_custom_types, get_function, get_functions, get_modules, get_package_name,
  get_target, has_module, has_public_type, is_prelude_type,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import dream_test/vm.{directory, format_error, new, run}
import fixtures/projects.{create_downloaded_packages}
import gleam/bool.{to_string}
import gleam/io.{print}
import gleam/list.{map, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{map_error, replace_error}
import gleam/string.{join, repeat, split_once}
import simplifile.{describe_error, set_permissions_octal}

pub fn tests() -> TestSuite {
  describe("the readers of the public types of a package", [
    it("says in words that the test kit cannot write a sample", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub const total = 1\n")
        |> add_file(path: get_long_path(), source: "")

      // Act
      let message =
        run_rule(
          sample,
          create_rule(
            name: "Test.Types",
            description: "Reads the types.",
            check: OnTypes(fn(_files, _types, _settings) { [] }),
          ),
        )
        |> validate_problems([])
        |> map_error(format_mismatch)

      // Assert
      message
      |> replace_error_path
      |> should
      |> be_equal(Error(
        "The rule did not run: the test kit cannot write <sample>/"
        <> get_long_path()
        <> ": File name too long",
      ))
      |> or_fail_with("Expected the words for a sample that cannot be written")
    }),
    it("names a dependency of a package whose table is not a table", fn() {
      // Arrange
      let folder =
        create_downloaded_packages("dependencies-text", files: [
          #("coins/gleam.toml", "name = \"coins\"\ndependencies = \"none\"\n"),
          #("coins/src/coins.gleam", "pub const one = 1\n"),
        ])

      // Act
      let outcome = run_sample_in(folder, importing: "coins")

      // Assert
      outcome
      |> should
      |> be_equal(
        "The rule did not run: the dependencies in "
        <> folder
        <> "/build/packages/coins/gleam.toml are String where a table must be",
      )
      |> or_fail_with("Expected the table of dependencies that is a text")
    }),
    it("names a downloaded package that the test kit cannot read", fn() {
      // Arrange
      let folder =
        create_downloaded_packages("locked-package", files: [
          #("locked/gleam.toml", "name = \"locked\"\n"),
        ])
      let locked = folder <> "/build/packages/locked"
      let assert Ok(Nil) = set_permissions_octal(locked, 0o000)

      // Act
      let outcome = run_sample_in(folder, importing: "coins")

      // Assert
      let assert Ok(Nil) = set_permissions_octal(locked, 0o755)
      outcome
      |> should
      |> be_equal(
        "The rule did not run: the rules that read types cannot read "
        <> locked
        <> "/src/coins.gleam: Permission denied",
      )
      |> or_fail_with("Expected the package that cannot be read")
    }),
    it("names the file and its cause when a sample cannot be written", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop.gleam", source: "pub const total = 1\n")
        |> add_file(path: get_long_path(), source: "")

      // Act
      let result =
        run_rule(
          sample,
          create_rule(
            name: "Test.Types",
            description: "Reads the types.",
            check: OnTypes(fn(_files, _types, _settings) { [] }),
          ),
        )

      // Assert
      result
      |> describe_unwritten
      |> should
      |> be_equal(get_long_path() <> ": File name too long")
      |> or_fail_with(
        "Expected the file that cannot be written, with its cause, not a run on a half-written sample",
      )
    }),
    it("gives the package, the target and the modules in order", fn() {
      // Act
      let found = run_types_rule(format_package_lines)

      // Assert
      found
      |> should
      |> be_equal(
        Ok([
          "has shop/cart True, shop/carts False, shop/internal/secret False",
          "modules shop, shop/cart",
          "package shop",
          "target javascript",
        ]),
      )
      |> or_fail_with("Expected the package, the target and the modules")
    }),

    it("finds each item only in its own module, and none elsewhere", fn() {
      // Act
      let found = run_types_rule(format_item_lines)

      // Assert
      found
      |> should
      |> be_equal(
        Ok([
          "billing functions , types , aliases , constants ",
          "function total in shop/cart True, in shop False, Cart False",
          "public type Line True, Price True, total False, empty False, Line in shop False",
          "shop/cart functions own_total total, types Cart Line, aliases Price, constants empty",
        ]),
      )
      |> or_fail_with("Expected each item in shop/cart only")
    }),

    it("is a type of the prelude only with its name in module gleam", fn() {
      // Act
      let found = run_types_rule(format_prelude_lines)

      // Assert
      found
      |> should
      |> be_equal(Ok(["own_total Float False", "total Float True, Int False"]))
      |> or_fail_with("Expected only the Float of the prelude")
    }),
  ])
}

/// The main of the new BEAM of `run_sample_in`: it prints the mismatch of
/// a sample that imports `module`, or `no mismatch`.
pub fn print_sample_outcome(module: String) -> Nil {
  create_sample(
    path: "src/shop.gleam",
    source: "import " <> module <> "\n\npub const total = 1\n",
  )
  |> run_rule(create_types_rule())
  |> validate_problems([])
  |> map_error(format_mismatch)
  |> describe_outcome
  |> print
}

fn run_types_rule(
  describe: fn(PublicTypes) -> List(String),
) -> Result(List(String), String) {
  create_shop_sample()
  |> run_rule(create_rule(
    name: "Test.Types",
    description: "Tells what the readers of the types give.",
    check: OnTypes(fn(_files, types, _settings) {
      create_findings(types, describe:)
    }),
  ))
  |> result.map(get_problems)
  |> result.map(map(_, get_problem_message))
  |> result.map(unique)
  |> replace_error("Expected the sample to compile")
}

fn create_findings(
  types: PublicTypes,
  describe describe: fn(PublicTypes) -> List(String),
) -> List(Finding) {
  map(describe(types), create_file_finding("src/shop.gleam", message: _))
}

fn get_problem_message(problem: Problem) -> String {
  problem.message
}

fn format_package_lines(types: PublicTypes) -> List(String) {
  [
    "package " <> get_package_name(types),
    "target " <> get_target(types),
    "modules " <> join(get_modules(types), ", "),
    "has shop/cart "
      <> to_string(has_module(types, "shop/cart"))
      <> ", shop/carts "
      <> to_string(has_module(types, "shop/carts"))
      <> ", shop/internal/secret "
      <> to_string(has_module(types, "shop/internal/secret")),
  ]
}

fn format_item_lines(types: PublicTypes) -> List(String) {
  [
    "function total in shop/cart "
      <> format_found(get_function(types, module: "shop/cart", name: "total"))
      <> ", in shop "
      <> format_found(get_function(types, module: "shop", name: "total"))
      <> ", Cart "
      <> format_found(get_function(types, module: "shop/cart", name: "Cart")),
    format_module_items(types, "shop/cart"),
    format_module_items(types, "billing"),
    "public type Line "
      <> format_type_presence(types, module: "shop/cart", name: "Line")
      <> ", Price "
      <> format_type_presence(types, module: "shop/cart", name: "Price")
      <> ", total "
      <> format_type_presence(types, module: "shop/cart", name: "total")
      <> ", empty "
      <> format_type_presence(types, module: "shop/cart", name: "empty")
      <> ", Line in shop "
      <> format_type_presence(types, module: "shop", name: "Line"),
  ]
}

fn format_prelude_lines(types: PublicTypes) -> List(String) {
  [
    "total Float "
      <> format_prelude_return(types, function: "total", name: "Float")
      <> ", Int "
      <> format_prelude_return(types, function: "total", name: "Int"),
    "own_total Float "
      <> format_prelude_return(types, function: "own_total", name: "Float"),
  ]
}

fn format_module_items(types: PublicTypes, module: String) -> String {
  module
  <> " functions "
  <> join(map(get_functions(types, module), get_function_name), " ")
  <> ", types "
  <> join(map(get_custom_types(types, module), get_type_name), " ")
  <> ", aliases "
  <> join(map(get_aliases(types, module), get_alias_name), " ")
  <> ", constants "
  <> join(map(get_constants(types, module), get_constant_name), " ")
}

fn format_prelude_return(
  types: PublicTypes,
  function function: String,
  name name: String,
) -> String {
  case get_function(types, module: "shop/cart", name: function) {
    Some(found) -> to_string(is_prelude_type(found.return, name))
    None -> "missing"
  }
}

fn format_type_presence(
  types: PublicTypes,
  module module: String,
  name name: String,
) -> String {
  to_string(has_public_type(types, module:, name:))
}

fn format_found(function: Option(PublicFunction)) -> String {
  case function {
    Some(_) -> "True"
    None -> "False"
  }
}

fn get_function_name(function: PublicFunction) -> String {
  function.name
}

fn get_type_name(custom_type: PublicType) -> String {
  custom_type.name
}

fn get_alias_name(alias: PublicAlias) -> String {
  alias.name
}

fn get_constant_name(constant: PublicConstant) -> String {
  constant.name
}

fn create_shop_sample() -> Sample {
  create_sample(
    path: "gleam.toml",
    source: "name = \"shop\"\nversion = \"1.0.0\"\ntarget = \"javascript\"\n",
  )
  |> add_file(path: "src/shop.gleam", source: "pub const name = \"shop\"\n")
  |> add_file(
    path: "src/shop/cart.gleam",
    source: "import shop/internal/secret\n\npub type Cart {\n  Cart(lines: List(Line))\n}\n\npub type Line {\n  Line(price: Price)\n}\n\npub type Price =\n  Float\n\npub const empty = Cart([])\n\npub fn total(_cart: Cart) -> Float {\n  0.0\n}\n\npub fn own_total(_cart: Cart) -> secret.Float {\n  secret.Float\n}\n",
  )
  |> add_file(
    path: "src/shop/internal/secret.gleam",
    source: "pub type Float {\n  Float\n}\n",
  )
}

fn describe_unwritten(result: Result(SampleRun, SampleError)) -> String {
  case result {
    Error(TypesUnavailable(SampleUnwritten(path:, cause:))) ->
      get_sample_path(path) <> ": " <> describe_error(cause)
    _ -> "another result"
  }
}

/// The path of a file in the folder of the sample, which has a new name in
/// each run.
fn get_sample_path(path: String) -> String {
  case split_once(path, "/src/") {
    Ok(#(_folder, rest)) -> "src/" <> rest
    Error(Nil) -> path
  }
}

/// The message with the folder of the sample, which has a new name in each
/// run, as `<sample>`.
fn replace_error_path(result: Result(Nil, String)) -> Result(Nil, String) {
  map_error(result, replace_sample_folder)
}

fn replace_sample_folder(message: String) -> String {
  case split_once(message, "write "), split_once(message, "/src/") {
    Ok(#(before, _)), Ok(#(_, rest)) -> before <> "write <sample>/src/" <> rest
    _, _ -> message
  }
}

/// Runs a sample that imports `importing` with a rule that reads types, in
/// a new BEAM in `folder`, and gives what it prints.
fn run_sample_in(folder: String, importing module: String) -> String {
  case
    new()
    |> directory(path: folder)
    |> run(main: print_sample_outcome, input: module)
  {
    Ok(outcome) -> outcome.stdout
    Error(error) -> format_error(error)
  }
}

fn create_types_rule() -> Rule {
  create_rule(
    name: "Test.Types",
    description: "Reads the types.",
    check: OnTypes(ignore_types),
  )
}

fn ignore_types(
  _files: Files,
  types _types: PublicTypes,
  settings _settings: Settings,
) -> List(Finding) {
  []
}

fn describe_outcome(outcome: Result(Nil, String)) -> String {
  case outcome {
    Ok(Nil) -> "no mismatch"
    Error(message) -> message
  }
}

/// A file name longer than each system takes, so that the write of the
/// sample fails with the same cause on each system.
fn get_long_path() -> String {
  "src/" <> repeat("a", times: 300) <> ".gleam"
}
