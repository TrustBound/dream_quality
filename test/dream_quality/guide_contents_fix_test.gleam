//// The safe fix of Docs.GuideContents, attacked with guides where a list
//// of contents is easy to get wrong.

import dream_quality/rules/docs.{guide_contents}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixed_source, get_fixes, run_rule,
}
import dream_snippets/check.{heading_slug}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/bool.{guard}
import gleam/int.{to_string}
import gleam/list.{count, filter_map, length, map, map_fold}
import gleam/result.{map as map_ok, try}
import gleam/string.{drop_end, join, split, split_once, starts_with}

const path = "docs/guides/shop.md"

/// Headings whose anchors are easy to get wrong: letters outside ASCII,
/// punctuation, emoji, code spans, emphasis, tags, links, a `<` at the
/// end, a link with no `)`, many spaces and headings that come again.
const hard_headings = [
  "Café crème", "Straße & Ärger", "What's new? (v2.0)!", "🚀 Launch 🎉 now",
  "The `set_paths(_)` call", "`a_b` and _emphasis_ and __init__",
  "<em>Tags</em> & a < b", "[Docs](https://example.com/a) page", "日本語の見出し",
  "Ünïcödé — dash – en", "Many   spaces  here", "x__y_z", "Usage", "Usage",
  "usage", "Ñ-ñ 123_456", "Less than <", "[Broken](link with no end",
]

pub fn tests() -> TestSuite {
  describe("the fix of Docs.GuideContents", [
    it("writes the list before the first section", fn() {
      // Arrange
      let guide =
        "# Shop\n\nA guide.\n\n## Install\n\nText.\n\n## Use it\n\nText.\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\nA guide.\n\n## Contents\n\n- [Install](#install)\n- [Use it](#use-it)\n\n## Install\n\nText.\n\n## Use it\n\nText.\n",
      ))
      |> or_fail_with("Expected a list of the two sections")
    }),
    it("gives the anchor of dream_snippets for each hard heading", fn() {
      // Arrange
      let guide = "# Shop\n\n" <> join(map(hard_headings, format_section), "")

      // Act
      let anchors = map_ok(fix(guide), get_anchors)

      // Assert
      anchors
      |> should
      |> be_equal(Ok(number_slugs(map(hard_headings, heading_slug))))
      |> or_fail_with("Expected the anchors that dream_snippets gives")
    }),
    it("numbers the anchors of two sections with the same text", fn() {
      // Arrange
      let guide = "# Shop\n\n## Setup\n\n### Usage\n\n## Usage\n\n## Usage\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Contents\n\n- [Setup](#setup)\n- [Usage](#usage-1)\n- [Usage](#usage-2)\n\n## Setup\n\n### Usage\n\n## Usage\n\n## Usage\n",
      ))
      |> or_fail_with("Expected the third heading of one text to get -2")
    }),
    it("counts the new Contents heading for a later section of that name", fn() {
      // Arrange
      let guide = "# Shop\n\n## Install\n\n### Contents\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Contents\n\n- [Install](#install)\n\n## Install\n\n### Contents\n",
      ))
      |> or_fail_with("Expected only the ## section in the list")
    }),
    it("writes a heading with code, a link, an emoji and punctuation", fn() {
      // Arrange
      let guide =
        "# Shop\n\n## The `Cart` type\n\n## See [the docs](https://hex.pm)\n\n## What's new 🎉?\n\n## A [b] c\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Contents\n\n- [The Cart type](#the-cart-type)\n- [See the docs](#see-the-docs)\n- [What's new 🎉?](#whats-new-)\n- [A b c](#a-b-c)\n\n## The `Cart` type\n\n## See [the docs](https://hex.pm)\n\n## What's new 🎉?\n\n## A [b] c\n",
      ))
      |> or_fail_with(
        "Expected the text that a reader sees, and GitHub anchors",
      )
    }),
    it("leaves out a heading in a fence and in a list item", fn() {
      // Arrange
      let guide =
        "# Shop\n\n## Install\n\n```markdown\n## Not a heading\n```\n\n- ## In an item\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Contents\n\n- [Install](#install)\n\n## Install\n\n```markdown\n## Not a heading\n```\n\n- ## In an item\n",
      ))
      |> or_fail_with("Expected only the section at the top of the guide")
    }),
    it("puts the list in place of the text under a Contents heading", fn() {
      // Arrange
      let guide =
        "# Shop\n\n## Contents\n\nInstall, then use.\n\n## Install\n\n## Use\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Contents\n\n- [Install](#install)\n- [Use](#use)\n\n## Install\n\n## Use\n",
      ))
      |> or_fail_with("Expected one list, under the heading that was there")
    }),
    it("puts the list under a Contents heading at the end of the guide", fn() {
      // Arrange
      let guide = "# Shop\n\n## Install\n\n## Contents\n\nSee above."

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\n\n## Install\n\n## Contents\n\n- [Install](#install)\n",
      ))
      |> or_fail_with("Expected the list in place of the last text")
    }),
    it("gives no fix when the text under Contents holds code", fn() {
      // Arrange
      let guide =
        "# Shop\n\n## Contents\n\n```sh\ngleam add shop\n```\n\n## Install\n"

      // Act
      let count = count_fixes(guide)

      // Assert
      count
      |> should
      |> be_equal(Ok(0))
      |> or_fail_with("Expected no fix that removes code")
    }),
    it("gives no fix when a Contents heading at the end holds code", fn() {
      // Arrange
      let guide =
        "# Shop\n\n## Install\n\nRun it.\n\n## Contents\n\n```sh\ngleam add shop\n```\n"

      // Act
      let count = count_fixes(guide)

      // Assert
      count
      |> should
      |> be_equal(Ok(0))
      |> or_fail_with("Expected no fix that removes code at the end")
    }),
    it("gives no fix when the guide has no section", fn() {
      // Arrange
      let guide = "# Shop\n\nOnly text.\n\n### A group\n"

      // Act
      let count = count_fixes(guide)

      // Assert
      count
      |> should
      |> be_equal(Ok(0))
      |> or_fail_with("Expected no fix with nothing to list")
    }),
    it("keeps the line ends of a guide with CRLF", fn() {
      // Arrange
      let guide = "# Shop\r\n\r\nA guide.\r\n\r\n## Install\r\n\r\nText.\r\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "# Shop\r\n\r\nA guide.\r\n\r\n## Contents\r\n\r\n- [Install](#install)\r\n\r\n## Install\r\n\r\nText.\r\n",
      ))
      |> or_fail_with("Expected CRLF in the new lines")
    }),
    it("writes the list when the title is not on line 1", fn() {
      // Arrange
      let guide = "<!-- draft -->\n\nShop\n====\n\n## Install\n"

      // Act
      let fixed = fix(guide)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "<!-- draft -->\n\nShop\n====\n\n## Contents\n\n- [Install](#install)\n\n## Install\n",
      ))
      |> or_fail_with("Expected the list before the first section")
    }),
  ])
}

