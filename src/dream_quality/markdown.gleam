//// Reads the blocks of a Markdown text, with their lines, for a rule that
//// reads Markdown.
////
//// The reader reads lines. It knows a fence inside a longer fence, a fence
//// of tildes, an HTML comment, an indent of up to three spaces, and Windows
//// line ends. It does not know a heading that is underlined with `===` or
//// `---`, or a fence inside a list or a quote: such a line is a `TextLine`.

import gleam/list.{append, flatten, map, reverse}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, last, replace, split,
  split_once, starts_with, to_graphemes, trim,
}

/// One block of a Markdown text. Each block has its first line, counted
/// from 1, as `block.line`.
pub type Block {
  /// A heading of one to six `#`: its line, its level, and its text
  /// without the `#` signs.
  Heading(line: Int, level: Int, text: String)
  /// A code fence of three or more backticks or tildes: the first word
  /// after the opening fence, such as `gleam`, the code between the two
  /// fences, and the lines of the two fences. A fence with no end goes to
  /// the end of the text.
  Fence(line: Int, last_line: Int, language: String, code: String)
  /// An HTML comment that starts a line: the text between `<!--` and
  /// `-->`, and its first and last line. A comment with no end goes to the
  /// end of the text.
  Comment(line: Int, last_line: Int, text: String)
  /// Each other line that is not blank, as it is in the text.
  TextLine(line: Int, text: String)
}

/// A link of one line of Markdown.
pub type Link {
  /// `[text](target)`: the text between the brackets, and the target
  /// without its title.
  TextLink(text: String, target: String)
  /// `![text](target)`: an image, with its text and its source.
  ImageLink(text: String, target: String)
}

/// A `[` with no `]` yet: the kind of link that it opens, and its text
/// from the last character.
type OpenLink {
  OpenLink(kind: LinkKind, text: List(String))
}

/// The two kinds of link.
type LinkKind {
  TextKind
  ImageKind
}

/// What the reader is in, before the line that it reads.
type State {
  Reading
  InFence(OpenFence)
  InComment(OpenComment)
}

/// A fence with no end yet: its sign, the number of signs, its indent, its
/// language, its first line, and its code lines from the last.
type OpenFence {
  OpenFence(
    sign: String,
    size: Int,
    indent: Int,
    language: String,
    line: Int,
    code: List(String),
  )
}

/// A comment with no end yet: its first line, and its text lines from the
/// last.
type OpenComment {
  OpenComment(line: Int, text: List(String))
}

/// Reads the blocks of the text, in order.
///
/// Returns each heading, fence, comment and other line that is not blank.
/// A `#` heading, a fence and a comment inside a fence are code of the
/// fence.
///
/// ### Find the fences with no language <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/markdown_fences.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/markdown.{type Block, Fence, parse_markdown}
/// import gleam/list.{filter_map}
///
/// /// The line of each code fence of the guide that names no language.
/// pub fn get_unnamed_fence_lines(guide: String) -> List(Int) {
///   guide
///   |> parse_markdown
///   |> filter_map(get_unnamed_line)
/// }
///
/// /// The lines of the unnamed fences of a short guide: 7.
/// pub fn get_example_lines() -> List(Int) {
///   get_unnamed_fence_lines(
///     "# Shop\n\n```gleam\nlet total = 1\n```\n\n```\ngleam add shop\n```\n",
///   )
/// }
///
/// fn get_unnamed_line(block: Block) -> Result(Int, Nil) {
///   case block {
///     Fence(language: "", line:, ..) -> Ok(line)
///     _ -> Error(Nil)
///   }
/// }
/// ```
pub fn parse_markdown(text: String) -> List(Block) {
  text
  |> split("\n")
  |> map(drop_line_end)
  |> read_lines(number: 1, state: Reading, blocks: [])
}

