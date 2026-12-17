import dream_quality/markdown.{Comment, Fence, Heading, TextLine, parse_markdown}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}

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
        Heading(level: 1, text: "Shop", line: 1),
        Heading(level: 3, text: "Install", line: 2),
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
      |> be_equal([Heading(level: 2, text: "C#", line: 1)])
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
      |> be_equal([Heading(level: 2, text: "", line: 1)])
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
      |> be_equal([Heading(level: 1, text: "Shop", line: 1)])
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
      |> be_equal([TextLine(text: "####### Shop", line: 1)])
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
      |> be_equal([TextLine(text: "#shop", line: 1)])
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
      |> be_equal([TextLine(text: "```a` b```", line: 1)])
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
    it("reads a line with an indent of four as text", fn() {
      // Arrange
      let text = "    # Shop"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([TextLine(text: "    # Shop", line: 1)])
      |> or_fail_with("Expected text")
    }),
    it("reads a line with a tab before it as text", fn() {
      // Arrange
      let text = "\t```"

      // Act
      let blocks = parse_markdown(text)

      // Assert
      blocks
      |> should
      |> be_equal([TextLine(text: "	```", line: 1)])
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
        Heading(level: 1, text: "A", line: 1),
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
        Heading(level: 1, text: "C", line: 4),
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
        Heading(level: 1, text: "C", line: 2),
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
      |> be_equal([TextLine(text: "See <!-- nolint:A -- b -->", line: 1)])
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
      |> be_equal([TextLine(text: "a", line: 1), TextLine(text: "b", line: 4)])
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
  ])
}
