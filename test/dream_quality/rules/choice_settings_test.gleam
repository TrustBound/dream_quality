//// The settings of choices of the rules: a value that is not one of the
//// choices of its setting is refused before a run, also when a team sets
//// it by the name of the setting, and never runs as the default.

import dream_quality.{
  type Rule, GoodExampleReported, SettingValueUnknown, create_example,
  create_texts_setting, set_examples, set_texts, validate_rules,
}
import dream_quality/rules/code.{client_place}
import dream_quality/rules/git.{
  FooterOptional, OptionalScope, breaking_change_footer, commit_sections,
  commit_title, create_forbidden_paths, create_template, create_title_form,
  forbidden_files, required_footers,
}
import dream_quality/rules/tests.{
  arrange_act_assert, get_joined_sections, get_optional_sections,
}
import dream_test/matchers.{be_equal, be_error, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}

pub fn tests() -> TestSuite {
  describe("the settings of choices of the rules", [
    it(
      "refuses a type_case of Git.CommitTitle that is written in capitals",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_title(create_title_form(
              types: ["feat"],
              scope: OptionalScope,
            )),
            "type_case",
            ["Exact"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitTitle",
            setting: "type_case",
            value: ["Exact"],
            allowed: ["exact", "any"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a scope of Git.CommitTitle that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_title(create_title_form(
              types: ["feat"],
              scope: OptionalScope,
            )),
            "scope",
            ["required"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitTitle",
            setting: "scope",
            value: ["required"],
            allowed: ["optional", "needed", "none"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a breaking_mark of Git.CommitTitle that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_title(create_title_form(
              types: ["feat"],
              scope: OptionalScope,
            )),
            "breaking_mark",
            ["forbid"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitTitle",
            setting: "breaking_mark",
            value: ["forbid"],
            allowed: ["allowed", "forbidden"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a first_letter of Git.CommitTitle that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_title(create_title_form(
              types: ["feat"],
              scope: OptionalScope,
            )),
            "first_letter",
            ["lowercase"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitTitle",
            setting: "first_letter",
            value: ["lowercase"],
            allowed: ["any", "lower", "upper"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a token_case of Git.RequiredFooter that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            required_footers(tokens: ["Refs"]),
            name: "token_case",
            value: [
              "exactly",
            ],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.RequiredFooter",
            setting: "token_case",
            value: ["exactly"],
            allowed: ["any", "exact"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a footer of Git.BreakingChangeFooter that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            breaking_change_footer(footer: FooterOptional),
            name: "footer",
            value: [
              "required",
            ],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.BreakingChangeFooter",
            setting: "footer",
            value: ["required"],
            allowed: ["optional", "needed"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a free_type_case of Git.CommitSections that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_sections(create_template(headings: ["## Why"])),
            "free_type_case",
            ["ANY"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitSections",
            setting: "free_type_case",
            value: ["ANY"],
            allowed: ["exact", "any"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a path_case of Git.ForbiddenFiles with two choices at once",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            forbidden_files(create_forbidden_paths(patterns: ["**/.env"])),
            "path_case",
            ["exact", "any"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.ForbiddenFiles",
            setting: "path_case",
            value: ["exact", "any"],
            allowed: ["any", "exact"],
          ),
        ])
        |> or_fail_with("Expected the value to be refused")
      },
    ),
    it(
      "refuses a place of Functions.ClientPlace in the old form of a list",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            client_place(types: ["Connection"]),
            name: "place",
            value: ["first", "last"],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Functions.ClientPlace",
            setting: "place",
            value: ["first", "last"],
            allowed: ["both", "first", "last"],
          ),
        ])
        |> or_fail_with("Expected the list to be refused")
      },
    ),
    it(
      "refuses a place of Functions.ClientPlace that is not one of its choices",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            client_place(types: ["Connection"]),
            name: "place",
            value: [
              "middle",
            ],
          )

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Functions.ClientPlace",
            setting: "place",
            value: ["middle"],
            allowed: ["both", "first", "last"],
          ),
        ])
        |> or_fail_with("Expected middle to be refused")
      },
    ),
    it(
      "reports the unknown place on a good example, never runs the default",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            client_place(types: ["Connection"]),
            name: "place",
            value: [
              "middle",
            ],
          )
          |> set_examples([
            create_example(
              path: "src/shop.gleam",
              bad: "pub fn save(id: Int, connection: Connection, total: Int) -> Int {\n  id + total\n}\n",
              good: "pub fn save(connection: Connection, id: Int) -> Int {\n  id\n}\n",
            ),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Functions.ClientPlace",
            setting: "place",
            value: ["middle"],
            allowed: ["both", "first", "last"],
          ),
          GoodExampleReported(
            rule: "Functions.ClientPlace",
            path: "src/shop.gleam",
          ),
        ])
        |> or_fail_with("Expected the check to report the unknown place")
      },
    ),
    it(
      "reports the unknown type_case on a good title, never runs the default",
      fn() {
        // Arrange
        let rule =
          set_by_name(
            commit_title(create_title_form(
              types: ["feat"],
              scope: OptionalScope,
            )),
            name: "type_case",
            value: ["Any"],
          )
          |> set_examples([
            create_example(
              path: "COMMIT_EDITMSG",
              bad: "add a cart",
              good: "feat: add a cart",
            ),
          ])

        // Act
        let checked = validate_rules([rule])

        // Assert
        checked
        |> should
        |> be_error
        |> be_equal([
          SettingValueUnknown(
            rule: "Git.CommitTitle",
            setting: "type_case",
            value: ["Any"],
            allowed: ["exact", "any"],
          ),
          GoodExampleReported(rule: "Git.CommitTitle", path: "COMMIT_EDITMSG"),
        ])
        |> or_fail_with("Expected the check to report the unknown type_case")
      },
    ),
    it("gives the optional sections that a team set by the name", fn() {
      // Arrange
      let rule =
        set_by_name(create_sections_rule(), name: "optional_sections", value: [
          "Arrange",
        ])

      // Act
      let sections = get_optional_sections(rule)

      // Assert
      sections
      |> should
      |> be_equal(["Arrange"])
      |> or_fail_with("Expected the sections that the check reads")
    }),
    it("gives the joined sections that a team set by the name", fn() {
      // Arrange
      let rule =
        set_by_name(create_sections_rule(), name: "joined_sections", value: [
          "Act",
          "Assert",
        ])

      // Act
      let sections = get_joined_sections(rule)

      // Assert
      sections
      |> should
      |> be_equal(["Act", "Assert"])
      |> or_fail_with("Expected the sections that the check reads")
    }),
    it("gives no optional sections for a rule that does not set them", fn() {
      // Act
      let sections = get_optional_sections(create_sections_rule())

      // Assert
      sections
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the default that the check reads")
    }),
  ])
}

/// The rule with a value set by the name of the setting, as a team that
/// does not use the setter of the rule can set it.
fn set_by_name(
  rule: Rule,
  name name: String,
  value value: List(String),
) -> Rule {
  let setting = create_texts_setting(name:, description: "", default: [])
  set_texts(rule, setting:, value:)
}

fn create_sections_rule() -> Rule {
  arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
    "Arrange", "Act", "Assert",
  ])
}