/// Reads the links of one line of Markdown, such as the text of a
/// `TextLine` or a `Heading`.
///
/// Returns each inline link and image, in order, also an image inside a
/// link. The reader skips each part of the line from its first backtick to
/// its last backtick, because a link in code is not a link. It skips an
/// escaped bracket, a reference link such as `[text][name]`, and an HTML
/// link.
///
/// ### Read the targets of a line <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/markdown_links.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/markdown.{type Link, ImageLink, TextLink, parse_links}
/// import gleam/list.{map}
///
/// /// The target of each link and image of a line of a README:
/// /// `["logo.png", "docs/guides/start.md"]`.
/// pub fn get_example_targets() -> List(String) {
///   "![Shop](logo.png) Read [the first guide](docs/guides/start.md \"Start\")."
///   |> parse_links
///   |> map(get_link_target)
/// }
///
/// fn get_link_target(link: Link) -> String {
///   case link {
///     TextLink(target:, ..) -> target
///     ImageLink(target:, ..) -> target
///   }
/// }
/// ```
pub fn parse_links(line: String) -> List(Link) {
  line
  |> drop_code(code_start: split_once(line, "`"))
  |> to_graphemes
  |> read_links(open: [], links: [])
}

fn drop_line_end(line: String) -> String {
  case ends_with(line, "\r") {
    True -> drop_end(line, 1)
    False -> line
  }
}

fn read_lines(
  lines: List(String),
  number number: Int,
  state state: State,
  blocks blocks: List(Block),
) -> List(Block) {
  case lines {
    [] -> reverse(append(close_open_block(state, number - 1), blocks))
    [line, ..rest] -> {
      let #(next, read) = read_line(line, number:, state:)
      read_lines(
        rest,
        number: number + 1,
        state: next,
        blocks: append(read, blocks),
      )
    }
  }
}

/// A fence or a comment with no end goes to the last line of the text.
fn close_open_block(state: State, last_line: Int) -> List(Block) {
  case state {
    Reading -> []
    InFence(fence) -> [create_fence(fence, last_line:)]
    InComment(comment) -> [create_comment(comment, last: "", last_line:)]
  }
}

fn read_line(
  line: String,
  number number: Int,
  state state: State,
) -> #(State, List(Block)) {
  case state {
    Reading -> read_new_line(line, indent: get_indent(line, from: 0), number:)
    InFence(fence) -> read_fence_line(line, number:, fence:)
    InComment(comment) -> read_comment_line(line, number:, comment:)
  }
}

/// A line with an indent of four or more is never a heading, a fence or a
/// comment.
fn read_new_line(
  line: String,
  indent indent: Int,
  number number: Int,
) -> #(State, List(Block)) {
  case indent > 3, drop_start(line, indent) {
    True, _ -> read_text_line(line, number:)
    False, "```" <> _ as body ->
      open_fence(body, sign: "`", indent:, number:, line:)
    False, "~~~" <> _ as body ->
      open_fence(body, sign: "~", indent:, number:, line:)
    False, "<!--" <> rest -> open_comment(rest, number:)
    False, "#" <> _ as body -> read_heading(body, line:, number:)
    False, _ -> read_text_line(line, number:)
  }
}

/// The indent of a line: a space counts 1, and a tab counts 4.
fn get_indent(line: String, from from: Int) -> Int {
  case line {
    " " <> rest -> get_indent(rest, from: from + 1)
    "\t" <> rest -> get_indent(rest, from: from + 4)
    _ -> from
  }
}

fn read_text_line(line: String, number number: Int) -> #(State, List(Block)) {
  case trim(line) {
    "" -> #(Reading, [])
    _ -> #(Reading, [TextLine(text: line, line: number)])
  }
}

/// A fence of backticks whose first line has another backtick after the
/// signs is not a fence: it is code inside a line.
fn open_fence(
  body: String,
  sign sign: String,
  indent indent: Int,
  number number: Int,
  line line: String,
) -> #(State, List(Block)) {
  let size = count_signs(body, sign:, from: 0)
  let info = trim(drop_start(body, size))
  case is_code_in_line(sign, info) {
    True -> read_text_line(line, number:)
    False -> #(
      InFence(
        OpenFence(
          sign:,
          size:,
          indent:,
          language: get_first_word(info),
          line: number,
          code: [],
        ),
      ),
      [],
    )
  }
}

fn is_code_in_line(sign: String, info: String) -> Bool {
  sign == "`" && contains(info, "`")
}

fn count_signs(text: String, sign sign: String, from from: Int) -> Int {
  case starts_with(text, sign) {
    True -> count_signs(drop_start(text, 1), sign:, from: from + 1)
    False -> from
  }
}

