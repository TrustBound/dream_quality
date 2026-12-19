//// The guidance of a team for a rule and for each part of it: text that
//// the tool never checks, and prints where the person or the agent needs
//// it. A part that the rule does not have, or a part given two times, is
//// an error of the standards.

import dream_quality.{
  type Rule, type RuleProblem, type ValidRules, Commit, PartGuidanceTwice,
  PartGuidanceWithoutParts, SourceMessage, UnknownPart, create_message,
  create_texts_setting, get_guidance, get_name, get_part, get_part_guidances,
  get_parts, run_rules_on_messages, set_guidance, set_part_guidance, set_texts,
  validate_rules,
}
import dream_quality/reporter.{
  type Reporter, create_agent_reporter, create_terminal_reporter, format_result,
}
import dream_quality/result.{
  type RuleResult, RuleResult, create_run_result, get_rule_facts, set_quiet,
}
import dream_quality/rules/code.{no_panic}
import dream_quality/rules/git.{
  commit_section_order, commit_sections, create_template, empty_commit_sections,
  text_before_sections,
}
import dream_quality/sample.{create_sample, run_rule}
import dream_quality/standards.{get_rules}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/sample_checks.{get_mismatch_text}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{filter, map}
import gleam/option.{type Option, None, Some}
import gleam/string.{starts_with}
import snippets/rules/guided_rules.{get_guided_standards}

