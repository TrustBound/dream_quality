//// The tests of the module dream_quality/rules/modules: one group for each
//// of its rules.

import dream_quality.{Source, Test}
import dream_quality/rules/modules.{
  Constants, Imports, PrivateFunctions, PublicFunctions, Types,
  forbidden_imports, internal_folders, no_module_and_folder,
  no_needless_qualification, part_order,
}
import dream_quality/sample.{
  add_file, create_expected_problem, create_sample, run_rule, set_path,
}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/snapshots.{create_kit_sample_with}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/modules", [
    // The rule Imports.ForbiddenImports: the files import no forbidden module.
    group("Imports.ForbiddenImports", [
      it("reports an import of a hidden module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop/cart_test", kind: Test, lines: [
            "import shop/internal/codec/price",
            "",
            "pub fn tests() -> Int {",
            "  price.encode()",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import shop/internal/codec/price",
            message: "this file imports shop/internal/codec/price, which your standards forbid here: use a module that it may import",
          ),
        ])
        |> or_fail_with("Expected the hidden module to be reported")
      }),
      it("reports an import of a listed module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait() -> Nil {",
            "  process.sleep(1)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import gleam/erlang/process",
            message: "this file imports gleam/erlang/process, which your standards forbid here: use a module that it may import",
          ),
        ])
        |> or_fail_with("Expected the exact name to be reported")
      }),
      it("accepts a module whose name only starts like a listed one", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process_extra",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the whole name to be needed")
      }),
      it("reports the module internal itself, which Gleam also hides", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/internal",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import shop/internal",
            message: "this file imports shop/internal, which your standards forbid here: use a module that it may import",
          ),
        ])
        |> or_fail_with("Expected ** to match no part too")
      }),
      it("accepts a folder whose name only starts like internal", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/internals/codec",
            "",
            "pub fn wait() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_imports(modules: ["*/internal/**", "gleam/erlang/process"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the whole part to be needed")
      }),
    ]),
    // The rule Modules.InternalFolders: a hidden module is in the folder of its job.
    group("Modules.InternalFolders", [
      it("says that it cannot place a module when gleam.toml is missing", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/internal/codec.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "the rule cannot tell whether shop/internal/codec is hidden, because gleam.toml is missing: add the gleam.toml of the package",
          )
          |> set_path("src/shop/internal/codec.gleam"),
        ])
        |> or_fail_with(
          "Expected one finding on the module, and no folder finding",
        )
      }),
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, internal_folders())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("takes the folder of a pattern that ends in /**", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/private/**\"]\n",
          )

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "shop/private/price is directly in private/: move it into the folder of its job, as shop/private/<job>/price",
          ),
        ])
        |> or_fail_with("Expected the folder of the pattern")
      }),
      it("takes no folder from a pattern with a sign in its folder", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/web_internal/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"shop/*_internal/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no folder from the pattern")
      }),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "shop/private/price is directly in private/: move it into the folder of its job, as shop/private/<job>/price",
          )
          |> set_path("src/shop/private/price.gleam"),
        ])
        |> or_fail_with("Expected only the module that gleam.toml hides")
      }),
      it("reports a module directly in internal", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(
            name: "shop/internal/codec",
            kind: Source,
            lines: ["pub fn encode() -> Int {", "  0", "}"],
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn encode",
            message: "shop/internal/codec is directly in internal/: move it into the folder of its job, as shop/internal/<job>/codec",
          ),
        ])
        |> or_fail_with("Expected the module to be reported")
      }),
      it("accepts a module in a folder of its job", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(
            name: "shop/internal/codec/price",
            kind: Source,
            lines: ["pub fn encode() -> Int {", "  0", "}"],
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a folder of a job to pass")
      }),
      it("accepts a folder named internal deeper in the package", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(
            name: "shop/web/internal/codec",
            kind: Source,
            lines: ["pub fn encode() -> Int {", "  0", "}"],
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, internal_folders())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected only the internal folder of the package to count",
        )
      }),
    ]),
    // The rule Modules.NoModuleAndFolder: no name is both a public module and a public folder.
    group("Modules.NoModuleAndFolder", [
      it(
        "says that it cannot place a module beside a pattern that it does not read",
        fn() {
          // Arrange
          let sample =
            create_sample(
              path: "src/shop/cart.gleam",
              source: "pub fn get_one() -> Int {\n  1\n}\n",
            )
            |> add_file(
              path: "gleam.toml",
              source: "name = \"shop\"\ninternal_modules = [\"shop/[ab]*\"]\n",
            )

          // Act
          let problems = run_rule(sample, no_module_and_folder())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "internal_modules",
              message: "the rule cannot tell whether shop/cart is hidden, because it does not read the pattern \"shop/[ab]*\" of internal_modules: write each pattern with folder names, * and **, where ** stands for whole folders",
            )
            |> set_path("gleam.toml"),
          ])
          |> or_fail_with("Expected one finding on the pattern")
        },
      ),
      it("follows the internal_modules of gleam.toml", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/private.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/private/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/internal.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/price.gleam",
            source: "pub fn get_one() -> Int {\n  1\n}\n",
          )
          |> add_file(
            path: "gleam.toml",
            source: "name = \"shop\"\ninternal_modules = [\"$PACKAGE/private/*\"]\n",
          )

        // Act
        let problems = run_rule(sample, no_module_and_folder())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_one",
            message: "shop/internal is a public module, and shop/internal/ is a folder of public modules: give the module or the folder another name",
          )
          |> set_path("src/shop/internal.gleam"),
        ])
        |> or_fail_with(
          "Expected only the folder of modules that gleam.toml leaves public",
        )
      }),
      it("reports a module that is also a folder", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/http.gleam",
            source: "pub fn send() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "src/shop/http/client.gleam",
            source: "pub fn create() -> Int {\n  0\n}\n",
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, no_module_and_folder())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn send",
            message: "shop/http is a public module, and shop/http/ is a folder of public modules: give the module or the folder another name",
          )
          |> set_path("src/shop/http.gleam"),
        ])
        |> or_fail_with("Expected shop/http to be reported")
      }),
      it("accepts the main module and its folder", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop.gleam",
            source: "pub fn send() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "src/shop/http.gleam",
            source: "pub fn create() -> Int {\n  0\n}\n",
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, no_module_and_folder())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the main module to pass")
      }),
      it("accepts a module whose folder only holds hidden modules", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/http.gleam",
            source: "pub fn send() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "src/shop/internal/http/codec.gleam",
            source: "pub fn create() -> Int {\n  0\n}\n",
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, no_module_and_folder())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a hidden folder to pass")
      }),
      it("accepts a module and a folder whose names only start the same", fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop/http.gleam",
            source: "pub fn send() -> Int {\n  0\n}\n",
          )
          |> add_file(
            path: "src/shop/https/client.gleam",
            source: "pub fn create() -> Int {\n  0\n}\n",
          )
          |> add_file(path: "gleam.toml", source: "name = \"shop\"\n")

        // Act
        let problems = run_rule(sample, no_module_and_folder())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the whole name to be needed")
      }),
    ]),
    // The rule Imports.NoNeedlessQualification: a name is qualified only when it clashes.
    group("Imports.NoNeedlessQualification", [
      it("reports a qualified function that clashes with nothing", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map(items, twice)",
            "}",
            "",
            "fn twice(item: Int) -> Int {",
            "  item * 2",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "list.map",
            message: "list.map clashes with no other name: add map to the import of gleam/list, and write map",
          ),
        ])
        |> or_fail_with("Expected list.map to be reported")
      }),
      it("reports a qualified type and constructor", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/option",
            "",
            "pub fn wrap(item: Int) -> option.Option(Int) {",
            "  option.Some(item)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "option.Option",
            message: "option.Option clashes with no other name: add Option to the import of gleam/option, and write Option",
          ),
          create_expected_problem(
            at: "option.Some",
            message: "option.Some clashes with no other name: add Some to the import of gleam/option, and write Some",
          ),
        ])
        |> or_fail_with("Expected the type and the constructor to be reported")
      }),
      it("reports a name through an alias", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/string as text",
            "",
            "pub fn shout(word: String) -> String {",
            "  text.uppercase(word)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "text.uppercase",
            message: "text.uppercase clashes with no other name: add uppercase to the import of gleam/string, and write uppercase",
          ),
        ])
        |> or_fail_with("Expected a name through an alias to be reported")
      }),
      it("accepts a name that two modules give", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/dict",
            "import gleam/list",
            "",
            "pub fn double(items: List(Int), table: Dict(Int, Int)) -> Int {",
            "  list.map(items, twice)",
            "  dict.map(table, twice)",
            "  0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a clash between two modules to pass")
      }),
      it("accepts a name that a local function has", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map(items, twice)",
            "}",
            "",
            "fn map(item: Int) -> Int {",
            "  item",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a local function to clash")
      }),
      it("accepts a name that a variable has", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  let map = 1",
            "  list.map(items, twice)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a variable to clash")
      }),
      it("accepts a constructor that a local type has", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import my_errors",
            "",
            "pub type SearchError {",
            "  NotFound(term: String)",
            "}",
            "",
            "pub fn fail() -> Int {",
            "  my_errors.NotFound(\"x\")",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the local constructor to clash")
      }),
      it("accepts a name that the prelude has", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import my_result",
            "",
            "pub fn wrap(item: Int) -> Int {",
            "  my_result.Ok(item)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected Ok to clash with the prelude")
      }),
      it("accepts a field of a record", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(cart: Cart) -> Int {",
            "  cart.total",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a field access to pass")
      }),
      it("reports a qualified name next to an import of names", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list.{filter}",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  items |> filter(is_big) |> list.map(twice)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "list.map",
            message: "list.map clashes with no other name: add map to the import of gleam/list, and write map",
          ),
        ])
        |> or_fail_with(
          "Expected the import of names not to be a qualified name",
        )
      }),
      it("accepts a name that an import gives under an alias", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list",
            "import gleam/dict.{map as map_values}",
            "",
            "pub fn double(items: List(Int)) -> List(Int) {",
            "  list.map_values(items)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the alias of an imported name to clash")
      }),
      it("accepts the field of a field", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/list",
            "",
            "pub fn get_size(order: Order) -> Int {",
            "  order.list.size",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a name after a field not to be a module")
      }),
      it("accepts a field of a variable that hides a module name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/files",
            "",
            "pub fn count(order: Order) -> Int {",
            "  files.count(order)",
            "}",
            "",
            "pub fn get_size(files: Order) -> Int {",
            "  files.size",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a variable with the name of the module to make the rule skip that module",
        )
      }),
      it("accepts a module name that a constant hides", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/limits",
            "",
            "const limits = Limits(size: 1)",
            "",
            "pub fn get_size() -> Int {",
            "  limits.size",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_needless_qualification())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a constant with the name of the module to make the rule skip that module",
        )
      }),
    ]),
    // The rule Modules.PartOrder: the parts of a file are in the order of `order`.
    group("Modules.PartOrder", [
      it("reports a type after a function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "this is a type, and it comes after a public function at line 1: move it up, to the other parts of its kind",
          ),
        ])
        |> or_fail_with("Expected the type to be reported")
      }),
      it("reports a public function after a private one", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn add() -> Int {",
            "  0",
            "}",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "this is a public function, and it comes after a private function at line 1: move it up, to the other parts of its kind",
          ),
        ])
        |> or_fail_with("Expected the public function to be reported")
      }),
      it("compares each part with the latest part before it", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/int",
            "",
            "fn add() -> Int {",
            "  0",
            "}",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Cart",
            message: "this is a type, and it comes after a private function at line 3: move it up, to the other parts of its kind",
          ),
        ])
        |> or_fail_with(
          "Expected the type to be compared with the private function",
        )
      }),
      it("accepts parts in the order", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/int",
            "",
            "pub type Cart {",
            "  Cart(total: Int)",
            "}",
            "",
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "fn add() -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the order to pass")
      }),
      it("accepts a part that is not on the list anywhere", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total() -> Int {",
            "  0",
            "}",
            "",
            "const tax = 20",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a constant to pass, as the list has no place for it",
        )
      }),
      it("names each part in the message", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Total =",
            "  Int",
            "",
            "import gleam/int",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import gleam/int",
            message: "this is an import, and it comes after a type at line 1: move it up, to the other parts of its kind",
          ),
        ])
        |> or_fail_with("Expected an import after a type alias to be reported")
      }),
      it(
        "reports a constant after a function when the list has a place for it",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "fn add() -> Int {",
              "  0",
              "}",
              "",
              "const tax = 20",
            ])

          // Act
          let problems =
            run_rule(sample, part_order(order: [Constants, PrivateFunctions]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "const tax",
              message: "this is a constant, and it comes after a private function at line 1: move it up, to the other parts of its kind",
            ),
          ])
          |> or_fail_with("Expected the constant to be reported")
        },
      ),
      it("accepts an internal function among the private functions", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn add_one(value: Int) -> Int {",
            "  value + 1",
            "}",
            "",
            "@internal",
            "pub fn reset_cache() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            part_order(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an internal function to be anywhere")
      }),
    ]),
  ])
}