fn get_first_word(info: String) -> String {
  case split_once(replace(info, "\t", " "), " ") {
    Ok(#(word, _rest)) -> word
    Error(Nil) -> info
  }
}

/// The end of a fence has the same sign, at least as many signs, an indent
/// of at most three, and nothing after the signs.
fn read_fence_line(
  line: String,
  number number: Int,
  fence fence: OpenFence,
) -> #(State, List(Block)) {
  case is_fence_end(line, indent: get_indent(line, from: 0), fence:) {
    True -> #(Reading, [create_fence(fence, last_line: number)])
    False -> #(
      InFence(
        OpenFence(..fence, code: [
          drop_indent(line, up_to: fence.indent),
          ..fence.code
        ]),
      ),
      [],
    )
  }
}

fn is_fence_end(
  line: String,
  indent indent: Int,
  fence fence: OpenFence,
) -> Bool {
  let body = drop_start(line, indent)
  let size = count_signs(body, sign: fence.sign, from: 0)
  indent <= 3 && is_fence_close(body, size:, fence:)
}

fn is_fence_close(
  body: String,
  size size: Int,
  fence fence: OpenFence,
) -> Bool {
  size >= fence.size && trim(drop_start(body, size)) == ""
}

/// The code of a fence loses as many spaces of indent as its first fence
/// has.
fn drop_indent(line: String, up_to up_to: Int) -> String {
  case up_to > 0, line {
    True, " " <> rest -> drop_indent(rest, up_to: up_to - 1)
    _, _ -> line
  }
}

fn create_fence(fence: OpenFence, last_line last_line: Int) -> Block {
  Fence(
    language: fence.language,
    code: join(reverse(fence.code), "\n"),
    line: fence.line,
    last_line:,
  )
}

/// `<!-->` and `<!--->` are whole comments with no text.
fn open_comment(rest: String, number number: Int) -> #(State, List(Block)) {
  case rest {
    ">" <> _ | "->" <> _ -> #(Reading, [
      Comment(text: "", line: number, last_line: number),
    ])
    _ -> read_comment_line(rest, number:, comment: OpenComment(number, []))
  }
}

fn read_comment_line(
  line: String,
  number number: Int,
  comment comment: OpenComment,
) -> #(State, List(Block)) {
  case split_once(line, "-->") {
    Ok(#(text, _after)) -> #(Reading, [
      create_comment(comment, last: text, last_line: number),
    ])
    Error(Nil) -> #(
      InComment(OpenComment(..comment, text: [line, ..comment.text])),
      [],
    )
  }
}

fn create_comment(
  comment: OpenComment,
  last last: String,
  last_line last_line: Int,
) -> Block {
  Comment(
    text: trim(join(reverse([last, ..comment.text]), "\n")),
    line: comment.line,
    last_line:,
  )
}

/// A heading has one to six `#`, and then a space, a tab or the end of the
/// line. Else the line is text, such as `#hashtag`.
fn read_heading(
  body: String,
  line line: String,
  number number: Int,
) -> #(State, List(Block)) {
  let level = count_signs(body, sign: "#", from: 0)
  let after = drop_start(body, level)
  case is_heading(level, after) {
    True -> #(Reading, [
      Heading(level:, text: get_heading_text(trim(after)), line: number),
    ])
    False -> read_text_line(line, number:)
  }
}

fn is_heading(level: Int, after: String) -> Bool {
  level <= 6 && is_heading_gap(after)
}

fn is_heading_gap(after: String) -> Bool {
  case after {
    "" | " " <> _ | "\t" <> _ -> True
    _ -> False
  }
}

/// A heading can end with `#` signs after a space, as in `## Install ##`.
/// They are not part of its text. In `## C#` the sign is part of it.
fn get_heading_text(text: String) -> String {
  let before = drop_end_signs(text)
  case is_gap_end(before) {
    True -> trim(before)
    False -> text
  }
}

fn is_gap_end(text: String) -> Bool {
  case last(text) {
    Error(Nil) | Ok(" ") | Ok("\t") -> True
    Ok(_) -> False
  }
}

fn drop_end_signs(text: String) -> String {
  case ends_with(text, "#") {
    True -> drop_end_signs(drop_end(text, 1))
    False -> text
  }
}

