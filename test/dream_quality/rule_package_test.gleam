//// A rule package, the whole way: the small package `shop_standards` in the
//// test folder, a team that adds it, a rule that the team changes, and a
//// rule that the team turns off. Nothing of a package is locked, and each
//// run shows what the team changed.

import dream_quality.{
  AllFiles, DuplicateRule, EachFile, OtherChange, ValueChange, create_example,
  create_int_setting, create_package, create_texts_setting, get_name,
  get_package_name, get_package_rules, get_setting_changes, set_allowed_inputs,
  set_examples, set_exclude, set_include, set_input, set_int, set_link, set_name,
  set_severity, set_texts, set_why,
}
import dream_quality/internal/cli/command_line.{run_with}
import dream_quality/rules/code.{few_parameters}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  add_package, add_rule, create_standards, get_packages, set_rule,
  validate_standards,
}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{create_package_with}
import gleam/json.{object, preprocessed_array, string, to_string}
import gleam/list.{map}
import shop_standards.{
  create_shop_standards, dependencies_point_down, no_error_discard,
  no_nested_case,
}

pub fn tests() -> TestSuite {
  describe("a rule package", [
    group("a team that adds it", [
      it("runs each rule of the package", fn() {
        // Arrange
        let root = create_shop_package("package-all")
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> be_equal(
          "Functions.FewParameters, 1 error\n"
          <> "  A label says which value goes where.\n"
          <> root
          <> "/src/add.gleam:1:1: [Functions.FewParameters] add has 3 parameters without a label, the most is 2: label them, or take a record\n\n"
          <> "Imports.DependencyLevels, 1 error\n"
          <> "  If two packages need each other, nobody can release one alone.\n"
          <> root
          <> "/gleam.toml:4:1: [Imports.DependencyLevels] shop_cart is at level 1 and ships with shop_web at level 2: a package ships only with packages at a lower level\n\n"
          <> "Lint.NoNestedCase, 1 error\n"
          <> "  A named function says what the inner choice is about.\n"
          <> root
          <> "/src/grade.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\n"
          <> "3 problems.",
        )
        |> or_fail_with(
          "Expected the problems of the package, and no line of changes",
        )
      }),
      it("shows a rule that the team changed", fn() {
        // Arrange
        let root = create_shop_package("package-changed")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(no_nested_case() |> set_severity(Warn))

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string(
          "\nChanged: Lint.NoNestedCase (severity: error -> warn)\n",
        )
        |> or_fail_with("Expected the change of the severity")
      }),
      it(
        "shows a rule that the team turned off with the rules that are off",
        fn() {
          // Arrange
          let root = create_shop_package("package-off")
          let standards =
            create_standards()
            |> add_package(create_shop_standards())
            |> set_rule(shop_standards.few_parameters() |> set_severity(Off))

          // Act
          let text = run_text(root, standards)

          // Assert
          text
          |> should
          |> be_equal(
            "Imports.DependencyLevels, 1 error\n"
            <> "  If two packages need each other, nobody can release one alone.\n"
            <> root
            <> "/gleam.toml:4:1: [Imports.DependencyLevels] shop_cart is at level 1 and ships with shop_web at level 2: a package ships only with packages at a lower level\n\n"
            <> "Lint.NoNestedCase, 1 error\n"
            <> "  A named function says what the inner choice is about.\n"
            <> root
            <> "/src/grade.gleam:3:10: [Lint.NoNestedCase] case nested inside case, factor it into a helper\n\n"
            <> "Off: Functions.FewParameters\n2 problems.",
          )
          |> or_fail_with(
            "Expected the rule in the line of rules that are off only",
          )
        },
      ),
      it("shows the other changes of a rule that the team turned off", fn() {
        // Arrange
        let root = create_shop_package("package-off-changed")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(
            shop_standards.few_parameters()
            |> set_severity(Off)
            |> set_exclude([]),
          )

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string(
          "\nChanged: Functions.FewParameters (exclude: test/** -> none)\nOff: Functions.FewParameters\n",
        )
        |> or_fail_with("Expected the other change, and the rule as off")
      }),
      it("names a changed part that has no short value", fn() {
        // Arrange
        let root = create_shop_package("package-why")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(no_nested_case() |> set_why("Our reason."))

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string("\nChanged: Lint.NoNestedCase (why changed)\n")
        |> or_fail_with("Expected the part with no value")
      }),
      it("names the file of a rule of texts in explain", fn() {
        // Arrange
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let text =
          run_with(["explain", "Imports.DependencyLevels"], standards).output

        // Assert
        text
        |> should
        |> contain_string("Imports.DependencyLevels: error, reads gleam.toml\n")
        |> or_fail_with("Expected the file that the rule reads")
      }),
      it("names the file of a rule of texts in the times", fn() {
        // Arrange
        let root = create_shop_package("package-times")
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let text = run_with(["--times", root], standards).output

        // Assert
        text
        |> should
        |> contain_string(" ms, 1 file, reads gleam.toml\n")
        |> or_fail_with("Expected the file that the rule read")
      }),
      it("names the file of a rule of texts in the SARIF log", fn() {
        // Arrange
        let root = create_shop_package("package-sarif-input")
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let text = run_with(["--reporter=sarif", root], standards).output

        // Assert
        text
        |> should
        |> contain_string(
          "\"properties\":{\"input\":\"text_files\",\"textPaths\":[\"gleam.toml\"],",
        )
        |> or_fail_with("Expected the input and the file of the rule")
      }),
      it("runs a changed limit of the team", fn() {
        // Arrange
        let root = create_shop_package("package-limit")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(
            few_parameters(max_unlabelled: 3)
            |> set_exclude(["test/**"])
            |> set_why("A label says which value goes where.")
            |> set_link("https://example.com/shop-standards#labels"),
          )

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string(
          "\nChanged: Functions.FewParameters (max_unlabelled: 2 -> 3)\n",
        )
        |> or_fail_with("Expected the new limit as a change")
      }),
      it("lists the changes in the order of the rules of the package", fn() {
        // Arrange
        let root = create_shop_package("package-order")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(dependencies_point_down() |> set_severity(Warn))
          |> set_rule(no_nested_case() |> set_severity(Warn))

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string(
          "\nChanged: Lint.NoNestedCase (severity: error -> warn), Imports.DependencyLevels (severity: error -> warn)\n",
        )
        |> or_fail_with("Expected the order of the package")
      }),
      it("shows the changes in the agent report", fn() {
        // Arrange
        let root = create_shop_package("package-agent")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(no_nested_case() |> set_severity(Warn))

        // Act
        let text = run_with(["--reporter=agent", root], standards).output

        // Assert
        text
        |> should
        |> contain_string(
          "\nChanged: Lint.NoNestedCase (severity: error -> warn)\n",
        )
        |> or_fail_with("Expected the line of changes for an agent")
      }),
      it("puts the changes in the SARIF log", fn() {
        // Arrange
        let root = create_shop_package("package-sarif")
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(
            no_nested_case() |> set_severity(Warn) |> set_why("Ours."),
          )

        // Act
        let text = run_with(["--reporter=sarif", root], standards).output

        // Assert
        text
        |> should
        |> contain_string(
          to_string(
            object([
              #("rule", string("Lint.NoNestedCase")),
              #("package", string("shop_standards")),
              #(
                "changes",
                preprocessed_array([
                  object([
                    #("part", string("severity")),
                    #("before", string("error")),
                    #("after", string("warn")),
                  ]),
                  object([#("part", string("why"))]),
                ]),
              ),
            ]),
          ),
        )
        |> or_fail_with("Expected the change in the properties of the run")
      }),
      it(
        "refuses a rule of the team with the name of a rule of the package",
        fn() {
          // Arrange
          let standards =
            create_standards()
            |> add_package(create_shop_standards())
            |> add_rule(few_parameters(max_unlabelled: 4))

          // Act
          let checked = validate_standards(standards)

          // Assert
          checked
          |> should
          |> be_equal(Error([DuplicateRule("Functions.FewParameters")]))
          |> or_fail_with("Expected add_rule to refuse the name")
        },
      ),
      it("refuses two packages with a rule of the same name", fn() {
        // Arrange
        let other = create_package(name: "other", rules: [no_error_discard()])
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> add_package(other)

        // Act
        let checked = validate_standards(standards)

        // Assert
        checked
        |> should
        |> be_equal(Error([DuplicateRule("Lint.NoErrorDiscard")]))
        |> or_fail_with("Expected the second package to be refused")
      }),
      it("keeps the packages in their order", fn() {
        // Arrange
        let other = create_package(name: "other", rules: [])
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> add_package(other)

        // Act
        let names = map(get_packages(standards), get_package_name)

        // Assert
        names
        |> should
        |> be_equal(["shop_standards", "other"])
        |> or_fail_with("Expected the order of add_package")
      }),
      it("keeps the rules of a package in their order", fn() {
        // Arrange
        let package = create_shop_standards()

        // Act
        let names = map(get_package_rules(package), get_name)

        // Assert
        names
        |> should
        |> be_equal([
          "Lint.NoNestedCase", "Lint.NoErrorDiscard", "Functions.FewParameters",
          "Imports.DependencyLevels",
        ])
        |> or_fail_with("Expected the order of create_package")
      }),
    ]),
    group("the patterns of a package", [
      it("reports no pattern of the package that matches no file here", fn() {
        // Arrange
        let root =
          create_package_with("package-no-tests", [
            #("src/grade.gleam", nested_source),
          ])
        let standards =
          create_standards() |> add_package(create_shop_standards())

        // Act
        let code = run_with([root], standards).exit_code

        // Assert
        code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the problem, and no diagnostic for test/**")
      }),
      it("reports a pattern of the team that matches no file", fn() {
        // Arrange
        let root =
          create_package_with("package-team-typo", [
            #("src/grade.gleam", nested_source),
          ])
        let standards =
          create_standards()
          |> add_package(create_shop_standards())
          |> set_rule(
            shop_standards.few_parameters() |> set_exclude(["tset/**"]),
          )

        // Act
        let text = run_text(root, standards)

        // Assert
        text
        |> should
        |> contain_string(
          "Functions.FewParameters exclude pattern \"tset/**\" matches no file of the package",
        )
        |> or_fail_with("Expected the typo of the team")
      }),
      it("reports no pattern of a rule of the team that is off", fn() {
        // Arrange
        let root =
          create_package_with("package-off-typo", [
            #("src/grade.gleam", nested_source),
          ])
        let standards =
          create_standards()
          |> add_rule(code.no_nested_case(max_depth: 1))
          |> add_rule(
            few_parameters(max_unlabelled: 2)
            |> set_include(["tset/**"])
            |> set_severity(Off),
          )

        // Act
        let code = run_with([root], standards).exit_code

        // Assert
        code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected a rule that is off to stop nothing")
      }),
    ]),
    group("what changed in a rule", [
      it("finds nothing in the same rule", fn() {
        // Arrange
        let rule = no_nested_case()

        // Act
        let changes = get_setting_changes(no_nested_case(), from: rule)

        // Assert
        changes
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no change")
      }),
      it("finds each part with a value", fn() {
        // Arrange
        let first = shop_standards.few_parameters()
        let rule =
          first
          |> set_severity(Warn)
          |> set_input(AllFiles)
          |> set_include(["src/**", "dev/**"])
          |> set_exclude([])
          |> set_int(code_limit_setting(), 5)

        // Act
        let changes = get_setting_changes(rule, from: first)

        // Assert
        changes
        |> should
        |> be_equal([
          ValueChange(part: "severity", before: "error", after: "warn"),
          ValueChange(part: "input", before: "each file", after: "all files"),
          ValueChange(part: "include", before: "none", after: "src/**, dev/**"),
          ValueChange(part: "exclude", before: "test/**", after: "none"),
          ValueChange(part: "max_unlabelled", before: "2", after: "5"),
        ])
        |> or_fail_with("Expected each part with its values")
      }),
      it("finds each part with no short value", fn() {
        // Arrange
        let first = no_nested_case()
        let rule =
          code.no_error_discard()
          |> set_name("Lint.NoNestedCase")
          |> set_examples([
            create_example(path: "src/a.gleam", bad: "x", good: "y"),
          ])
          |> set_allowed_inputs([EachFile])

        // Act
        let changes = get_setting_changes(rule, from: first)

        // Assert
        changes
        |> should
        |> be_equal([
          ValueChange(part: "max_depth", before: "1", after: "none"),
          OtherChange("description"),
          OtherChange("why"),
          OtherChange("link"),
          OtherChange("examples"),
          OtherChange("allowed inputs"),
          OtherChange("check"),
        ])
        |> or_fail_with("Expected each part without a value")
      }),
      it("finds a setting that only the new rule has", fn() {
        // Arrange
        let first = code.no_error_discard()
        let rule = first |> set_int(code_limit_setting(), 4)

        // Act
        let changes = get_setting_changes(rule, from: first)

        // Assert
        changes
        |> should
        |> be_equal([
          ValueChange(part: "max_unlabelled", before: "none", after: "4"),
        ])
        |> or_fail_with("Expected the new setting")
      }),
      it("finds a change of a setting of texts", fn() {
        // Arrange
        let first = dependencies_point_down()
        let rule =
          shop_standards.dependencies_point_down()
          |> set_texts(
            setting: create_texts_setting(
              name: "levels",
              description: "",
              default: [],
            ),
            value: ["shop_money"],
          )

        // Act
        let changes = get_setting_changes(rule, from: first)

        // Assert
        changes
        |> should
        |> be_equal([
          ValueChange(
            part: "levels",
            before: "shop_money; shop_cart, shop_tax; shop_web",
            after: "shop_money",
          ),
        ])
        |> or_fail_with("Expected the levels before and after")
      }),
    ]),
  ])
}

const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

const three_source =
  "pub fn add(a: Int, b: Int, c: Int) -> Int {
  a + b + c
}
"

fn create_shop_package(name: String) -> String {
  create_package_with(name, [
    #(
      "gleam.toml",
      "name = \"shop_cart\"\n\n[dependencies]\nshop_web = \"1.0.0\"\n",
    ),
    #("src/grade.gleam", nested_source),
    #("src/add.gleam", three_source),
    #("test/add_test.gleam", three_source),
  ])
}

fn run_text(root: String, standards: standards.Standards) -> String {
  run_with([root], standards).output
}

fn code_limit_setting() {
  create_int_setting(
    name: "max_unlabelled",
    description: "The most parameters without a label.",
    default: 0,
    minimum: 0,
  )
}
