//// Reads the blocks and the links of a Markdown text, with their lines, for
//// a rule that reads Markdown.
////
//// The reader follows the block rules of CommonMark: block quotes and list
//// items hold other blocks, with lazy lines of a paragraph. It knows
//// headings with `#` signs and underlined headings, thematic breaks, code
//// fences of backticks or tildes, indented code, the seven kinds of HTML
//// block, link reference definitions, tabs and Windows line ends. Text
//// inside a fence, indented code or an HTML block is not Markdown, so it
//// gives no heading and no link. The links of a paragraph can go over more
//// than one line, and code spans, HTML comments and HTML tags in it are
//// not links.

import gleam/dict.{type Dict, from_list, get}
import gleam/list.{
  append, drop, filter, filter_map, flat_map, length, map, reverse, take,
}
import gleam/string.{
  contains, drop_end, drop_start, ends_with, join, last, lowercase, pop_grapheme,
  repeat, replace, slice, split, split_once, starts_with, to_graphemes, trim,
  trim_end, trim_start,
}

/// One block of a Markdown text. Each block has its first line, counted
/// from 1, as `block.line`.
pub type Block {
  /// A heading: its line, its level, and its text as the file has it, with
  /// no `#` signs. An underlined heading has the level 1 for `===` and 2
  /// for `---`, and the line of its text. `in_container` is True for a
  /// heading inside a list item or a quote: it belongs to that item, so it
  /// does not start a section of the document.
  Heading(line: Int, level: Int, text: String, in_container: Bool)
  /// A code fence of three or more backticks or tildes: the first word
  /// after the opening fence, such as `gleam`, the code between the two
  /// fences, and the lines of the two fences. A fence with no end goes to
  /// the end of its quote, its list item or the text.
  Fence(line: Int, last_line: Int, language: String, code: String)
  /// An HTML block that is a comment: the text between `<!--` and `-->`,
  /// and its first and last line.
  Comment(line: Int, last_line: Int, text: String)
  /// A paragraph: its lines, joined with line breaks, with no indent and
  /// no marker of a quote or a list.
  Paragraph(line: Int, last_line: Int, text: String)
  /// A link reference definition, such as `[guide]: docs/guide.md`: its
  /// label in lower case, with single spaces, and its target.
  Definition(line: Int, label: String, target: String)
  /// A block that has no text for a rule: indented code, an HTML block
  /// that is not a comment, or a thematic break.
  OtherBlock(line: Int, last_line: Int)
}

/// One link of a Markdown text.
pub type Link {
  /// `[text](target)`, or a reference link such as `[text][label]`: the
  /// text between the brackets, and the target without its title.
  TextLink(text: String, target: String)
  /// `![text](target)`: an image, with its text and its source.
  ImageLink(text: String, target: String)
  /// An HTML link, such as `<a href="#install">`: the value of `href`.
  HtmlLink(target: String)
}

/// A block that a quote or a list item holds.
type Container {
  /// A block quote, with `>`.
  Quote
  /// A list item, whose lines start at this column.
  Item(indent: Int)
}