pub fn tests() -> TestSuite {
  describe("the guidance of a team", [
    group("the guidance of a rule", [
      it("gives the guidance that the team set", fn() {
        // Act
        let guidance =
          no_panic()
          |> set_guidance("Return an error that names the cause.")
          |> get_guidance

        // Assert
        guidance
        |> should
        |> be_equal(Some("Return an error that names the cause."))
        |> or_fail_with("Expected the guidance")
      }),
      it("gives no guidance for a rule with none", fn() {
        // Act
        let guidance = get_guidance(no_panic())

        // Assert
        guidance
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected no guidance")
      }),
      it("takes an empty text for no guidance", fn() {
        // Act
        let guidance = no_panic() |> set_guidance("  \n") |> get_guidance

        // Assert
        guidance
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected no guidance for blank text")
      }),
      it("keeps the last guidance of two", fn() {
        // Act
        let guidance =
          no_panic()
          |> set_guidance("First.")
          |> set_guidance("Second.")
          |> get_guidance

        // Assert
        guidance
        |> should
        |> be_equal(Some("Second."))
        |> or_fail_with("Expected the second guidance")
      }),
    ]),
    group("the guidance of a part", [
      it("gives the guidance of each part in the order of the team", fn() {
        // Act
        let guidances =
          sections()
          |> set_part_guidance(part: "## What", text: "The change.")
          |> set_part_guidance(part: "## Why", text: "The reason.")
          |> get_part_guidances

        // Assert
        guidances
        |> should
        |> be_equal([#("## What", "The change."), #("## Why", "The reason.")])
        |> or_fail_with("Expected both guidances in order")
      }),
      it("matches a part with spaces at its end, as the rule does", fn() {
        // Act
        let result =
          sections()
          |> set_part_guidance(part: "## Why  ", text: "The reason.")
          |> validate

        // Assert
        result
        |> should
        |> be_ok
        |> or_fail_with("Expected the part to be known")
      }),
      it("refuses a part that the rule does not have", fn() {
        // Act
        let result =
          sections()
          |> set_part_guidance(part: "## How", text: "The steps.")
          |> validate

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            UnknownPart(rule: "Git.CommitSections", part: "## How", parts: [
              "## Why",
              "## What",
            ]),
          ]),
        )
        |> or_fail_with("Expected the unknown part")
      }),
      it("refuses a part given two times", fn() {
        // Act
        let result =
          sections()
          |> set_part_guidance(part: "## Why", text: "One.")
          |> set_part_guidance(part: "## Why", text: "Two.")
          |> validate

        // Assert
        result
        |> should
        |> be_equal(
          Error([PartGuidanceTwice(rule: "Git.CommitSections", part: "## Why")]),
        )
        |> or_fail_with("Expected the part given two times")
      }),
      it("refuses a part on a rule with no parts", fn() {
        // Act
        let result =
          no_panic()
          |> set_part_guidance(part: "## Why", text: "The reason.")
          |> validate

        // Assert
        result
        |> should
        |> be_equal(
          Error([PartGuidanceWithoutParts(rule: "Lint.NoPanic", part: "## Why")]),
        )
        |> or_fail_with("Expected the rule with no parts")
      }),
    ]),
    group("the guidance of the guide", [
      it("passes the check of the standards", fn() {
        // Act
        let result = validate_rules(get_rules(get_guided_standards()))

        // Assert
        result
        |> should
        |> be_ok
        |> or_fail_with("Expected valid standards")
      }),
      it("gives the guidance of the rule and of each part", fn() {
        // Act
        let guidances =
          get_rules(get_guided_standards())
          |> filter(is_git_rule)
          |> map(fn(rule) { #(get_guidance(rule), get_part_guidances(rule)) })

        // Assert
        guidances
        |> should
        |> be_equal([
          #(Some("The scope is the part of the shop: cart, pay or stock."), []),
          #(None, [
            #(
              "## Why",
              "The reason for the change, which the diff does not show.",
            ),
            #("## What", "Each change, one per line."),
          ]),
        ])
        |> or_fail_with("Expected the guidance of the snippet")
      }),
    ]),
    group("the guidance in the reports", [
      it("prints the guidance of a rule and of a part in the terminal", fn() {
        // Act
        let text = report(create_terminal_reporter(), quiet: False)

        // Assert
        text
        |> should
        |> be_equal(
          "Git.CommitSections, 1 error\n"
          <> "message:1:1: [Git.CommitSections] the text has no line \"## What\": add the section with that heading\n"
          <> "  How: Each change, one per line.\n"
          <> "\n"
          <> "Git.CommitTitle, 1 error\n"
          <> "  How: The scope is the part of the shop: cart, pay or stock.\n"
          <> "message:1:1: [Git.CommitTitle] the title has no scope: write type(scope): text\n"
          <> "\n"
          <> "2 problems.",
        )
        |> or_fail_with(
          "Expected the guidance below the header and the problem",
        )
      }),
      it("hides the guidance of a rule in a quiet run", fn() {
        // Act
        let text = report(create_terminal_reporter(), quiet: True)

        // Assert
        text
        |> should
        |> be_equal(
          "Git.CommitSections, 1 error\n"
          <> "message:1:1: [Git.CommitSections] the text has no line \"## What\": add the section with that heading\n"
          <> "  How: Each change, one per line.\n"
          <> "\n"
          <> "Git.CommitTitle, 1 error\n"
          <> "message:1:1: [Git.CommitTitle] the title has no scope: write type(scope): text\n"
          <> "\n"
          <> "2 problems.",
        )
        |> or_fail_with("Expected only the guidance of the part")
      }),
      it("prints the guidance of a rule one time in the agent report", fn() {
        // Act
        let text = report(create_agent_reporter(), quiet: False)

        // Assert
        text
        |> should
        |> be_equal(
          "Git.CommitSections, 1 error\n"
          <> "- message:1:1: the text has no line \"## What\": add the section with that heading\n"
          <> "  code: fix: keep the total\n"
          <> "  how: Each change, one per line.\n"
          <> "Git.CommitTitle, 1 error. How: The scope is the part of the shop: cart, pay or stock.\n"
          <> "- message:1:1: the title has no scope: write type(scope): text\n"
          <> "  code: fix: keep the total\n"
          <> "Result: 2 problems, exit code 1.",
        )
        |> or_fail_with(
          "Expected the guidance in the header and below the problem",
        )
      }),
    ]),
    group("the messages of the errors of parts", [
      it("names the parts of the rule for an unknown part", fn() {
        // Act
        let text =
          part_message(
            sections() |> set_part_guidance(part: "## How", text: "x"),
          )

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitSections: the guidance of a part names \"## How\", which is no part of the rule: write one of \"## Why\", \"## What\"",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names a part given two times", fn() {
        // Act
        let text =
          part_message(
            sections()
            |> set_part_guidance(part: "## Why", text: "x")
            |> set_part_guidance(part: "## Why", text: "y"),
          )

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitSections: the guidance of the part \"## Why\" is there two times: keep one",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names a part on a rule with no parts", fn() {
        // Act
        let text =
          part_message(
            no_panic() |> set_part_guidance(part: "## Why", text: "x"),
          )

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Lint.NoPanic: the guidance of the part \"## Why\" is on a rule that has no parts: give it with set_guidance",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
    ]),
    group("the parts of a rule", [
      it("gives the headings of the template as the parts", fn() {
        // Act
        let parts = get_parts(sections())

        // Assert
        parts
        |> should
        |> be_equal(["## Why", "## What"])
        |> or_fail_with("Expected the headings")
      }),
      it("gives no parts for a rule with none", fn() {
        // Act
        let parts = get_parts(no_panic())

        // Assert
        parts
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no parts")
      }),
      it("reads the parts from the settings of the rule as they are now", fn() {
        // Act
        let parts =
          sections()
          |> set_texts(
            setting: create_texts_setting(
              name: "headings",
              description: "",
              default: [],
            ),
            value: ["## How"],
          )
          |> get_parts

        // Assert
        parts
        |> should
        |> be_equal(["## How"])
        |> or_fail_with("Expected the headings of the settings")
      }),
      it("names the part of each problem of a missing heading", fn() {
        // Act
        let parts = run_sections("fix(cart): keep", "## Why\n- a", [sections()])

        // Assert
        parts
        |> should
        |> be_equal([Some("## What")])
        |> or_fail_with("Expected the missing heading as the part")
      }),
      it(
        "names the part of a heading out of order and of an empty section",
        fn() {
          // Act
          let template = create_template(headings: ["## Why", "## What"])
          let parts =
            run_sections("fix(cart): keep", "## What\n\n## Why\n- a", [
              commit_section_order(template),
              empty_commit_sections(template),
            ])

          // Assert
          parts
          |> should
          |> be_equal([Some("## What"), Some("## What")])
          |> or_fail_with("Expected the heading as the part of each problem")
        },
      ),
      it("names no part for text before the sections", fn() {
        // Act
        let template = create_template(headings: ["## Why"])
        let parts =
          run_sections("fix(cart): keep", "Words.\n## Why\n- a", [
            text_before_sections(template),
          ])

        // Assert
        parts
        |> should
        |> be_equal([None])
        |> or_fail_with("Expected no part")
      }),
    ]),
  ])
}

