//// The template of a commit: the headings that the team names, in one
//// list that each rule of the template takes. Each rule makes one claim:
//// a heading is missing, out of order, has no text, or text stands before
//// the first heading. The types that need no template are read with the
//// form of the title.

import dream_quality.{
  type Rule, Commit, EmptyLineBelowTitle, Message, NothingBelowTitle,
  SourceMessage, no_comments, run_rules_on_messages,
}
import dream_quality/rules/git.{
  type Template, AnyCase, OptionalScope, commit_section_order, commit_sections,
  create_template, create_title_form, empty_commit_sections, get_free_type_case,
  get_free_types, get_headings, set_free_types, set_type_case,
  text_before_sections,
}
import dream_quality/standards.{get_rules}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/message_rules.{get_message, get_place}
import fixtures/valid_rules.{create_valid_rules}
import gleam/int.{to_string}
import gleam/list.{map}
import gleam/option.{None}
import snippets/rules/commit_template.{get_template_standards}

pub fn tests() -> TestSuite {
  describe("the template of a commit", [
    group("one template for the four rules", [
      it("gives each rule of the guide the same headings", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "fix(cart): keep",
            body: "Words.\n## What\n\n## Why\n- a",
            author: "",
            labels: None,
            comments: no_comments,
            below_title: EmptyLineBelowTitle,
          )

        // Act
        let problems =
          run_rules_on_messages(
            [SourceMessage(place: "message", message:)],
            create_valid_rules(snippet_rules()),
          )
          |> map(fn(problem) {
            to_string(get_place(problem).0) <> ": " <> get_message(problem)
          })

        // Assert
        problems
        |> should
        |> be_equal([
          "4: the heading \"## What\" comes before \"## Why\", and the list puts it after: move it",
          "4: the section \"## What\" has no text: write it",
          "3: the body has text before the heading \"## What\": move it into a section",
        ])
        |> or_fail_with(
          "Expected the order, the empty section and the text before",
        )
      }),
      it("frees a type of the guide from each rule", fn() {
        // Arrange
        let message =
          Message(
            kind: Commit,
            title: "docs(readme): fix a link",
            body: "Words.\n## What",
            author: "",
            labels: None,
            comments: no_comments,
            below_title: EmptyLineBelowTitle,
          )

        // Act
        let problems =
          run_rules_on_messages(
            [SourceMessage(place: "message", message:)],
            create_valid_rules(snippet_rules()),
          )

        // Assert
        map(problems, get_message)
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the free type to need no template")
      }),
    ]),
    group("the readers of a template", [
      it("gives back the headings and the free types", fn() {
        // Act
        let template = free_template_any_case()
        let parts = #(
          get_headings(template),
          get_free_types(template),
          get_free_type_case(template),
        )

        // Assert
        parts
        |> should
        |> be_equal(#(["## Why", "## What"], ["docs"], AnyCase))
        |> or_fail_with("Expected each part of the template")
      }),
    ]),
    group("Git.CommitSectionOrder", [
      it("passes the headings in the order of the list", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.",
            commit_section_order(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a heading before one that the list puts first", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## What\n- The sum.\n\n## Why\n- It was wrong.",
            commit_section_order(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "3: the heading \"## What\" comes before \"## Why\", and the list puts it after: move it",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it(
        "judges the order by the first line of a heading that is there two times",
        fn() {
          // Act
          let problems =
            check_body(
              "fix(cart): keep",
              "## Why\n- a\n\n## What\n- b\n\n## Why\n- c",
              commit_section_order(template()),
            )

          // Assert
          problems
          |> should
          |> be_equal([])
          |> or_fail_with("Expected the lines and problems of the body")
        },
      ),
      it("says nothing of the order of a missing heading", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## What\n- The sum.",
            commit_section_order(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes a heading with spaces at its end in its place", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why  \n- a\n\n## What\t\n- b",
            commit_section_order(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
    ]),
    group("Git.EmptyCommitSection", [
      it("passes sections with text", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes a last section with text and then footers", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.\n\nRefs: DRM-12\nSigned-off-by: Kim <kim@example.com>",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a last section that has only footers", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n\nRefs: DRM-12\nSigned-off-by: Kim <kim@example.com>",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal(["6: the section \"## What\" has no text: write it"])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes the order of sections that end with footers", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.\n\nRefs: DRM-12\nSigned-off-by: Kim <kim@example.com>",
            commit_section_order(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes sections that end with footers as no text before them", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.\n\nRefs: DRM-12\nSigned-off-by: Kim <kim@example.com>",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes each heading of sections that end with footers", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.\n\nRefs: DRM-12\nSigned-off-by: Kim <kim@example.com>",
            commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a section with no lines", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n## What\n- The sum.",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal(["3: the section \"## Why\" has no text: write it"])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a section of blank lines", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- a\n\n## What\n   \n\t\n",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal(["6: the section \"## What\" has no text: write it"])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes a section whose text is one word", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- a\n\n## What\nNone.",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a last section that only the footers follow", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- a\n\n## What\n\nRefs: DRM-12",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal(["6: the section \"## What\" has no text: write it"])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("ends a section at the next heading of the list only", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n### Detail\n\n## What\n- b",
            empty_commit_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
    ]),
    group("Git.TextBeforeSections", [
      it("passes a body that starts with a heading", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "## Why\n- It was wrong.\n\n## What\n- The sum.",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports text before the first heading", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "Some words.\n\n## Why\n- a\n\n## What\n- b",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "3: the body has text before the heading \"## Why\": move it into a section",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes blank lines before the first heading", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "\n  \n## Why\n- a\n\n## What\n- b",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reads the first heading of the list that is there", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "Words.\n## What\n- b",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "3: the body has text before the heading \"## What\": move it into a section",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("says nothing of a body with no heading of the list", fn() {
        // Act
        let problems =
          check_body(
            "fix(cart): keep",
            "Words.",
            text_before_sections(template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
    ]),
    group("the types that need no template", [
      it("passes a commit of a free type with no sections", fn() {
        // Act
        let problems =
          check_body(
            "docs(readme): fix a link",
            "",
            commit_sections(free_template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes a free type with the mark", fn() {
        // Act
        let problems =
          check_body("docs!: drop a page", "", commit_sections(free_template()))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reports a type that is not free", fn() {
        // Act
        let problems =
          check_body("fix(cart): keep", "", commit_sections(free_template()))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the text has no line \"## Why\": add the section with that heading",
          "1: the text has no line \"## What\": add the section with that heading",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reads the type in the case of the title form", fn() {
        // Act
        let problems =
          check_body(
            "Docs(readme): fix a link",
            "",
            commit_sections(free_template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the text has no line \"## Why\": add the section with that heading",
          "1: the text has no line \"## What\": add the section with that heading",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("passes a free type in any case when the form allows any case", fn() {
        // Act
        let problems =
          check_body(
            "DOCS(readme): fix a link",
            "",
            commit_sections(free_template_any_case()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("reads no type from a title that is not of the form", fn() {
        // Act
        let problems =
          check_body("docs fix a link", "", commit_sections(free_template()))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the text has no line \"## Why\": add the section with that heading",
          "1: the text has no line \"## What\": add the section with that heading",
        ])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
      it("frees each rule of the template", fn() {
        // Act
        let problems =
          check_body(
            "docs(readme): fix",
            "Words.\n## What\n## Why",
            text_before_sections(free_template()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the body")
      }),
    ]),
  ])
}

fn template() -> Template {
  create_template(headings: ["## Why", "## What"])
}

fn free_template() -> Template {
  template()
  |> set_free_types(
    types: ["docs"],
    form: create_title_form(
      types: ["feat", "fix", "docs"],
      scope: OptionalScope,
    ),
  )
}

fn free_template_any_case() -> Template {
  template()
  |> set_free_types(
    types: ["docs"],
    form: create_title_form(
      types: ["feat", "fix", "docs"],
      scope: OptionalScope,
    )
      |> set_type_case(AnyCase),
  )
}

fn check_body(
  title title: String,
  body body: String,
  rule rule: Rule,
) -> List(String) {
  let below_title = case body {
    "" -> NothingBelowTitle
    _ -> EmptyLineBelowTitle
  }
  let message =
    Message(
      kind: Commit,
      title:,
      body:,
      author: "",
      labels: None,
      comments: no_comments,
      below_title:,
    )
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules([rule]),
  )
  |> map(fn(problem) {
    to_string(get_place(problem).0) <> ": " <> get_message(problem)
  })
}

/// The rules of the snippet of the guide, which take one template.
fn snippet_rules() -> List(Rule) {
  get_rules(get_template_standards())
}
