//// The test kit and the command give the same problems on the same files.
//// Each case writes the sample to a package, runs `run_standards` on it with
//// standards that hold only the rule, and compares its problems with the
//// problems of the kit. A rule can never pass its tests and fail in use.

import dream_quality.{set_exclude, set_include, set_name}
import dream_quality/rules/code.{
  few_parameters, no_error_discard, no_nested_case,
}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{format_mismatch, run_rule, validate_problems}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/parity.{
  create_files_sample, get_line_of, run_command_problems, run_command_text,
  run_kit_problems,
}
import fixtures/rules.{every_module_rule, unimported_module_rule}
import gleam/result.{map_error}
import matchers/be_same_problems.{be_same_problems}

const prefix_files = [
  #(
    "src/shop/cart.gleam",
    "pub fn cart_total() { 1 }\npub fn get_tax() { 2 }\n",
  ),
  #("src/old/cart.gleam", "/// café 日本\npub fn cart_sum() { 1 }\n"),
  #("test/cart_test.gleam", "pub fn cart_total_test() { 1 }\n"),
]

const config_files = [
  #(
    "gleam.toml",
    "name = \"shop_money\"\n\n[dependencies]\nshop_cart = \"1.0.0\"\n\n[dev-dependencies]\nshop_checks = \"1.0.0\"\n",
  ),
  #("src/shop_money.gleam", "pub fn get_total() { 1 }\n"),
]

pub fn tests() -> TestSuite {
  describe("the test kit and the command", [
    it("gives the same problems for levels", fn() {
      // Arrange
      let files = config_files
      let rule = dependency_levels(from_lowest: [["shop_money"], ["shop_cart"]])

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-levels", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for forbidden", fn() {
      // Arrange
      let files = config_files
      let rule =
        forbidden_development_dependencies(for_packages: [
          #("shop_money", ["shop_checks"]),
        ])

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems(
        "parity-forbidden",
        files:,
        rule:,
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for prefix", fn() {
      // Arrange
      let files = prefix_files
      let rule = no_module_prefix()

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-prefix", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for include", fn() {
      // Arrange
      let files = prefix_files
      let rule = no_module_prefix() |> set_include(["src/old/**"])

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-include", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for exclude", fn() {
      // Arrange
      let files = prefix_files
      let rule = no_module_prefix() |> set_exclude(["src/old/**"])

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-exclude", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for copy", fn() {
      // Arrange
      let files = prefix_files
      let rule = no_module_prefix() |> set_name("Team.NoCartPrefix")

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-copy", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for nested", fn() {
      // Arrange
      let files = [
        #(
          "src/shop/score.gleam",
          "pub fn get_score(a, b) {\n  // é ü\n  case a {\n    1 -> case b { _ -> 1 }\n    _ -> case b { 2 -> case a { _ -> 3 } _ -> 0 }\n  }\n}\n",
        ),
      ]
      let rule = no_nested_case(max_depth: 1)

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-nested", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for discard", fn() {
      // Arrange
      let files = [
        #(
          "src/shop/read.gleam",
          "pub fn read(x) {\n  case load(x) {\n    Ok(v) -> v\n    Error(_) -> 0\n  }\n}\n\nfn load(x) { Ok(x) }\n",
        ),
      ]
      let rule = no_error_discard()

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems("parity-discard", files:, rule:))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for parameters", fn() {
      // Arrange
      let files = [
        #("src/shop/total.gleam", "pub fn get_total(a, b, c) { a + b + c }\n"),
      ]
      let rule = few_parameters(max_unlabelled: 2)

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems(
        "parity-parameters",
        files:,
        rule:,
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for exceptions", fn() {
      // Arrange
      let files = [
        #(
          "src/shop/cart.gleam",
          "// nolint:Naming.NoModulePrefix -- callers use the old name\npub fn cart_total() { 1 }\n// nolint:Naming.NoModulePrefix -- covers nothing\npub fn get_tax() { 2 }\n// nolint:Naming.NoModulePrefix\npub fn cart_sum() { 3 }\n// nolint:Team.Unknown -- no such rule\npub fn get_fee() { 4 }\npub fn cart_fee() { 5 } // nolint:Naming.NoModulePrefix -- one // nolint:Naming.NoModulePrefix -- two\n",
        ),
      ]
      let rule = no_module_prefix()

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems(
        "parity-exceptions",
        files:,
        rule:,
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for all-files", fn() {
      // Arrange
      let files = [
        #(
          "src/shop/cart.gleam",
          "import shop/tax\npub fn get_total() { tax.get_tax() }\n",
        ),
        #("src/shop/tax.gleam", "pub fn get_tax() { 1 }\n"),
        #("test/cart_test.gleam", "pub fn total_test() { 1 }\n"),
      ]
      let rule = unimported_module_rule()

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems(
        "parity-all-files",
        files:,
        rule:,
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same problems for every-module", fn() {
      // Arrange
      let files = [
        #("src/a.gleam", "pub fn a() { 1 }\n"),
        #("dev/b.gleam", "pub fn b() { 1 }\n"),
        #("test/c.gleam", "pub fn c() { 1 }\n"),
      ]
      let rule = every_module_rule() |> set_exclude(["dev/**"])

      // Act
      let kit = run_kit_problems(files, rule:)

      // Assert
      kit
      |> should
      |> be_same_problems(run_command_problems(
        "parity-every-module",
        files:,
        rule:,
      ))
      |> or_fail_with("Expected the problems of the command")
    }),
    it("gives the same text for a file that does not parse", fn() {
      // Arrange
      let files = [
        #("src/shop/cart.gleam", "pub fn cart_total() { 1 }\n"),
        #("src/broken.gleam", "pub fn broken( {\n"),
      ]
      let command =
        run_command_text("parity-broken", files:, rule: no_module_prefix())

      // Act
      let kit =
        create_files_sample(files)
        |> run_rule(no_module_prefix())
        |> validate_problems([])
        |> map_error(format_mismatch)

      // Assert
      kit
      |> should
      |> be_equal(Error(
        "The rule did not run: " <> get_line_of(command, "src/broken.gleam:"),
      ))
      |> or_fail_with("Expected the diagnostic of the command")
    }),
  ])
}
