//// The readers of the public types of a package, through a rule that reads
//// types: the package, the target, the modules, and the items of each
//// module, also for a module or a name that the package does not have.
//// The run reports each line of the rule once, in the order of the text.

import dream_quality.{
  type Finding, type Problem, OnTypes, create_file_finding, create_rule,
}
import dream_quality/sample.{
  type Sample, add_file, create_sample, get_problems, run_rule,
}
import dream_quality/types.{
  type PublicAlias, type PublicConstant, type PublicFunction, type PublicType,
  type PublicTypes, get_aliases, get_constants, get_custom_types, get_function,
  get_functions, get_modules, get_package_name, get_target, has_module,
  has_public_type, is_prelude_type,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/bool.{to_string}
import gleam/list.{map, unique}
import gleam/option.{type Option, None, Some}
import gleam/result.{replace_error}
import gleam/string.{join}

pub fn tests() -> TestSuite {
  describe("the readers of the public types of a package", [
    it("gives the package, the target and the modules in order", fn() {
      // Act
      let found = run_types_rule(format_package_lines)

      // Assert
      found
      |> should
      |> be_equal(
        Ok([
          "has create_shop_sample/cart True, create_shop_sample/carts False, create_shop_sample/internal/secret False",
          "modules create_shop_sample, create_shop_sample/cart",
          "package create_shop_sample",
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
          "function total in create_shop_sample/cart True, in create_shop_sample False, Cart False",
          "public type Line True, Price True, total False, empty False, Line in create_shop_sample False",
          "create_shop_sample/cart functions own_total total, types Cart Line, aliases Price, constants empty",
        ]),
      )
      |> or_fail_with("Expected each item in create_shop_sample/cart only")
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
  map(describe(types), create_file_finding(
    "src/create_shop_sample.gleam",
    message: _,
  ))
}

fn get_problem_message(problem: Problem) -> String {
  problem.message
}

fn format_package_lines(types: PublicTypes) -> List(String) {
  [
    "package " <> get_package_name(types),
    "target " <> get_target(types),
    "modules " <> join(get_modules(types), ", "),
    "has create_shop_sample/cart "
      <> to_string(has_module(types, "create_shop_sample/cart"))
      <> ", create_shop_sample/carts "
      <> to_string(has_module(types, "create_shop_sample/carts"))
      <> ", create_shop_sample/internal/secret "
      <> to_string(has_module(types, "create_shop_sample/internal/secret")),
  ]
}

fn format_item_lines(types: PublicTypes) -> List(String) {
  [
    "function total in create_shop_sample/cart "
      <> format_found(get_function(
      types,
      module: "create_shop_sample/cart",
      name: "total",
    ))
      <> ", in create_shop_sample "
      <> format_found(get_function(
      types,
      module: "create_shop_sample",
      name: "total",
    ))
      <> ", Cart "
      <> format_found(get_function(
      types,
      module: "create_shop_sample/cart",
      name: "Cart",
    )),
    format_module_items(types, "create_shop_sample/cart"),
    format_module_items(types, "billing"),
    "public type Line "
      <> format_type_presence(
      types,
      module: "create_shop_sample/cart",
      name: "Line",
    )
      <> ", Price "
      <> format_type_presence(
      types,
      module: "create_shop_sample/cart",
      name: "Price",
    )
      <> ", total "
      <> format_type_presence(
      types,
      module: "create_shop_sample/cart",
      name: "total",
    )
      <> ", empty "
      <> format_type_presence(
      types,
      module: "create_shop_sample/cart",
      name: "empty",
    )
      <> ", Line in create_shop_sample "
      <> format_type_presence(types, module: "create_shop_sample", name: "Line"),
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
  case get_function(types, module: "create_shop_sample/cart", name: function) {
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
    source: "name = \"create_shop_sample\"\nversion = \"1.0.0\"\ntarget = \"javascript\"\n",
  )
  |> add_file(
    path: "src/create_shop_sample.gleam",
    source: "pub const name = \"create_shop_sample\"\n",
  )
  |> add_file(
    path: "src/create_shop_sample/cart.gleam",
    source: "import create_shop_sample/internal/secret\n\npub type Cart {\n  Cart(lines: List(Line))\n}\n\npub type Line {\n  Line(price: Price)\n}\n\npub type Price =\n  Float\n\npub const empty = Cart([])\n\npub fn total(_cart: Cart) -> Float {\n  0.0\n}\n\npub fn own_total(_cart: Cart) -> secret.Float {\n  secret.Float\n}\n",
  )
  |> add_file(
    path: "src/create_shop_sample/internal/secret.gleam",
    source: "pub type Float {\n  Float\n}\n",
  )
}