fn fix(guide: String) -> Result(String, SampleError) {
  run_rule(create_sample(path:, source: guide), guide_contents([path]))
  |> try(get_fixed_source(_, path:))
}

fn count_fixes(guide: String) -> Result(Int, SampleError) {
  run_rule(create_sample(path:, source: guide), guide_contents([path]))
  |> map_ok(get_fixes)
  |> map_ok(length)
}

fn format_section(heading: String) -> String {
  "## " <> heading <> "\n\nText.\n\n"
}

/// The anchors of the list of contents, in their order.
fn get_anchors(fixed: String) -> List(String) {
  fixed
  |> split("\n")
  |> filter_map(get_anchor)
}

fn get_anchor(line: String) -> Result(String, Nil) {
  use <- guard(!starts_with(line, "- ["), Error(Nil))
  use #(_, anchor) <- try(split_once(line, "](#"))
  Ok(drop_end(anchor, 1))
}

/// The slugs, with `-1`, `-2` on a slug that came before, as GitHub gives
/// them.
fn number_slugs(slugs: List(String)) -> List(String) {
  let #(_, numbered) = map_fold(slugs, [], number_slug)
  numbered
}

fn number_slug(seen: List(String), slug: String) -> #(List(String), String) {
  let numbered = case count(seen, is_same(_, slug)) {
    0 -> slug
    earlier -> slug <> "-" <> to_string(earlier)
  }
  #([slug, ..seen], numbered)
}

fn is_same(earlier: String, slug: String) -> Bool {
  earlier == slug
}