/// The line without the part from its first backtick to its last one.
fn drop_code(
  line: String,
  code_start code_start: Result(#(String, String), Nil),
) -> String {
  case code_start {
    Ok(#(before, after)) -> before <> get_after_code(after)
    Error(Nil) -> line
  }
}

fn get_after_code(after: String) -> String {
  case split(after, "`") |> reverse {
    [last_part, _, ..] -> last_part
    _ -> ""
  }
}

fn read_links(
  characters: List(String),
  open open: List(OpenLink),
  links links: List(Link),
) -> List(Link) {
  case characters {
    [] -> reverse(links)
    ["\\", next, ..rest] ->
      read_links(rest, open: add_link_text(open, ["\\", next]), links:)
    ["!", "[", ..rest] ->
      read_links(
        rest,
        open: [OpenLink(ImageKind, []), ..add_link_text(open, ["!", "["])],
        links:,
      )
    ["[", ..rest] ->
      read_links(
        rest,
        open: [OpenLink(TextKind, []), ..add_link_text(open, ["["])],
        links:,
      )
    ["]", "(", ..rest] -> close_link(rest, open:, links:)
    ["]", ..rest] ->
      read_links(rest, open: add_link_text(drop_first(open), ["]"]), links:)
    [character, ..rest] ->
      read_links(rest, open: add_link_text(open, [character]), links:)
  }
}

/// Each open link gets the characters, because the text of a link holds
/// the text of a link inside it.
fn add_link_text(
  open: List(OpenLink),
  characters: List(String),
) -> List(OpenLink) {
  map(open, add_characters(_, characters))
}

fn add_characters(link: OpenLink, characters: List(String)) -> OpenLink {
  OpenLink(..link, text: append(reverse(characters), link.text))
}

fn drop_first(open: List(OpenLink)) -> List(OpenLink) {
  case open {
    [_, ..rest] -> rest
    [] -> []
  }
}

/// A `](` ends the last open link when a `)` ends its target.
fn close_link(
  characters: List(String),
  open open: List(OpenLink),
  links links: List(Link),
) -> List(Link) {
  case open {
    [] -> read_links(characters, open: [], links:)
    [link, ..outer] ->
      close_open_link(
        link,
        outer:,
        characters:,
        target: read_target(characters, depth: 0, target: []),
        links:,
      )
  }
}

fn close_open_link(
  link: OpenLink,
  outer outer: List(OpenLink),
  characters characters: List(String),
  target target: Result(#(List(String), List(String)), Nil),
  links links: List(Link),
) -> List(Link) {
  case target {
    Ok(#(target, rest)) ->
      read_links(
        rest,
        open: add_link_text(outer, flatten([["]", "("], target, [")"]])),
        links: [create_link(link, target: join(target, "")), ..links],
      )
    Error(Nil) ->
      read_links(characters, open: add_link_text(outer, ["]", "("]), links:)
  }
}

/// The target ends at the `)` that closes its `(`, so a target can hold a
/// pair of brackets.
fn read_target(
  characters: List(String),
  depth depth: Int,
  target target: List(String),
) -> Result(#(List(String), List(String)), Nil) {
  case characters, depth {
    [], _ -> Error(Nil)
    [")", ..rest], 0 -> Ok(#(reverse(target), rest))
    [")", ..rest], _ ->
      read_target(rest, depth: depth - 1, target: [")", ..target])
    ["(", ..rest], _ ->
      read_target(rest, depth: depth + 1, target: ["(", ..target])
    [character, ..rest], _ ->
      read_target(rest, depth:, target: [character, ..target])
  }
}

fn create_link(link: OpenLink, target target: String) -> Link {
  let text = join(reverse(link.text), "")
  case link.kind {
    TextKind -> TextLink(text:, target: get_target(trim(target)))
    ImageKind -> ImageLink(text:, target: get_target(trim(target)))
  }
}

/// The target without its title, as in `(guide.md "The guide")`, and
/// without the angle brackets of `(<my guide.md>)`.
fn get_target(target: String) -> String {
  case target {
    "<" <> rest -> get_angle_target(split_once(rest, ">"), rest:)
    _ -> get_first_word(target)
  }
}

fn get_angle_target(
  parts: Result(#(String, String), Nil),
  rest rest: String,
) -> String {
  case parts {
    Ok(#(target, _title)) -> target
    Error(Nil) -> rest
  }
}