fn sections() -> Rule {
  commit_sections(create_template(headings: ["## Why", "## What"]))
}

fn validate(rule: Rule) -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([rule])
}

fn run_sections(
  title title: String,
  body body: String,
  rules rules: List(Rule),
) -> List(Option(String)) {
  let message = create_message(kind: Commit, text: title <> "\n\n" <> body)
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules(rules),
  )
  |> map(get_part)
}

fn is_git_rule(rule: Rule) -> Bool {
  starts_with(get_name(rule), "Git.")
}

/// The report of a commit with a bad scope and no "## What", by the rules
/// of the guide.
fn report(reporter: Reporter, quiet quiet: Bool) -> String {
  let rules = filter(get_rules(get_guided_standards()), is_git_rule)
  let message =
    create_message(kind: Commit, text: "fix: keep the total\n\n## Why\n- a")
  let problems =
    run_rules_on_messages(
      [SourceMessage(place: "message", message:)],
      create_valid_rules(rules),
    )
  let rule_results = map(rules, create_one_file_result)
  create_run_result(rules: rule_results, problems:, diagnostics: [])
  |> set_quiet(quiet)
  |> format_result(reporter, _)
}

fn create_one_file_result(rule: Rule) -> RuleResult {
  RuleResult(facts: get_rule_facts(rule), files: 1, microseconds: 0)
}

fn part_message(rule: Rule) -> Result(Nil, String) {
  create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }")
  |> run_rule(rule)
  |> get_mismatch_text([])
}
