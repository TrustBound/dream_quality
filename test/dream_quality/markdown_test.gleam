import dream_quality/markdown.{
  Comment, Definition, Fence, Heading, HtmlLink, ImageLink, OtherBlock,
  Paragraph, TextLink, get_block_links, get_plain_text, parse_links,
  parse_markdown,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}

pub fn tests() -> TestSuite {
  describe("the Markdown reader", [
    it("reads the level and the text of each heading", fn() {
      // Arrange
      let text = "# Shop\n### Install ##\n"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Heading(level: 1, text: "Shop", line: 1, in_container: False),
        Heading(level: 3, text: "Install", line: 2, in_container: False),
      ])
      |> or_fail_with("Expected two headings")
    }),
    it("keeps a sign that ends a word of a heading", fn() {
      // Arrange
      let text = "## C#"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Heading(level: 2, text: "C#", line: 1, in_container: False)])
      |> or_fail_with("Expected C# to stay")
    }),
    it("reads a heading of signs alone as empty", fn() {
      // Arrange
      let text = "## ##"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Heading(level: 2, text: "", line: 1, in_container: False)])
      |> or_fail_with("Expected an empty heading")
    }),
    it("reads a heading with a tab after its signs", fn() {
      // Arrange
      let text = "#\tShop"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Heading(level: 1, text: "Shop", line: 1, in_container: False),
      ])
      |> or_fail_with("Expected a heading")
    }),
    it("reads seven signs as text", fn() {
      // Arrange
      let text = "####### Shop"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Paragraph(line: 1, last_line: 1, text: "####### Shop")])
      |> or_fail_with("Expected text")
    }),
    it("reads a sign with no space after it as text", fn() {
      // Arrange
      let text = "#shop"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Paragraph(line: 1, last_line: 1, text: "#shop")])
      |> or_fail_with("Expected text")
    }),
    it("reads the language and the code of a fence", fn() {
      // Arrange
      let text = "```gleam title=cart\nlet a = 1\n```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Fence(language: "gleam", code: "let a = 1", line: 1, last_line: 3),
      ])
      |> or_fail_with("Expected a Gleam fence")
    }),
    it("reads a heading inside a fence as code", fn() {
      // Arrange
      let text = "```\n# Shop\n```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "", code: "# Shop", line: 1, last_line: 3)])
      |> or_fail_with("Expected code")
    }),
    it("reads a comment inside a fence as code", fn() {
      // Arrange
      let text = "```md\n<!-- nolint:A -- b -->\n```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Fence(
          language: "md",
          code: "<!-- nolint:A -- b -->",
          line: 1,
          last_line: 3,
        ),
      ])
      |> or_fail_with("Expected code")
    }),
    it("keeps a shorter fence inside a longer one", fn() {
      // Arrange
      let text = "````md\n```gleam\nx\n```\n````"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Fence(
          language: "md",
          code: "```gleam
x
```",
          line: 1,
          last_line: 5,
        ),
      ])
      |> or_fail_with("Expected one fence")
    }),
    it("ends a fence only with its own sign", fn() {
      // Arrange
      let text = "~~~\n```\n~~~"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "", code: "```", line: 1, last_line: 3)])
      |> or_fail_with("Expected the tildes to end it")
    }),
    it("ends a fence with more signs than it opened with", fn() {
      // Arrange
      let text = "```\nx\n`````"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "", code: "x", line: 1, last_line: 3)])
      |> or_fail_with("Expected the fence to end")
    }),
    it("does not end a fence at signs with text after them", fn() {
      // Arrange
      let text = "```\n``` x\n```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "", code: "``` x", line: 1, last_line: 3)])
      |> or_fail_with("Expected code")
    }),
    it("does not end a fence at signs with an indent of four", fn() {
      // Arrange
      let text = "```\n    ```\n```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "", code: "    ```", line: 1, last_line: 3)])
      |> or_fail_with("Expected code")
    }),
    it("reads a fence with no end to the end of the text", fn() {
      // Arrange
      let text = "```gleam\nx"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Fence(language: "gleam", code: "x", line: 1, last_line: 2)])
      |> or_fail_with("Expected the fence to go to the end")
    }),
    it("reads backticks with a backtick after them as text", fn() {
      // Arrange
      let text = "```a` b```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Paragraph(line: 1, last_line: 1, text: "```a` b```")])
      |> or_fail_with("Expected text")
    }),
    it("takes the indent of the fence from its code", fn() {
      // Arrange
      let text = "   ```\n   a\n     b\n   ```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Fence(
          language: "",
          code: "a
  b",
          line: 1,
          last_line: 4,
        ),
      ])
      |> or_fail_with("Expected the indent to go")
    }),
    it("reads a line with an indent of four as indented code", fn() {
      // Arrange
      let text = "    # Shop"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([OtherBlock(line: 1, last_line: 1)])
      |> or_fail_with("Expected text")
    }),
    it("reads a line with a tab before it as indented code", fn() {
      // Arrange
      let text = "\t```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([OtherBlock(line: 1, last_line: 1)])
      |> or_fail_with("Expected text")
    }),
    it("reads Windows line ends", fn() {
      // Arrange
      let text = "# A\r\n```gleam\r\nx\r\n```\r\n"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Heading(level: 1, text: "A", line: 1, in_container: False),
        Fence(language: "gleam", code: "x", line: 2, last_line: 4),
      ])
      |> or_fail_with("Expected no carriage return")
    }),
    it("reads the text of a comment on one line", fn() {
      // Arrange
      let text = "<!-- nolint:A -- b -->"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([Comment(text: "nolint:A -- b", line: 1, last_line: 1)])
      |> or_fail_with("Expected a comment")
    }),
    it("reads a comment over several lines", fn() {
      // Arrange
      let text = "<!--\nnolint:A -- b\n-->\n# C"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Comment(text: "nolint:A -- b", line: 1, last_line: 3),
        Heading(level: 1, text: "C", line: 4, in_container: False),
      ])
      |> or_fail_with("Expected a comment and a heading")
    }),
    it("reads an empty comment and goes on", fn() {
      // Arrange
      let text = "<!-->\n# C"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Comment(text: "", line: 1, last_line: 1),
        Heading(level: 1, text: "C", line: 2, in_container: False),
      ])
      |> or_fail_with("Expected the heading after the comment")
    }),
    it("reads a comment with no end to the end of the text", fn() {
      // Arrange
      let text = "<!-- a\n# B"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Comment(
          text: "a
# B",
          line: 1,
          last_line: 2,
        ),
      ])
      |> or_fail_with("Expected the comment to go to the end")
    }),
    it("reads a comment after text as text", fn() {
      // Arrange
      let text = "See <!-- nolint:A -- b -->"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Paragraph(line: 1, last_line: 1, text: "See <!-- nolint:A -- b -->"),
      ])
      |> or_fail_with("Expected text")
    }),
    it("gives no block for a blank line", fn() {
      // Arrange
      let text = "a\n\n  \nb"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([
        Paragraph(line: 1, last_line: 1, text: "a"),
        Paragraph(line: 4, last_line: 4, text: "b"),
      ])
      |> or_fail_with("Expected two lines")
    }),
    it("gives no block for an empty text", fn() {
      // Arrange
      let text = ""

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([])
      |> or_fail_with("Expected no block")
    }),
    it("reads the text and the target of a link", fn() {
      // Arrange
      let line = "See [the guide](docs/guide.md)."

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "the guide", target: "docs/guide.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads an image", fn() {
      // Arrange
      let line = "![logo](logo.png)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([ImageLink(text: "logo", target: "logo.png")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads an image inside a link", fn() {
      // Arrange
      let line = "[![CI](badge.svg)](https://ci.example.com)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([
        ImageLink(text: "CI", target: "badge.svg"),
        TextLink(text: "![CI](badge.svg)", target: "https://ci.example.com"),
      ])
      |> or_fail_with("Expected the links of the line")
    }),
    it("drops the title of a target", fn() {
      // Arrange
      let line = "[a](guide.md \"The guide\")"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "guide.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a target in angle brackets", fn() {
      // Arrange
      let line = "[a](<my guide.md>)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "my guide.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a target with a pair of brackets", fn() {
      // Arrange
      let line = "[a](https://example.com/a_(b))"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "https://example.com/a_(b)")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads two links of one line", fn() {
      // Arrange
      let line = "[a](a.md) and [b](b.md)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([
        TextLink(text: "a", target: "a.md"),
        TextLink(text: "b", target: "b.md"),
      ])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a link after a bracket that is not a link", fn() {
      // Arrange
      let line = "[x] [a](a.md)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "a.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads no link in code", fn() {
      // Arrange
      let line = "Write `[a](b.md)` here"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a link between two code spans", fn() {
      // Arrange
      let line = "`x` [a](b.md) `y`"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "b.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it(
      "reads a link after a backtick with no end, as the backtick is text",
      fn() {
        // Arrange
        let line = "a ` [a](b.md)"

        // Act
        let links = parse_links(line)

        // Assert
        links
        |> should
        |> be_equal([TextLink(text: "a", target: "b.md")])
        |> or_fail_with("Expected the links of the line")
      },
    ),
    it("reads no link with an escaped bracket", fn() {
      // Arrange
      let line = "\\[a](b.md)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads no reference link", fn() {
      // Arrange
      let line = "[a][guide]"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads no link with no end to its target", fn() {
      // Arrange
      let line = "[a](b.md"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads no link in an empty line", fn() {
      // Arrange
      let line = ""

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a link after a closing bracket with no open one", fn() {
      // Arrange
      let line = "a] [b](b.md)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "b", target: "b.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    it("reads a target in an angle bracket with no end", fn() {
      // Arrange
      let line = "[a](<b.md)"

      // Act
      let links = parse_links(line)

      // Assert
      links
      |> should
      |> be_equal([TextLink(text: "a", target: "b.md")])
      |> or_fail_with("Expected the links of the line")
    }),
    group("the forms of CommonMark", [
      it(
        "reads a line of equal signs under a paragraph as a heading of level 1",
        fn() {
          // Arrange
          let text = "Shop\n==="

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([
            Heading(line: 1, level: 1, text: "Shop", in_container: False),
          ])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it(
        "reads a line of dashes under two lines as one heading of level 2",
        fn() {
          // Arrange
          let text = "Big\nshop\n---"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([
            Heading(line: 1, level: 2, text: "Big shop", in_container: False),
          ])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads a line of dashes after a blank line as a thematic break", fn() {
        // Arrange
        let text = "Shop\n\n---"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "Shop"),
          OtherBlock(line: 3, last_line: 3),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a line of equal signs with no paragraph as text", fn() {
        // Arrange
        let text = "==="

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "===")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads spaced stars as a thematic break and not a list", fn() {
        // Arrange
        let text = "* * *"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 1)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it(
        "reads an underline with four spaces before it as text of the paragraph",
        fn() {
          // Arrange
          let text = "Shop\n    ==="

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([Paragraph(line: 1, last_line: 2, text: "Shop\n===")])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads a heading in a block quote", fn() {
        // Arrange
        let text = "> # Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Heading(line: 1, level: 1, text: "Shop", in_container: True),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a fence in a block quote", fn() {
        // Arrange
        let text = "> ```sh\n> ls\n> ```"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Fence(line: 1, last_line: 3, language: "sh", code: "ls")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("ends a fence in a quote at the end of the quote", fn() {
        // Arrange
        let text = "> ```sh\n> ls\nafter"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Fence(line: 1, last_line: 2, language: "sh", code: "ls"),
          Paragraph(line: 3, last_line: 3, text: "after"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a lazy line as part of the paragraph of a quote", fn() {
        // Arrange
        let text = "> one\ntwo"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 2, text: "one\ntwo")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("does not read a fence after a quote as a lazy line", fn() {
        // Arrange
        let text = "> one\n```\nx\n```"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "one"),
          Fence(line: 2, last_line: 4, language: "", code: "x"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a quote with no space after its sign", fn() {
        // Arrange
        let text = "># Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Heading(line: 1, level: 1, text: "Shop", in_container: True),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a quote inside a quote", fn() {
        // Arrange
        let text = ">> # Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Heading(line: 1, level: 1, text: "Shop", in_container: True),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a fence in a list item at the indent of its text", fn() {
        // Arrange
        let text = "- step\n\n  ```gleam\n  a\n  ```"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "step"),
          Fence(line: 3, last_line: 5, language: "gleam", code: "a"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a fence in an ordered item at the indent of its text", fn() {
        // Arrange
        let text = "10. step\n\n    ```gleam\n    a\n    ```"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "step"),
          Fence(line: 3, last_line: 5, language: "gleam", code: "a"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it(
        "reads a line with too little indent after a list item as a new block",
        fn() {
          // Arrange
          let text = "- step\n\n```\nx\n```"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([
            Paragraph(line: 1, last_line: 1, text: "step"),
            Fence(line: 3, last_line: 5, language: "", code: "x"),
          ])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads code in a list item with four spaces after the marker", fn() {
        // Arrange
        let text = "-     code"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 1)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a list item with a paren after its number", fn() {
        // Arrange
        let text = "1) step\n   # Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "step"),
          Heading(line: 2, level: 1, text: "Shop", in_container: True),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("does not start a list at 2 inside a paragraph", fn() {
        // Arrange
        let text = "Shop\n2. step"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 2, text: "Shop\n2. step")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("starts a list at 1 inside a paragraph", fn() {
        // Arrange
        let text = "Shop\n1. step"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "Shop"),
          Paragraph(line: 2, last_line: 2, text: "step"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("does not start an empty list item inside a paragraph", fn() {
        // Arrange
        let text = "Shop\n-\nmore"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Heading(line: 1, level: 2, text: "Shop", in_container: False),
          Paragraph(line: 3, last_line: 3, text: "more"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads ten digits as text and not a list", fn() {
        // Arrange
        let text = "1234567890. step"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "1234567890. step")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a tab after a quote sign as indent", fn() {
        // Arrange
        let text = "\t# Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 1)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a pre block until its closing tag, with blank lines", fn() {
        // Arrange
        let text = "<pre>\n# a\n\n# b\n</pre>\n# c"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 5),
          Heading(line: 6, level: 1, text: "c", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("ends a pre block on its own line", fn() {
        // Arrange
        let text = "<pre>x</pre>\n# c"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 1),
          Heading(line: 2, level: 1, text: "c", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a block tag until a blank line", fn() {
        // Arrange
        let text = "<div>\n# a\n\n# b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 2),
          Heading(line: 4, level: 1, text: "b", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a closing block tag as the start of an HTML block", fn() {
        // Arrange
        let text = "</div>\n# a"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 2)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a processing instruction until its end", fn() {
        // Arrange
        let text = "<?php\n# a\n?>\n# b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 3),
          Heading(line: 4, level: 1, text: "b", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a declaration until its end", fn() {
        // Arrange
        let text = "<!DOCTYPE html>\n# b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 1),
          Heading(line: 2, level: 1, text: "b", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a CDATA block until its end", fn() {
        // Arrange
        let text = "<![CDATA[\n# a\n]]>\n# b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 3),
          Heading(line: 4, level: 1, text: "b", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a whole other tag on its own line as an HTML block", fn() {
        // Arrange
        let text = "<custom-tag a=\"1\">\n# a\n\n# b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          OtherBlock(line: 1, last_line: 2),
          Heading(line: 4, level: 1, text: "b", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("does not let a whole other tag interrupt a paragraph", fn() {
        // Arrange
        let text = "Shop\n<custom-tag>"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 2, text: "Shop\n<custom-tag>"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a line with text after an other tag as a paragraph", fn() {
        // Arrange
        let text = "<span>a</span> b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "<span>a</span> b")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("lets a block tag interrupt a paragraph", fn() {
        // Arrange
        let text = "Shop\n<div>\nx"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "Shop"),
          OtherBlock(line: 2, last_line: 3),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a comment in a list item", fn() {
        // Arrange
        let text = "- <!-- nolint:A -- b -->"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Comment(line: 1, last_line: 1, text: "nolint:A -- b")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a definition with a title", fn() {
        // Arrange
        let text = "[g]: docs/g.md \"Guide\""

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Definition(line: 1, label: "g", target: "docs/g.md")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a definition with its target in angle brackets", fn() {
        // Arrange
        let text = "[My  Guide]: <docs/a b.md>"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Definition(line: 1, label: "my guide", target: "docs/a b.md"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a line with text after the target as a paragraph", fn() {
        // Arrange
        let text = "[g]: docs/g.md more text"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "[g]: docs/g.md more text"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads definitions only at the start of a paragraph", fn() {
        // Arrange
        let text = "Shop\n[g]: docs/g.md"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 2, text: "Shop\n[g]: docs/g.md"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads the definitions and then the rest of a paragraph", fn() {
        // Arrange
        let text = "[g]: docs/g.md\nShop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Definition(line: 1, label: "g", target: "docs/g.md"),
          Paragraph(line: 2, last_line: 2, text: "Shop"),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("ends an item that starts blank at a line with no indent", fn() {
        // Arrange
        let text = "-\n\nfoo"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 3, last_line: 3, text: "foo")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it(
        "reads a link with its text over two lines, at the line where it starts",
        fn() {
          // Arrange
          let text = "a\nb [one\ntwo](t.md)"

          // Act
          let links = get_block_links(parse_markdown(text))

          // Assert
          links
          |> should
          |> be_equal([#(TextLink(text: "one\ntwo", target: "t.md"), 2)])
          |> or_fail_with("Expected the links with their lines")
        },
      ),
      it("reads a full reference link with its definition", fn() {
        // Arrange
        let text = "[a][G]\n\n[g]: t.md"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "a", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a collapsed reference link with its definition", fn() {
        // Arrange
        let text = "[G][]\n\n[g]: t.md"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "G", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a shortcut reference link with its definition", fn() {
        // Arrange
        let text = "[G]\n\n[g]: t.md"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "G", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("takes the first of two definitions with one label", fn() {
        // Arrange
        let text = "[a]\n\n[a]: one.md\n[a]: two.md"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "a", target: "one.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link from a reference with no definition", fn() {
        // Arrange
        let text = "[a][b] and [c]"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads an HTML link with single quotes", fn() {
        // Arrange
        let text = "<a class=\"x\" href='#top'>top</a>"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(HtmlLink(target: "#top"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads an HTML link with no quotes", fn() {
        // Arrange
        let text = "<A HREF=#top>top</A>"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(HtmlLink(target: "#top"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link in an HTML tag that is not a link", fn() {
        // Arrange
        let text = "<img src=\"#top\">"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link in a comment over three lines", fn() {
        // Arrange
        let text = "a <!-- b\n[z](t.md)\n--> c"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link after an empty comment", fn() {
        // Arrange
        let text = "a <!--> [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link in a code span of two backticks as code", fn() {
        // Arrange
        let text = "``[a](b.md)``"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link after a code span with a backtick inside it", fn() {
        // Arrange
        let text = "``a ` b`` [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a target in angle brackets with a space", fn() {
        // Arrange
        let text = "[a](<b c.md>)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "a", target: "b c.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads an address in angle brackets as text", fn() {
        // Arrange
        let text = "<https://x.y> [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a less-than sign that starts no tag as text", fn() {
        // Arrange
        let text = "a < b [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link in a heading of a quote", fn() {
        // Arrange
        let text = "> # [a](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "a", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link in an HTML block", fn() {
        // Arrange
        let text = "<div>\n[a](t.md)\n</div>"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads an escaped bracket as text", fn() {
        // Arrange
        let text = "\\[a](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("gives the text of a heading with a badge", fn() {
        // Arrange
        let text = "License <a href=\"x\"><img alt=\"t\" src=\"y\"></a>"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("License")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("gives the text of emphasis and code", fn() {
        // Arrange
        let text = "**Get** _started_ with `shop`"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("Get started with shop")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("keeps an underscore inside a word", fn() {
        // Arrange
        let text = "snake_case __bold__"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("snake_case bold")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("gives the text of a link and drops its target", fn() {
        // Arrange
        let text = "See [the guide](g.md \"G\") now"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("See the guide now")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops an image with a reference", fn() {
        // Arrange
        let text = "A ![logo][l] B"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A B")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("gives the text of a reference link", fn() {
        // Arrange
        let text = "A [guide][g] B"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A guide B")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("keeps an escaped sign", fn() {
        // Arrange
        let text = "\\*shop\\*"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("*shop*")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("reads the entities of a heading", fn() {
        // Arrange
        let text = "Tom &amp; Jerry&nbsp;Shop"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("Tom & Jerry Shop")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it(
        "reads a lazy line with an inline tag as part of the paragraph of a quote",
        fn() {
          // Arrange
          let text = "> one\n<span>"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([Paragraph(line: 1, last_line: 2, text: "one\n<span>")])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads a list item with a plus sign", fn() {
        // Arrange
        let text = "+ step\n  # Shop"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "step"),
          Heading(line: 2, level: 1, text: "Shop", in_container: True),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads three underscores as a thematic break", fn() {
        // Arrange
        let text = "___"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 1)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a sign that starts no declaration as text", fn() {
        // Arrange
        let text = "<!1\n# a"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "<!1"),
          Heading(line: 2, level: 1, text: "a", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a tag whose name starts with a digit as text", fn() {
        // Arrange
        let text = "<1a>\n# a"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([
          Paragraph(line: 1, last_line: 1, text: "<1a>"),
          Heading(line: 2, level: 1, text: "a", in_container: False),
        ])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it(
        "reads a closing pre tag alone as an HTML block that ends at a blank line",
        fn() {
          // Arrange
          let text = "</pre>\n# a\n\n# b"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([
            OtherBlock(line: 1, last_line: 2),
            Heading(line: 4, level: 1, text: "b", in_container: False),
          ])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads a single less-than sign as text", fn() {
        // Arrange
        let text = "<"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "<")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads two lines of indented code as one block", fn() {
        // Arrange
        let text = "    a\n    b"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([OtherBlock(line: 1, last_line: 2)])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a comment with three spaces before it", fn() {
        // Arrange
        let text = "   <!-- note -->"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Comment(line: 1, last_line: 1, text: "note")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads an empty comment with a dash", fn() {
        // Arrange
        let text = "<!--->"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Comment(line: 1, last_line: 1, text: "")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a definition with an empty label as text", fn() {
        // Arrange
        let text = "[ ]: t.md"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "[ ]: t.md")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a definition with a bracket in its label as text", fn() {
        // Arrange
        let text = "[a[b]: t.md"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "[a[b]: t.md")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it("reads a definition with no target as text", fn() {
        // Arrange
        let text = "[a]:"

        // Act
        let blocks = parse_markdown(text)

        // Assert
        blocks
        |> should
        |> be_equal([Paragraph(line: 1, last_line: 1, text: "[a]:")])
        |> or_fail_with("Expected the blocks of CommonMark")
      }),
      it(
        "reads a definition with an angle target that does not end as text",
        fn() {
          // Arrange
          let text = "[a]: <t.md"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([Paragraph(line: 1, last_line: 1, text: "[a]: <t.md")])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
      it("reads a link after a comment that does not end", fn() {
        // Arrange
        let text = "a <!-- b [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link after a tag whose name starts with a digit", fn() {
        // Arrange
        let text = "<1a> [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a link after a tag name with a sign after it", fn() {
        // Arrange
        let text = "a <ab=c> [z](t.md)"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "z", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link from an anchor with no href", fn() {
        // Arrange
        let text = "<a name=\"x\">x</a>"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads no link from an anchor with an href and no value", fn() {
        // Arrange
        let text = "<a href>x</a>"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("reads a shortcut link before a label that does not end", fn() {
        // Arrange
        let text = "[a][b\n\n[a]: t.md"

        // Act
        let links = get_block_links(parse_markdown(text))

        // Assert
        links
        |> should
        |> be_equal([#(TextLink(text: "a", target: "t.md"), 1)])
        |> or_fail_with("Expected the links with their lines")
      }),
      it("keeps a backslash before a letter", fn() {
        // Arrange
        let text = "\\a"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("\\a")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops an underscore at the start of a heading", fn() {
        // Arrange
        let text = "_a_"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("a")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops an image with brackets and parens in it", fn() {
        // Arrange
        let text = "A ![a [b] c](d (e) f) B"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A B")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops an image with a reference with brackets in it", fn() {
        // Arrange
        let text = "A ![a][b [c]] B"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A B")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops an image with no target, as a definition can name it", fn() {
        // Arrange
        let text = "A ![a] B"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A B")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops the rest of a heading after an image with no end", fn() {
        // Arrange
        let text = "A ![a](b"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it("drops the rest of a heading after an image text with no end", fn() {
        // Arrange
        let text = "A ![a"

        // Act
        let plain = get_plain_text(text)

        // Assert
        plain
        |> should
        |> be_equal("A")
        |> or_fail_with("Expected the text that a reader sees")
      }),
      it(
        "reads an underlined heading in a list item as a heading inside a container",
        fn() {
          // Arrange
          let text = "- Shop\n  ---"

          // Act
          let blocks = parse_markdown(text)

          // Assert
          blocks
          |> should
          |> be_equal([
            Heading(line: 1, level: 2, text: "Shop", in_container: True),
          ])
          |> or_fail_with("Expected the blocks of CommonMark")
        },
      ),
    ]),
  ])
}