/// The block that the reader has open.
type Leaf {
  /// No block is open.
  NoLeaf
  /// A paragraph, with each line and its number, the last line first.
  InParagraph(lines: List(#(Int, String)))
  /// A code fence.
  InFence(fence: FenceStart)
  /// An HTML block.
  InHtml(html: HtmlStart)
  /// Indented code.
  InCode(code: CodeStart)
}

/// An open code fence.
type FenceStart {
  /// The sign and the size of the opening fence, its indent, its language,
  /// its line, and the code so far, the last line first.
  FenceStart(
    sign: String,
    size: Int,
    indent: Int,
    language: String,
    line: Int,
    code: List(String),
  )
}

/// An open HTML block.
type HtmlStart {
  /// Its first line, the text that ends it (empty for a blank line),
  /// whether it is a comment, and its lines so far, the last line first.
  HtmlStart(line: Int, end: String, comment: Bool, text: List(String))
}

/// Open indented code.
type CodeStart {
  /// Its first line, and its last line that is not blank.
  CodeStart(line: Int, last_line: Int)
}

/// The state of the reader of blocks.
type Reader {
  /// The open containers, the outer one first, the open block, and the
  /// blocks so far, the last block first.
  Reader(containers: List(Container), leaf: Leaf, blocks: List(Block))
}

/// What a line, with no marker of a container, starts.
type LineKind {
  /// A blank line.
  BlankLine
  /// A line with an indent of four or more.
  CodeLine
  /// A heading with `#` signs.
  HeadingLine(level: Int, text: String)
  /// The opening line of a code fence.
  FenceLine(sign: String, size: Int, indent: Int, language: String)
  /// The first line of an HTML block. `interrupts` is False for a block
  /// that cannot interrupt a paragraph.
  HtmlLine(end: String, comment: Bool, interrupts: Bool)
  /// A thematic break.
  BreakLine
  /// A line of `=` or `-` signs, which can underline a heading.
  UnderLine(level: Int)
  /// Any other line.
  TextOnly
}

/// The containers that a line continues, and the rest of the line.
type Matched {
  /// The number of open containers that the line continues, and its text
  /// after their markers.
  Matched(count: Int, rest: String)
}

/// One part of the text of a paragraph or a heading.
type Token {
  /// A sign that can be syntax: `[`, `]`, `(`, `)`, `!`, `*` or `_`.
  Mark(text: String, line: Int)
  /// Text that is no syntax, such as the code of a code span.
  Plain(text: String, line: Int)
  /// An HTML link, with the value of its `href`.
  Anchor(text: String, line: Int)
}

/// What an HTML tag of the text is.
type TagKind {
  /// An `<a>` tag with an `href`.
  AnchorTag(target: String)
  /// An address between `<` and `>`.
  AutoLink(url: String)
  /// Any other tag.
  OtherTag
  /// Text that is not a tag.
  NoTag
}

/// A link that is open.
type OpenLink {
  /// The kind of the link, its text so far, the last part first, and its
  /// line.
  OpenLink(kind: LinkKind, text: List(String), line: Int)
}

/// The kind of an open link.
type LinkKind {
  /// A link to a target.
  TextKind
  /// An image.
  ImageKind
}

/// The links that the reader found, and the definitions that it knows.
type Found {
  /// The links, the last first, each with its line in the text, and the
  /// targets of the definitions by their labels.
  Found(links: List(#(Link, Int)), references: Dict(String, String))
}

/// The tags whose blocks end at their closing tag.
const raw_tags = ["pre", "script", "style", "textarea"]

/// The tags whose blocks end at a blank line, and that can interrupt a
/// paragraph.
const block_tags = [
  "address", "article", "aside", "base", "basefont", "blockquote", "body",
  "caption", "center", "col", "colgroup", "dd", "details", "dialog", "dir",
  "div", "dl", "dt", "fieldset", "figcaption", "figure", "footer", "form",
  "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header",
  "hr", "html", "iframe", "legend", "li", "link", "main", "menu", "menuitem",
  "nav", "noframes", "ol", "optgroup", "option", "p", "param", "search",
  "section", "summary", "table", "tbody", "td", "tfoot", "th", "thead", "title",
  "tr", "track", "ul",
]

/// Reads the blocks of a Markdown text.
///
/// Returns the blocks in the order of the text. A heading, a fence and a
/// comment inside a fence, indented code or an HTML block are no blocks of
/// their own. A fence inside a quote or a list item is a `Fence`.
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
  let lines =
    text
    |> split("\n")
    |> map(trim_carriage_return)
    |> map(set_tab_spaces)
  let reader =
    parse_lines(lines, number: 1, reader: Reader([], leaf: NoLeaf, blocks: []))
  reverse(add_leaf_block(
    reader.leaf,
    last_line: length(lines),
    blocks: reader.blocks,
  ))
}

/// Reads the inline links of a text, such as the text of a `Paragraph` or
/// a `Heading`. A reference link needs its definition, so this reads only
/// links with their target in them: use `get_block_links` for a whole text.
///
/// Returns each link, image and HTML link, in order, also an image inside a
/// link. A link in a code span or in an HTML comment is no link.
///
/// ### Read the targets of a line <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/markdown_links.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/markdown.{
///   type Link, HtmlLink, ImageLink, TextLink, parse_links,
/// }
/// import gleam/list.{map}
///
/// /// The target of each link and image of a line of a README:
/// /// `["logo.png", "docs/guides/start.md", "#install"]`.
/// pub fn get_example_targets() -> List(String) {
///   "![Shop](logo.png) Read [the first guide](docs/guides/start.md \"Start\"), then <a href=\"#install\">install it</a>."
///   |> parse_links
///   |> map(get_link_target)
/// }
///
/// fn get_link_target(link: Link) -> String {
///   case link {
///     TextLink(target:, ..) -> target
///     ImageLink(target:, ..) -> target
///     HtmlLink(target:) -> target
///   }
/// }
/// ```
pub fn parse_links(text: String) -> List(Link) {
  find_text_links(text, references: dict.new())
  |> map(get_pair_link)
}

/// Reads the links of the headings and paragraphs of the blocks, with the
/// definitions of the blocks for the reference links.
///
/// Returns each link with its line, in order. A reference link with no
/// definition is no link.
///
/// ### Read the links of a guide <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/markdown_block_links.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/markdown.{
///   type Link, HtmlLink, ImageLink, TextLink, get_block_links, parse_markdown,
/// }
/// import gleam/list.{map}
///
/// /// Each target of a guide, with its line: a link over two lines, and a
/// /// reference link with its definition.
/// /// `[#(#install, 3), #(docs/start.md, 5)]`.
/// pub fn get_guide_targets() -> List(#(String, Int)) {
///   "# Shop\n\nSee [how to\ninstall](#install).\n\n> Read [the guide][start].\n\n[start]: docs/start.md\n"
///   |> parse_markdown
///   |> get_block_links
///   |> map(get_placed_target)
/// }
///
/// fn get_placed_target(placed: #(Link, Int)) -> #(String, Int) {
///   #(get_link_target(placed.0), placed.1)
/// }
///
/// fn get_link_target(link: Link) -> String {
///   case link {
///     TextLink(target:, ..) -> target
///     ImageLink(target:, ..) -> target
///     HtmlLink(target:) -> target
///   }
/// }
/// ```
pub fn get_block_links(blocks: List(Block)) -> List(#(Link, Int)) {
  let references =
    blocks
    |> filter_map(get_reference)
    |> reverse
    |> from_list
  flat_map(blocks, get_links_of_block(_, references))
}

/// Gets the text of a heading or a paragraph as a reader sees it: with no
/// HTML tag, image, link target, emphasis sign, backtick or escape, and
/// with single spaces.
///
/// Returns the text, such as `License` for
/// `License <a href="x"><img src="y"></a>`.
///
/// ### Read the name of a heading <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/markdown_plain_text.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/markdown.{get_plain_text}
///
/// /// The text of a heading with a badge, as a reader sees it: `Install shop`.
/// pub fn get_heading_name() -> String {
///   get_plain_text(
///     "**Install** `shop` <a href=\"https://hex.pm\"><img alt=\"Hex\" src=\"badge.svg\"></a>",
///   )
/// }
/// ```
pub fn get_plain_text(text: String) -> String {
  text
  |> to_graphemes
  |> tokenize(line: 0, tokens: [])
  |> parse_plain_text(previous: " ", kept: [])
  |> deserialize_entities
  |> get_words
  |> join(" ")
}

fn trim_carriage_return(line: String) -> String {
  case ends_with(line, "\r") {
    True -> drop_end(line, 1)
    False -> line
  }
}

/// Each tab before the first text of the line, after the markers of quotes,
/// as spaces to the next column that is a multiple of four.
fn set_tab_spaces(line: String) -> String {
  set_lead_spaces(to_graphemes(line), column: 0, done: [])
}

fn set_lead_spaces(
  characters: List(String),
  column column: Int,
  done done: List(String),
) -> String {
  case characters {
    ["\t", ..rest] ->
      set_lead_spaces(rest, column: get_tab_stop(column), done: [
        repeat(" ", get_tab_stop(column) - column),
        ..done
      ])
    [" " as sign, ..rest] | [">" as sign, ..rest] ->
      set_lead_spaces(rest, column: column + 1, done: [sign, ..done])
    _ -> join(reverse(done), "") <> join(characters, "")
  }
}

fn get_tab_stop(column: Int) -> Int {
  column + 4 - column % 4
}

fn parse_lines(
  lines: List(String),
  number number: Int,
  reader reader: Reader,
) -> Reader {
  case lines {
    [] -> reader
    [line, ..rest] ->
      parse_lines(
        rest,
        number: number + 1,
        reader: parse_line(reader, line, number:),
      )
  }
}

fn parse_line(reader: Reader, line: String, number number: Int) -> Reader {
  route_line(
    reader,
    match_containers(reader.containers, text: line, count: 0),
    number:,
  )
}

/// A fence or an HTML block of the containers that the line continues
/// reads the line. Else the line can open containers.
fn route_line(reader: Reader, matched: Matched, number number: Int) -> Reader {
  case matched.count == length(reader.containers), reader.leaf {
    True, InFence(fence) ->
      parse_fence_line(reader, fence, text: matched.rest, number:)
    True, InHtml(html) ->
      parse_html_line(reader, html, text: matched.rest, number:)
    all, _ -> add_new_containers(reader, matched:, all:, number:)
  }
}

fn match_containers(
  containers: List(Container),
  text text: String,
  count count: Int,
) -> Matched {
  case containers {
    [] -> Matched(count:, rest: text)
    [container, ..rest] ->
      match_next(match_container(container, text), rest:, text:, count:)
  }
}

fn match_next(
  inner: Result(String, Nil),
  rest rest: List(Container),
  text text: String,
  count count: Int,
) -> Matched {
  case inner {
    Ok(inner_text) -> match_containers(rest, text: inner_text, count: count + 1)
    Error(Nil) -> Matched(count:, rest: text)
  }
}

fn match_container(container: Container, text: String) -> Result(String, Nil) {
  case container {
    Quote -> match_quote(text)
    Item(indent:) -> match_item(text, indent:)
  }
}

fn match_quote(text: String) -> Result(String, Nil) {
  let indent = get_indent(text)
  case indent <= 3, drop_start(text, indent) {
    True, ">" <> rest -> Ok(trim_one_space(rest))
    _, _ -> Error(Nil)
  }
}

fn match_item(text: String, indent indent: Int) -> Result(String, Nil) {
  case is_blank(text), get_indent(text) >= indent {
    True, _ -> Ok("")
    False, True -> Ok(drop_start(text, indent))
    False, False -> Error(Nil)
  }
}

/// Opens the containers that the line starts. A line that continues a
/// paragraph of a container that it does not continue is a lazy line.
fn add_new_containers(
  reader: Reader,
  matched matched: Matched,
  all all: Bool,
  number number: Int,
) -> Reader {
  let opened =
    find_new_containers(
      matched.rest,
      paragraph: is_paragraph(reader.leaf),
      new: [],
    )
  case reader.leaf, is_lazy(all:, opened:) {
    InParagraph(lines), True ->
      add_paragraph_line(reader, lines, text: opened.1, number:)
    _, _ ->
      set_containers(reader, keep: matched.count, opened: opened.0, number:)
      |> add_line(classify(opened.1), text: opened.1, number:)
  }
}

fn is_paragraph(leaf: Leaf) -> Bool {
  case leaf {
    InParagraph(_) -> True
    _ -> False
  }
}

/// A line that opens no container and that a paragraph could take, after
/// a line that did not match all the containers.
fn is_lazy(all all: Bool, opened opened: #(List(Container), String)) -> Bool {
  case all, opened {
    False, #([], text) -> is_continuation_text(classify(text))
    _, _ -> False
  }
}

/// A line that continues a paragraph: it starts no other block.
fn is_continuation_text(kind: LineKind) -> Bool {
  case kind {
    TextOnly | CodeLine | UnderLine(1) -> True
    HtmlLine(interrupts: False, ..) -> True
    _ -> False
  }
}

fn find_new_containers(
  text: String,
  paragraph paragraph: Bool,
  new new: List(Container),
) -> #(List(Container), String) {
  case find_container_start(text, paragraph: is_interrupt(paragraph, new)) {
    Ok(#(container, rest)) ->
      find_new_containers(rest, paragraph:, new: [container, ..new])
    Error(Nil) -> #(reverse(new), text)
  }
}

/// A container that the line opens first interrupts the open paragraph.
fn is_interrupt(paragraph: Bool, new: List(Container)) -> Bool {
  paragraph && new == []
}

fn find_container_start(
  text: String,
  paragraph paragraph: Bool,
) -> Result(#(Container, String), Nil) {
  find_indented_start(text, indent: get_indent(text), paragraph:)
}

fn find_indented_start(
  text: String,
  indent indent: Int,
  paragraph paragraph: Bool,
) -> Result(#(Container, String), Nil) {
  case indent > 3, drop_start(text, indent) {
    True, _ -> Error(Nil)
    False, ">" <> rest -> Ok(#(Quote, trim_one_space(rest)))
    False, body -> find_item_start(body, indent:, paragraph:)
  }
}

/// A list item: a bullet `-`, `+` or `*`, or one to nine digits with `.`
/// or `)`, then a space or the end of the line. A thematic break is no
/// item. An item that interrupts a paragraph has text, and an ordered one
/// starts with 1.
fn find_item_start(
  body: String,
  indent indent: Int,
  paragraph paragraph: Bool,
) -> Result(#(Container, String), Nil) {
  case is_thematic_break(body), get_marker(body) {
    False, Ok(#(marker, first)) ->
      create_item(
        drop_start(body, string.length(marker)),
        width: indent + string.length(marker),
        paragraph:,
        first:,
      )
    _, _ -> Error(Nil)
  }
}

fn is_item_allowed(paragraph: Bool, first: Bool) -> Bool {
  !paragraph || first
}

fn get_marker(body: String) -> Result(#(String, Bool), Nil) {
  case body {
    "-" <> _ -> Ok(#("-", True))
    "+" <> _ -> Ok(#("+", True))
    "*" <> _ -> Ok(#("*", True))
    _ -> get_ordered_marker(body, digits: [])
  }
}

fn get_ordered_marker(
  body: String,
  digits digits: List(String),
) -> Result(#(String, Bool), Nil) {
  case pop_grapheme(body) {
    Ok(#(sign, rest)) -> parse_marker_sign(sign, rest:, digits:)
    Error(Nil) -> Error(Nil)
  }
}

fn parse_marker_sign(
  sign: String,
  rest rest: String,
  digits digits: List(String),
) -> Result(#(String, Bool), Nil) {
  case sign, digits {
    "." as end, [_, ..] | ")" as end, [_, ..] ->
      create_ordered_marker(digits, end:)
    _, _ -> parse_marker_digit(sign, rest:, digits:)
  }
}

fn parse_marker_digit(
  sign: String,
  rest rest: String,
  digits digits: List(String),
) -> Result(#(String, Bool), Nil) {
  case contains("0123456789", sign), length(digits) < 9 {
    True, True -> get_ordered_marker(rest, digits: [sign, ..digits])
    _, _ -> Error(Nil)
  }
}

fn create_ordered_marker(
  digits: List(String),
  end end: String,
) -> Result(#(String, Bool), Nil) {
  let number = join(reverse(digits), "")
  Ok(#(number <> end, number == "1"))
}

/// The item after its marker: one to four spaces before its text, or
/// one space before indented code, or no text.
fn create_item(
  after: String,
  width width: Int,
  paragraph paragraph: Bool,
  first first: Bool,
) -> Result(#(Container, String), Nil) {
  case is_blank(after), get_indent(after) {
    True, _ -> create_empty_item(width:, paragraph:)
    False, 0 -> Error(Nil)
    False, spaces ->
      create_text_item(
        after,
        width:,
        spaces:,
        allowed: is_item_allowed(paragraph, first),
      )
  }
}

/// An item with no text cannot interrupt a paragraph.
fn create_empty_item(
  width width: Int,
  paragraph paragraph: Bool,
) -> Result(#(Container, String), Nil) {
  case paragraph {
    True -> Error(Nil)
    False -> Ok(#(Item(indent: width + 1), ""))
  }
}

fn create_text_item(
  after: String,
  width width: Int,
  spaces spaces: Int,
  allowed allowed: Bool,
) -> Result(#(Container, String), Nil) {
  case allowed {
    True -> create_item_text(after, width:, spaces:)
    False -> Error(Nil)
  }
}

fn create_item_text(
  after: String,
  width width: Int,
  spaces spaces: Int,
) -> Result(#(Container, String), Nil) {
  case spaces > 4 {
    True -> Ok(#(Item(indent: width + 1), drop_start(after, 1)))
    False -> Ok(#(Item(indent: width + spaces), drop_start(after, spaces)))
  }
}

/// Keeps the containers that the line continues, and adds the new ones.
/// When a container ends or starts, the open block ends.
fn set_containers(
  reader: Reader,
  keep keep: Int,
  opened opened: List(Container),
  number number: Int,
) -> Reader {
  case is_kept(reader, keep:, opened:) {
    True -> reader
    False ->
      Reader(
        containers: append(take(reader.containers, keep), opened),
        leaf: NoLeaf,
        blocks: add_leaf_block(
          reader.leaf,
          last_line: number - 1,
          blocks: reader.blocks,
        ),
      )
  }
}

fn is_kept(
  reader: Reader,
  keep keep: Int,
  opened opened: List(Container),
) -> Bool {
  keep == length(reader.containers) && opened == []
}

fn classify(text: String) -> LineKind {
  parse_indented_kind(text, indent: get_indent(text))
}

fn parse_indented_kind(text: String, indent indent: Int) -> LineKind {
  case is_blank(text), indent >= 4 {
    True, _ -> BlankLine
    False, True -> CodeLine
    False, False -> parse_body_kind(drop_start(text, indent), indent:)
  }
}

fn parse_body_kind(body: String, indent indent: Int) -> LineKind {
  case body {
    "#" <> _ -> parse_heading_kind(body)
    "```" <> _ -> parse_fence_kind(body, sign: "`", indent:)
    "~~~" <> _ -> parse_fence_kind(body, sign: "~", indent:)
    "<" <> _ -> parse_html_kind(drop_start(body, 1))
    "=" <> _ | "-" <> _ | "*" <> _ | "_" <> _ -> parse_rule_line_kind(body)
    _ -> TextOnly
  }
}

fn parse_heading_kind(body: String) -> LineKind {
  let level = count_signs(body, sign: "#", from: 0)
  let after = drop_start(body, level)
  case is_heading(level, after) {
    True -> HeadingLine(level:, text: get_heading_text(trim(after)))
    False -> TextOnly
  }
}

fn parse_fence_kind(
  body: String,
  sign sign: String,
  indent indent: Int,
) -> LineKind {
  let size = count_signs(body, sign:, from: 0)
  let info = trim(drop_start(body, size))
  case is_code_in_line(sign, info) {
    True -> TextOnly
    False -> FenceLine(sign:, size:, indent:, language: get_first_word(info))
  }
}

fn parse_rule_line_kind(body: String) -> LineKind {
  case is_line_of(body, sign: "="), is_line_of(body, sign: "-") {
    True, _ -> UnderLine(1)
    _, True -> UnderLine(2)
    False, False -> parse_break_kind(body)
  }
}

fn parse_break_kind(body: String) -> LineKind {
  case is_thematic_break(body) {
    True -> BreakLine
    False -> TextOnly
  }
}

/// A line of one sign only, with spaces after it.
fn is_line_of(body: String, sign sign: String) -> Bool {
  let signs = trim_end(body)
  signs != "" && replace(signs, sign, "") == ""
}

/// Three or more `-`, `*` or `_` of one kind, with spaces between them.
fn is_thematic_break(body: String) -> Bool {
  let signs = replace(replace(trim_end(body), " ", ""), "\t", "")
  string.length(signs) >= 3 && is_one_sign(signs)
}

fn is_one_sign(signs: String) -> Bool {
  case signs {
    "-" <> _ -> replace(signs, "-", "") == ""
    "*" <> _ -> replace(signs, "*", "") == ""
    "_" <> _ -> replace(signs, "_", "") == ""
    _ -> False
  }
}

/// The start of an HTML block, as CommonMark has the seven kinds.
fn parse_html_kind(body: String) -> LineKind {
  case get_html_start(lowercase(body), body: "<" <> body) {
    Ok(kind) -> kind
    Error(Nil) -> TextOnly
  }
}

fn get_html_start(lower: String, body body: String) -> Result(LineKind, Nil) {
  case lower {
    "!--" <> _ -> Ok(HtmlLine(end: "-->", comment: True, interrupts: True))
    "?" <> _ -> Ok(HtmlLine(end: "?>", comment: False, interrupts: True))
    "![cdata[" <> _ ->
      Ok(HtmlLine(end: "]]>", comment: False, interrupts: True))
    "!" <> rest -> get_declaration_start(rest)
    "/" <> rest -> get_tag_start(rest, closing: True, body:)
    rest -> get_tag_start(rest, closing: False, body:)
  }
}

fn get_declaration_start(rest: String) -> Result(LineKind, Nil) {
  case is_letter(get_first_grapheme(rest)) {
    True -> Ok(HtmlLine(end: ">", comment: False, interrupts: True))
    False -> Error(Nil)
  }
}

fn get_tag_start(
  rest: String,
  closing closing: Bool,
  body body: String,
) -> Result(LineKind, Nil) {
  get_name_start(get_tag_name(rest), rest:, closing:, body:)
}

fn get_name_start(
  name: String,
  rest rest: String,
  closing closing: Bool,
  body body: String,
) -> Result(LineKind, Nil) {
  case name, is_tag_end(drop_start(rest, string.length(name))) {
    "", _ -> Error(Nil)
    _, True -> get_named_start(name, closing:, body:)
    _, False -> Error(Nil)
  }
}

fn get_named_start(
  name: String,
  closing closing: Bool,
  body body: String,
) -> Result(LineKind, Nil) {
  case list.contains(raw_tags, name), list.contains(block_tags, name) {
    True, _ -> get_raw_start(name, closing:, body:)
    _, True -> Ok(HtmlLine(end: "", comment: False, interrupts: True))
    False, False -> get_complete_tag_start(body)
  }
}

fn get_raw_start(
  name: String,
  closing closing: Bool,
  body body: String,
) -> Result(LineKind, Nil) {
  case closing {
    True -> get_complete_tag_start(body)
    False ->
      Ok(HtmlLine(end: "</" <> name <> ">", comment: False, interrupts: True))
  }
}

/// A line with one whole open or closing tag and nothing after it. Such a
/// block cannot interrupt a paragraph.
fn get_complete_tag_start(body: String) -> Result(LineKind, Nil) {
  case parse_tag(drop(to_graphemes(trim_end(body)), 1), seen: [], quote: "") {
    Ok(#(_tag, [])) -> Ok(HtmlLine(end: "", comment: False, interrupts: False))
    Ok(#(_tag, [_, ..])) | Error(Nil) -> Error(Nil)
  }
}

fn is_tag_end(after: String) -> Bool {
  case after {
    "" | " " <> _ | "\t" <> _ | ">" <> _ | "/>" <> _ -> True
    _ -> False
  }
}

fn get_tag_name(rest: String) -> String {
  case is_letter(get_first_grapheme(rest)) {
    True -> find_leading_name(to_graphemes(rest), taken: [])
    False -> ""
  }
}

fn find_leading_name(
  characters: List(String),
  taken taken: List(String),
) -> String {
  case characters {
    [character, ..rest] -> add_name_character(character, rest:, taken:)
    [] -> join(reverse(taken), "")
  }
}

fn add_name_character(
  character: String,
  rest rest: List(String),
  taken taken: List(String),
) -> String {
  case is_name_character(character) {
    True -> find_leading_name(rest, taken: [character, ..taken])
    False -> join(reverse(taken), "")
  }
}

fn is_name_character(character: String) -> Bool {
  is_letter(character) || contains("0123456789-", character)
}

fn is_letter(character: String) -> Bool {
  character != ""
  && contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", character)
}

fn get_first_grapheme(text: String) -> String {
  case pop_grapheme(text) {
    Ok(#(first, _rest)) -> first
    Error(Nil) -> ""
  }
}

fn add_line(
  reader: Reader,
  kind: LineKind,
  text text: String,
  number number: Int,
) -> Reader {
  case kind, reader.leaf {
    BlankLine, InParagraph(_) -> parse_leaf_end(reader, number:)
    BlankLine, _ -> reader
    CodeLine, InCode(code) ->
      set_leaf(reader, InCode(CodeStart(..code, last_line: number)))
    CodeLine, InParagraph(lines) | TextOnly, InParagraph(lines) ->
      add_paragraph_line(reader, lines, text:, number:)
    HtmlLine(interrupts: False, ..), InParagraph(lines) ->
      add_paragraph_line(reader, lines, text:, number:)
    UnderLine(level), InParagraph(lines) ->
      create_underlined(reader, lines, level:)
    _, _ ->
      parse_leaf_start(parse_leaf_end(reader, number:), kind, text:, number:)
  }
}

fn parse_leaf_start(
  reader: Reader,
  kind: LineKind,
  text text: String,
  number number: Int,
) -> Reader {
  case kind {
    BlankLine -> reader
    CodeLine ->
      set_leaf(reader, InCode(CodeStart(line: number, last_line: number)))
    HeadingLine(level:, text: title) ->
      add_block(
        reader,
        Heading(
          line: number,
          level:,
          text: title,
          in_container: reader.containers != [],
        ),
      )
    FenceLine(sign:, size:, indent:, language:) ->
      set_leaf(
        reader,
        InFence(
          FenceStart(sign:, size:, indent:, language:, line: number, code: []),
        ),
      )
    HtmlLine(end:, comment:, ..) ->
      parse_html_line(
        reader,
        HtmlStart(line: number, end:, comment:, text: []),
        text:,
        number:,
      )
    BreakLine | UnderLine(2) ->
      add_block(reader, OtherBlock(line: number, last_line: number))
    UnderLine(_) | TextOnly ->
      set_leaf(reader, InParagraph([#(number, trim_start(text))]))
  }
}

fn set_leaf(reader: Reader, leaf: Leaf) -> Reader {
  Reader(..reader, leaf:)
}

fn add_block(reader: Reader, block: Block) -> Reader {
  Reader(..reader, leaf: NoLeaf, blocks: [block, ..reader.blocks])
}

fn parse_leaf_end(reader: Reader, number number: Int) -> Reader {
  Reader(
    ..reader,
    leaf: NoLeaf,
    blocks: add_leaf_block(
      reader.leaf,
      last_line: number - 1,
      blocks: reader.blocks,
    ),
  )
}

fn add_paragraph_line(
  reader: Reader,
  lines: List(#(Int, String)),
  text text: String,
  number number: Int,
) -> Reader {
  set_leaf(reader, InParagraph([#(number, trim_start(text)), ..lines]))
}

/// A paragraph with a line of `=` or `-` under it is a heading.
fn create_underlined(
  reader: Reader,
  lines: List(#(Int, String)),
  level level: Int,
) -> Reader {
  let ordered = reverse(lines)
  add_block(
    reader,
    Heading(
      line: get_first_number(ordered),
      level:,
      text: trim(join(map(ordered, get_line_text), " ")),
      in_container: reader.containers != [],
    ),
  )
}

fn get_first_number(lines: List(#(Int, String))) -> Int {
  case lines {
    [#(number, _text), ..] -> number
    [] -> 0
  }
}

fn get_line_text(line: #(Int, String)) -> String {
  line.1
}

fn parse_fence_line(
  reader: Reader,
  fence: FenceStart,
  text text: String,
  number number: Int,
) -> Reader {
  case is_fence_end(text, fence:) {
    True -> add_block(reader, create_fence(fence, last_line: number))
    False ->
      set_leaf(
        reader,
        InFence(
          FenceStart(..fence, code: [
            trim_indent(text, up_to: fence.indent),
            ..fence.code
          ]),
        ),
      )
  }
}

fn is_fence_end(text: String, fence fence: FenceStart) -> Bool {
  let indent = get_indent(text)
  let body = drop_start(text, indent)
  let size = count_signs(body, sign: fence.sign, from: 0)
  indent <= 3 && is_fence_close(body, size:, fence:)
}

fn is_fence_close(
  body: String,
  size size: Int,
  fence fence: FenceStart,
) -> Bool {
  size >= fence.size && trim(drop_start(body, size)) == ""
}

fn parse_html_line(
  reader: Reader,
  html: HtmlStart,
  text text: String,
  number number: Int,
) -> Reader {
  case html.end, is_blank(text) {
    "", True -> parse_leaf_end(set_leaf(reader, InHtml(html)), number:)
    "", False ->
      set_leaf(reader, InHtml(HtmlStart(..html, text: [text, ..html.text])))
    end, _ ->
      parse_html_end(
        reader,
        HtmlStart(..html, text: [text, ..html.text]),
        ended: contains(lowercase(text), end),
        number:,
      )
  }
}

fn parse_html_end(
  reader: Reader,
  html: HtmlStart,
  ended ended: Bool,
  number number: Int,
) -> Reader {
  case ended {
    True -> add_block(reader, create_html(html, last_line: number))
    False -> set_leaf(reader, InHtml(html))
  }
}

fn add_leaf_block(
  leaf: Leaf,
  last_line last_line: Int,
  blocks blocks: List(Block),
) -> List(Block) {
  case leaf {
    NoLeaf -> blocks
    InParagraph(lines) -> add_paragraph_blocks(reverse(lines), blocks)
    InFence(fence) -> [create_fence(fence, last_line:), ..blocks]
    InHtml(html) -> [create_html(html, last_line:), ..blocks]
    InCode(code) -> [
      OtherBlock(line: code.line, last_line: code.last_line),
      ..blocks
    ]
  }
}

fn create_fence(fence: FenceStart, last_line last_line: Int) -> Block {
  Fence(
    language: fence.language,
    code: join(reverse(fence.code), "\n"),
    line: fence.line,
    last_line:,
  )
}

fn create_html(html: HtmlStart, last_line last_line: Int) -> Block {
  case html.comment {
    True ->
      Comment(
        line: html.line,
        last_line:,
        text: get_comment_text(join(reverse(html.text), "\n")),
      )
    False -> OtherBlock(line: html.line, last_line:)
  }
}

/// The text between `<!--` and `-->`. `<!-->` and `<!--->` are empty.
/// The block starts with `<!--`, after at most three spaces.
fn get_comment_text(block: String) -> String {
  case drop_start(trim_start(block), 4) {
    ">" <> _ | "->" <> _ -> ""
    after -> trim(get_before(after, "-->"))
  }
}

/// The definitions at the start of a paragraph, then the paragraph.
fn add_paragraph_blocks(
  lines: List(#(Int, String)),
  blocks: List(Block),
) -> List(Block) {
  let #(definitions, rest) = split_definitions(lines, found: [])
  add_paragraph(rest, append(definitions, blocks))
}

fn split_definitions(
  lines: List(#(Int, String)),
  found found: List(Block),
) -> #(List(Block), List(#(Int, String))) {
  case lines {
    [#(number, text), ..rest] ->
      split_next_definition(
        parse_definition(text),
        number:,
        rest:,
        lines:,
        found:,
      )
    [] -> #(found, [])
  }
}

fn split_next_definition(
  parsed: Result(#(String, String), Nil),
  number number: Int,
  rest rest: List(#(Int, String)),
  lines lines: List(#(Int, String)),
  found found: List(Block),
) -> #(List(Block), List(#(Int, String))) {
  case parsed {
    Ok(#(label, target)) ->
      split_definitions(rest, found: [
        Definition(line: number, label:, target:),
        ..found
      ])
    Error(Nil) -> #(found, lines)
  }
}

fn add_paragraph(
  lines: List(#(Int, String)),
  blocks: List(Block),
) -> List(Block) {
  case lines, list.last(lines) {
    [#(line, _text), ..], Ok(#(last_line, _last)) -> [
      Paragraph(line:, last_line:, text: join(map(lines, get_line_text), "\n")),
      ..blocks
    ]
    _, _ -> blocks
  }
}

/// `[label]: target`, with an optional title, on one line.
fn parse_definition(text: String) -> Result(#(String, String), Nil) {
  case text {
    "[" <> rest -> parse_definition_label(split_once(rest, "]:"))
    _ -> Error(Nil)
  }
}

fn parse_definition_label(
  parts: Result(#(String, String), Nil),
) -> Result(#(String, String), Nil) {
  case parts {
    Ok(#(label, after)) -> create_definition(label, trim(after))
    Error(Nil) -> Error(Nil)
  }
}

fn create_definition(
  label: String,
  after: String,
) -> Result(#(String, String), Nil) {
  case is_label(label), split_destination(after) {
    True, #(target, title) -> create_target(label, target:, title:)
    False, _ -> Error(Nil)
  }
}

fn create_target(
  label: String,
  target target: String,
  title title: String,
) -> Result(#(String, String), Nil) {
  case target, is_title(title) {
    "", _ -> Error(Nil)
    _, True -> Ok(#(format_label_key(label), target))
    _, False -> Error(Nil)
  }
}

fn is_label(label: String) -> Bool {
  case trim(label), contains(label, "["), contains(label, "]") {
    "", _, _ -> False
    _, False, False -> True
    _, _, _ -> False
  }
}

/// The target, and the text after it.
fn split_destination(after: String) -> #(String, String) {
  case after {
    "<" <> rest -> split_angle_destination(split_once(rest, ">"))
    _ -> split_word(replace(after, "\t", " "))
  }
}

fn split_angle_destination(
  parts: Result(#(String, String), Nil),
) -> #(String, String) {
  case parts {
    Ok(#(target, title)) -> #(target, trim(title))
    Error(Nil) -> #("", "")
  }
}

fn split_word(text: String) -> #(String, String) {
  case split_once(text, " ") {
    Ok(#(word, rest)) -> #(word, trim(rest))
    Error(Nil) -> #(text, "")
  }
}

fn is_title(title: String) -> Bool {
  case title {
    "" | "\"" <> _ | "'" <> _ | "(" <> _ -> True
    _ -> False
  }
}

/// A label in lower case, with single spaces.
fn format_label_key(label: String) -> String {
  lowercase(join(get_words(label), " "))
}

fn get_words(text: String) -> List(String) {
  text
  |> replace("\n", " ")
  |> replace("\t", " ")
  |> split(" ")
  |> filter(is_word)
}

fn is_word(word: String) -> Bool {
  word != ""
}

fn get_indent(line: String) -> Int {
  count_signs(line, sign: " ", from: 0)
}

fn is_blank(text: String) -> Bool {
  trim(text) == ""
}

fn trim_one_space(text: String) -> String {
  case text {
    " " <> rest -> rest
    _ -> text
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

fn trim_indent(line: String, up_to up_to: Int) -> String {
  case up_to > 0, line {
    True, " " <> rest -> trim_indent(rest, up_to: up_to - 1)
    _, _ -> line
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

fn get_heading_text(text: String) -> String {
  let before = trim_end_signs(text)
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

fn trim_end_signs(text: String) -> String {
  case ends_with(text, "#") {
    True -> trim_end_signs(drop_end(text, 1))
    False -> text
  }
}

fn get_reference(block: Block) -> Result(#(String, String), Nil) {
  case block {
    Definition(label:, target:, ..) -> Ok(#(label, target))
    _ -> Error(Nil)
  }
}

fn get_links_of_block(
  block: Block,
  references: Dict(String, String),
) -> List(#(Link, Int)) {
  case block {
    Heading(text:, line:, ..) | Paragraph(text:, line:, ..) ->
      map(find_text_links(text, references:), add_line_number(_, line))
    _ -> []
  }
}

fn add_line_number(link: #(Link, Int), line: Int) -> #(Link, Int) {
  #(link.0, link.1 + line)
}

fn get_pair_link(link: #(Link, Int)) -> Link {
  link.0
}

/// Each link of a text, with its line in the text, counted from 0.
fn find_text_links(
  text: String,
  references references: Dict(String, String),
) -> List(#(Link, Int)) {
  text
  |> to_graphemes
  |> tokenize(line: 0, tokens: [])
  |> parse_link_tokens(open: [], found: Found(links: [], references:))
}

fn tokenize(
  characters: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case characters {
    [] -> reverse(tokens)
    ["\\", next, ..rest] -> parse_escape(next, rest:, line:, tokens:)
    ["`", ..] -> parse_code_span(characters, line:, tokens:)
    ["<", ..rest] -> parse_html_token(rest, line:, tokens:)
    ["\n", ..rest] ->
      tokenize(rest, line: line + 1, tokens: [Plain("\n", line), ..tokens])
    [character, ..rest] ->
      tokenize(rest, line:, tokens: [create_token(character, line), ..tokens])
  }
}

fn create_token(character: String, line: Int) -> Token {
  case character {
    "[" | "]" | "(" | ")" | "!" | "*" | "_" -> Mark(character, line)
    _ -> Plain(character, line)
  }
}

/// A backslash before a sign makes the sign plain text.
fn parse_escape(
  next: String,
  rest rest: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case contains("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", next) {
    True -> tokenize(rest, line:, tokens: [Plain(next, line), ..tokens])
    False ->
      tokenize([next, ..rest], line:, tokens: [Plain("\\", line), ..tokens])
  }
}

/// A code span: backticks, its code, and the same number of backticks.
/// With no end, the backticks are plain text.
fn parse_code_span(
  characters: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  let size = count_ticks(characters, from: 0)
  let after = drop(characters, size)
  case find_code_end(after, size:, code: []) {
    Ok(#(code, rest)) ->
      tokenize(rest, line: line + count_breaks(code), tokens: [
        Plain(replace(join(code, ""), "\n", " "), line),
        ..tokens
      ])
    Error(Nil) ->
      tokenize(after, line:, tokens: [Plain(repeat("`", size), line), ..tokens])
  }
}

fn count_ticks(characters: List(String), from from: Int) -> Int {
  case characters {
    ["`", ..rest] -> count_ticks(rest, from: from + 1)
    _ -> from
  }
}

fn count_breaks(characters: List(String)) -> Int {
  length(filter(characters, is_break))
}

fn is_break(character: String) -> Bool {
  character == "\n"
}

fn find_code_end(
  characters: List(String),
  size size: Int,
  code code: List(String),
) -> Result(#(List(String), List(String)), Nil) {
  case characters {
    [] -> Error(Nil)
    ["`", ..] ->
      match_code_end(
        characters,
        size:,
        code:,
        run: count_ticks(characters, from: 0),
      )
    [character, ..rest] -> find_code_end(rest, size:, code: [character, ..code])
  }
}

fn match_code_end(
  characters: List(String),
  size size: Int,
  code code: List(String),
  run run: Int,
) -> Result(#(List(String), List(String)), Nil) {
  case run == size {
    True -> Ok(#(reverse(code), drop(characters, run)))
    False ->
      find_code_end(
        drop(characters, run),
        size:,
        code: append(list.repeat("`", run), code),
      )
  }
}

/// An HTML comment or tag is no text. `<` right after `](` starts a target.
fn parse_html_token(
  rest: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case tokens, rest {
    [Mark("(", _), ..], _ ->
      tokenize(rest, line:, tokens: [Plain("<", line), ..tokens])
    _, ["!", "-", "-", ..after] ->
      parse_comment_end(find_comment_end(after), rest:, line:, tokens:)
    _, _ -> add_tag(parse_tag(rest, seen: [], quote: ""), rest:, line:, tokens:)
  }
}

/// The line breaks in a comment, and the text after it.
fn find_comment_end(
  characters: List(String),
) -> Result(#(Int, List(String)), Nil) {
  case characters {
    [">", ..rest] | ["-", ">", ..rest] -> Ok(#(0, rest))
    _ -> find_comment_close(characters, breaks: 0)
  }
}

fn find_comment_close(
  characters: List(String),
  breaks breaks: Int,
) -> Result(#(Int, List(String)), Nil) {
  case characters {
    [] -> Error(Nil)
    ["-", "-", ">", ..rest] -> Ok(#(breaks, rest))
    ["\n", ..rest] -> find_comment_close(rest, breaks: breaks + 1)
    [_, ..rest] -> find_comment_close(rest, breaks:)
  }
}

fn parse_comment_end(
  found: Result(#(Int, List(String)), Nil),
  rest rest: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case found {
    Ok(#(breaks, after)) -> tokenize(after, line: line + breaks, tokens:)
    Error(Nil) -> tokenize(rest, line:, tokens: [Plain("<", line), ..tokens])
  }
}

/// The text of a tag up to its `>`, with no `>` inside quotes, and the
/// text after it.
fn parse_tag(
  characters: List(String),
  seen seen: List(String),
  quote quote: String,
) -> Result(#(String, List(String)), Nil) {
  case characters, quote {
    [], _ -> Error(Nil)
    [">", ..rest], "" -> Ok(#(join(reverse(seen), ""), rest))
    ["\"" as sign, ..rest], "" | ["'" as sign, ..rest], "" ->
      parse_tag(rest, seen: [sign, ..seen], quote: sign)
    [character, ..rest], _ ->
      parse_tag(
        rest,
        seen: [character, ..seen],
        quote: get_quote(character, quote),
      )
  }
}

fn get_quote(character: String, quote: String) -> String {
  case character == quote {
    True -> ""
    False -> quote
  }
}

fn add_tag(
  read: Result(#(String, List(String)), Nil),
  rest rest: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case read {
    Ok(#(tag, after)) ->
      add_tag_kind(
        get_tag_kind(tag),
        next: line + count_breaks(to_graphemes(tag)),
        after:,
        rest:,
        line:,
        tokens:,
      )
    Error(Nil) -> tokenize(rest, line:, tokens: [Plain("<", line), ..tokens])
  }
}

fn add_tag_kind(
  kind: TagKind,
  next next: Int,
  after after: List(String),
  rest rest: List(String),
  line line: Int,
  tokens tokens: List(Token),
) -> List(Token) {
  case kind {
    AnchorTag(target:) ->
      tokenize(after, line: next, tokens: [Anchor(target, line), ..tokens])
    AutoLink(url:) ->
      tokenize(after, line: next, tokens: [Plain(url, line), ..tokens])
    OtherTag -> tokenize(after, line: next, tokens:)
    NoTag -> tokenize(rest, line:, tokens: [Plain("<", line), ..tokens])
  }
}

/// A tag has a name of letters, digits and `-` that starts with a letter,
/// and then a space, `/` or nothing. An address has a `:` or an `@` and no
/// space.
fn get_tag_kind(tag: String) -> TagKind {
  case is_auto_link(tag), tag {
    True, _ -> AutoLink(tag)
    False, "/" <> rest -> get_named_tag(rest, get_tag_name(rest), closing: True)
    False, _ -> get_named_tag(tag, get_tag_name(tag), closing: False)
  }
}

fn is_auto_link(tag: String) -> Bool {
  is_link_text(tag) && !contains(tag, " ")
}

fn is_link_text(tag: String) -> Bool {
  contains(tag, ":") || contains(tag, "@")
}

fn get_named_tag(tag: String, name: String, closing closing: Bool) -> TagKind {
  case name, is_attribute_start(drop_start(tag, string.length(name))) {
    "", _ -> NoTag
    _, False -> NoTag
    _, True -> get_open_tag_kind(tag, name: lowercase(name), closing:)
  }
}

fn is_attribute_start(after: String) -> Bool {
  case after {
    "" | " " <> _ | "\t" <> _ | "\n" <> _ | "/" <> _ -> True
    _ -> False
  }
}

fn get_open_tag_kind(
  tag: String,
  name name: String,
  closing closing: Bool,
) -> TagKind {
  case name, closing {
    "a", False -> get_anchor(get_href(tag))
    _, _ -> OtherTag
  }
}

fn get_anchor(href: Result(String, Nil)) -> TagKind {
  case href {
    Ok(target) -> AnchorTag(target)
    Error(Nil) -> OtherTag
  }
}

/// The value of the attribute `href` of a tag.
fn get_href(tag: String) -> Result(String, Nil) {
  case split_once(lowercase(replace(tag, "\n", " ")), " href") {
    Ok(#(before, _after)) ->
      parse_attribute_value(
        trim_start(drop_start(tag, string.length(before) + 5)),
      )
    Error(Nil) -> Error(Nil)
  }
}

fn parse_attribute_value(after: String) -> Result(String, Nil) {
  case after {
    "=" <> value -> Ok(parse_quoted_value(trim_start(value)))
    _ -> Error(Nil)
  }
}

fn parse_quoted_value(value: String) -> String {
  case value {
    "\"" <> rest -> get_before(rest, "\"")
    "'" <> rest -> get_before(rest, "'")
    _ -> get_first_word(value)
  }
}

fn get_before(text: String, end: String) -> String {
  case split_once(text, end) {
    Ok(#(before, _after)) -> before
    Error(Nil) -> text
  }
}

fn parse_link_tokens(
  tokens: List(Token),
  open open: List(OpenLink),
  found found: Found,
) -> List(#(Link, Int)) {
  case tokens {
    [] -> reverse(found.links)
    [Anchor(text:, line:), ..rest] ->
      parse_link_tokens(
        rest,
        open:,
        found: add_found(found, HtmlLink(text), line:),
      )
    [Mark("!", line), Mark("[", _), ..rest] ->
      parse_link_tokens(
        rest,
        open: [OpenLink(ImageKind, [], line), ..add_link_text(open, ["!", "["])],
        found:,
      )
    [Mark("[", line), ..rest] ->
      parse_link_tokens(
        rest,
        open: [OpenLink(TextKind, [], line), ..add_link_text(open, ["["])],
        found:,
      )
    [Mark("]", _), Mark("(", _), ..rest] ->
      parse_inline_end(rest, open:, found:)
    [Mark("]", _), ..rest] -> parse_reference_end(rest, open:, found:)
    [token, ..rest] ->
      parse_link_tokens(rest, open: add_link_text(open, [token.text]), found:)
  }
}

fn add_found(found: Found, link: Link, line line: Int) -> Found {
  Found(..found, links: [#(link, line), ..found.links])
}

fn add_link_text(open: List(OpenLink), parts: List(String)) -> List(OpenLink) {
  map(open, add_parts(_, parts))
}

fn add_parts(link: OpenLink, parts: List(String)) -> OpenLink {
  OpenLink(..link, text: append(reverse(parts), link.text))
}

fn parse_inline_end(
  rest: List(Token),
  open open: List(OpenLink),
  found found: Found,
) -> List(#(Link, Int)) {
  case open {
    [] -> parse_link_tokens(rest, open: [], found:)
    [link, ..outer] ->
      parse_inline_link_end(
        link,
        outer:,
        rest:,
        target: parse_target(rest, depth: 0, target: []),
        found:,
      )
  }
}

fn parse_inline_link_end(
  link: OpenLink,
  outer outer: List(OpenLink),
  rest rest: List(Token),
  target target: Result(#(List(String), List(Token)), Nil),
  found found: Found,
) -> List(#(Link, Int)) {
  case target {
    Ok(#(parts, after)) ->
      parse_link_tokens(
        after,
        open: add_link_text(outer, create_target_tokens(parts)),
        found: add_found(
          found,
          create_link(link, target: get_target(trim(join(parts, "")))),
          line: link.line,
        ),
      )
    Error(Nil) ->
      parse_link_tokens(rest, open: add_link_text(outer, ["]", "("]), found:)
  }
}

fn create_target_tokens(parts: List(String)) -> List(String) {
  append(["]", "("], append(parts, [")"]))
}

fn parse_target(
  tokens: List(Token),
  depth depth: Int,
  target target: List(String),
) -> Result(#(List(String), List(Token)), Nil) {
  case tokens, depth {
    [], _ -> Error(Nil)
    [Mark(")", _), ..rest], 0 -> Ok(#(reverse(target), rest))
    [Mark(")", _), ..rest], _ ->
      parse_target(rest, depth: depth - 1, target: [")", ..target])
    [Mark("(", _), ..rest], _ ->
      parse_target(rest, depth: depth + 1, target: ["(", ..target])
    [token, ..rest], _ ->
      parse_target(rest, depth:, target: [token.text, ..target])
  }
}

fn parse_reference_end(
  rest: List(Token),
  open open: List(OpenLink),
  found found: Found,
) -> List(#(Link, Int)) {
  case open {
    [] -> parse_link_tokens(rest, open: [], found:)
    [link, ..outer] ->
      parse_reference_link_end(
        link,
        outer:,
        label: parse_label(rest),
        rest:,
        found:,
      )
  }
}

/// `[label]` right after the text of a link, and the tokens after it.
fn parse_label(tokens: List(Token)) -> Result(#(String, List(Token)), Nil) {
  case tokens {
    [Mark("[", _), ..rest] -> parse_label_text(rest, parts: [])
    _ -> Error(Nil)
  }
}

fn parse_label_text(
  tokens: List(Token),
  parts parts: List(String),
) -> Result(#(String, List(Token)), Nil) {
  case tokens {
    [Mark("]", _), ..rest] -> Ok(#(join(reverse(parts), ""), rest))
    [Mark("[", _), ..] | [] -> Error(Nil)
    [token, ..rest] -> parse_label_text(rest, parts: [token.text, ..parts])
  }
}

fn parse_reference_link_end(
  link: OpenLink,
  outer outer: List(OpenLink),
  label label: Result(#(String, List(Token)), Nil),
  rest rest: List(Token),
  found found: Found,
) -> List(#(Link, Int)) {
  case label {
    Ok(#(name, after)) ->
      parse_resolved_link(
        link,
        outer:,
        key: get_key(name, link),
        after:,
        rest:,
        found:,
      )
    Error(Nil) ->
      parse_resolved_link(
        link,
        outer:,
        key: get_open_text(link),
        after: rest,
        rest:,
        found:,
      )
  }
}

/// `[text][]` uses its text as the label.
fn get_key(name: String, link: OpenLink) -> String {
  case trim(name) {
    "" -> get_open_text(link)
    _ -> name
  }
}

fn get_open_text(link: OpenLink) -> String {
  join(reverse(link.text), "")
}

fn parse_resolved_link(
  link: OpenLink,
  outer outer: List(OpenLink),
  key key: String,
  after after: List(Token),
  rest rest: List(Token),
  found found: Found,
) -> List(#(Link, Int)) {
  case get(found.references, format_label_key(key)) {
    Ok(target) ->
      parse_link_tokens(
        after,
        open: add_link_text(outer, ["]"]),
        found: add_found(found, create_link(link, target:), line: link.line),
      )
    Error(Nil) ->
      parse_link_tokens(rest, open: add_link_text(outer, ["]"]), found:)
  }
}

fn create_link(link: OpenLink, target target: String) -> Link {
  case link.kind {
    TextKind -> TextLink(text: get_open_text(link), target:)
    ImageKind -> ImageLink(text: get_open_text(link), target:)
  }
}

fn get_target(target: String) -> String {
  case target {
    "<" <> rest -> get_before(rest, ">")
    _ -> get_first_word(replace(target, "\n", " "))
  }
}

/// The text that a reader sees: no image, no target, no sign of syntax.
fn parse_plain_text(
  tokens: List(Token),
  previous previous: String,
  kept kept: List(String),
) -> String {
  case tokens {
    [] -> join(reverse(kept), "")
    [Mark("!", _), Mark("[", _), ..rest] ->
      parse_plain_text(
        trim_after_text(trim_bracket(rest, depth: 0)),
        previous:,
        kept:,
      )
    [Mark("]", _), Mark("(", _), ..rest] ->
      parse_plain_text(trim_paren(rest, depth: 0), previous:, kept:)
    [Mark("]", _), Mark("[", _), ..rest] ->
      parse_plain_text(trim_bracket(rest, depth: 0), previous:, kept:)
    [Mark("_", _), ..rest] ->
      parse_plain_text(
        rest,
        previous: "_",
        kept: add_kept_underscore(previous, rest:, kept:),
      )
    [Mark(..), ..rest] | [Anchor(..), ..rest] ->
      parse_plain_text(rest, previous:, kept:)
    [token, ..rest] ->
      parse_plain_text(rest, previous: token.text, kept: [token.text, ..kept])
  }
}

/// `_` inside a word, such as in `snake_case`, is text.
fn add_kept_underscore(
  previous: String,
  rest rest: List(Token),
  kept kept: List(String),
) -> List(String) {
  case
    is_word_character(get_last_grapheme(previous)),
    is_word_character(get_next_text(rest))
  {
    True, True -> ["_", ..kept]
    _, _ -> kept
  }
}

fn get_last_grapheme(text: String) -> String {
  slice(text, at_index: -1, length: 1)
}

fn get_next_text(tokens: List(Token)) -> String {
  case tokens {
    [token, ..] -> get_first_grapheme(token.text)
    [] -> ""
  }
}

fn is_word_character(character: String) -> Bool {
  is_letter(character) || is_digit(character)
}

/// `contains` finds the empty text in each text, so it needs its own check.
fn is_digit(character: String) -> Bool {
  character != "" && contains("0123456789", character)
}

fn trim_bracket(tokens: List(Token), depth depth: Int) -> List(Token) {
  case tokens {
    [] -> []
    [Mark("[", _), ..rest] -> trim_bracket(rest, depth: depth + 1)
    [Mark("]", _), ..rest] -> trim_bracket_end(rest, depth:)
    [_, ..rest] -> trim_bracket(rest, depth:)
  }
}

fn trim_bracket_end(rest: List(Token), depth depth: Int) -> List(Token) {
  case depth {
    0 -> rest
    _ -> trim_bracket(rest, depth: depth - 1)
  }
}

fn trim_paren(tokens: List(Token), depth depth: Int) -> List(Token) {
  case tokens {
    [] -> []
    [Mark("(", _), ..rest] -> trim_paren(rest, depth: depth + 1)
    [Mark(")", _), ..rest] -> trim_paren_end(rest, depth:)
    [_, ..rest] -> trim_paren(rest, depth:)
  }
}

fn trim_paren_end(rest: List(Token), depth depth: Int) -> List(Token) {
  case depth {
    0 -> rest
    _ -> trim_paren(rest, depth: depth - 1)
  }
}

/// The target or the label after the text of an image.
fn trim_after_text(tokens: List(Token)) -> List(Token) {
  case tokens {
    [Mark("(", _), ..rest] -> trim_paren(rest, depth: 0)
    [Mark("[", _), ..rest] -> trim_bracket(rest, depth: 0)
    _ -> tokens
  }
}

fn deserialize_entities(text: String) -> String {
  text
  |> replace("&nbsp;", " ")
  |> replace("&lt;", "<")
  |> replace("&gt;", ">")
  |> replace("&quot;", "\"")
  |> replace("&#39;", "'")
  |> replace("&amp;", "&")
}
