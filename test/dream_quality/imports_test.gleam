//// The rules of the dependencies: Imports.DependencyLevels and
//// Imports.ForbiddenDevelopmentDependencies read gleam.toml. The levels and
//// the lists come from the team, so these tests use the packages of a shop.

import dream_quality.{create_texts_setting, set_texts}
import dream_quality/rules/imports.{
  dependency_levels, forbidden_development_dependencies,
}
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

const parse_message =
  "the rule cannot read gleam.toml, so it cannot check it: found \n where \" must be"

fn get_levels() -> List(List(String)) {
  [["shop_money"], ["shop_cart", "shop_tax"], ["shop_web"]]
}

fn get_forbidden() -> List(#(String, List(String))) {
  [#("shop_money", ["shop_checks", "shop_lint"])]
}

pub fn tests() -> TestSuite {
  describe("the rules of the dependencies", [
    it("passes a dependency at a lower level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_money = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a lower level to pass")
    }),
    it("reports a dependency at the same level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_tax = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_tax = \">= 1.0.0 and < 2.0.0\"",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the same level to be reported")
    }),
    it("reports a dependency at a higher level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\nshop_web = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_web =",
          message: "shop_money is at level 0 and ships with shop_web at level 2: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected a higher level to be reported")
    }),
    it("reports each dependency that is too high", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_web = \"1.0.0\"\nshop_money = \"1.0.0\"\nshop_tax = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_web =",
          message: "shop_cart is at level 1 and ships with shop_web at level 2: a package ships only with packages at a lower level",
        ),
        create_expected_problem(
          at: "shop_tax =",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected both high dependencies")
    }),
    it("passes a package that is on no level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_app\"\n\n[dependencies]\nshop_web = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an app to pass")
    }),
    it("passes a dependency that is on no level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\ngleam_stdlib = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unknown dependency to pass")
    }),
    it("does not read the development dependencies for levels", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_web = \"1.0.0\"\n\n[dev-dependencies]\nshop_cart = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the development dependencies to have no level")
    }),
    it("puts a name on two levels at the lower one", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_money = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          dependency_levels(from_lowest: [
            ["shop_money"],
            ["shop_cart", "shop_money"],
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the lower level to count")
    }),
    it("finds the line of a dotted table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies.shop_tax]\npath = \"../shop_tax\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies.shop_tax]",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the header of the dotted table")
    }),
    it("finds the line of a quoted key", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\n\"shop_tax\" = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "\"shop_tax\" =",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line of the quoted key")
    }),
    it("finds the key with spaces around it", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[ dependencies ]\n  shop_tax   =   \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "  shop_tax   =",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line of the key")
    }),
    it("does not take a key of another table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dev_dependencies]\nshop_tax = \"1.0.0\"\n\n[dependencies]\nshop_tax = { path = \"../shop_tax\" }\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_tax = {",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line in the table of dependencies")
    }),
    it("names line 1 for an inline table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\ndependencies = { shop_tax = \"1.0.0\" }\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart\"",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected line 1 when no line names the key")
    }),
    it("names the header for a dotted key", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_tax.version = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies]",
          message: "shop_cart is at level 1 and ships with shop_tax at level 1: a package ships only with packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the header when no line names the key alone")
    }),
    it("names line 1 when the file does not parse", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_cart\n")

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart",
          message: parse_message,
        ),
      ])
      |> or_fail_with("Expected the place of the parse error")
    }),
    it("passes a file with no name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "[dependencies]\nshop_web = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a file with no name to be on no level")
    }),
    it("passes a package that is not on the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unlisted package to pass")
    }),
    it("reports a forbidden development dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected the forbidden dependency")
    }),
    it("reads the table with a hyphen", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev-dependencies]\nshop_lint = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected the table with a hyphen to be read")
    }),
    it("reads both tables of development dependencies", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev-dependencies]\nshop_lint = \"1.0.0\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected both tables")
    }),
    it("passes an allowed development dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\ngleeunit = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an allowed dependency to pass")
    }),
    it("does not read the dependencies for the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the dependencies to be left to the levels")
    }),
    it("joins two entries of one package", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\nshop_lint = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: [
            #("shop_money", ["shop_lint"]),
            #("shop_money", ["shop_checks"]),
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected both entries to count")
    }),
    it("names line 1 when the list cannot read the file", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_money\n")

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_money",
          message: parse_message,
        ),
      ])
      |> or_fail_with("Expected the place of the parse error")
    }),
    it("says that a key is there two times", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\nname = \"shop_web\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: the key name is there two times",
        ),
      ])
      |> or_fail_with("Expected the reason of the parse error")
    }),
    it("forbids nothing for an entry with no colon", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: [])
            |> set_texts(
              setting: create_texts_setting(
                name: "forbidden",
                description: "",
                default: [],
              ),
              value: ["shop_money"],
            ),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an entry with no list to forbid nothing")
    }),
  ])
}
