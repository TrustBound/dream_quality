import dream_quality/markdown.{
  type Link, HtmlLink, ImageLink, TextLink, get_block_links, parse_markdown,
}
import gleam/list.{map}

/// Each target of a guide, with its line: a link over two lines, and a
/// reference link with its definition.
/// `[#(#install, 3), #(docs/start.md, 5)]`.
pub fn get_guide_targets() -> List(#(String, Int)) {
  "# Shop\n\nSee [how to\ninstall](#install).\n\n> Read [the guide][start].\n\n[start]: docs/start.md\n"
  |> parse_markdown
  |> get_block_links
  |> map(get_placed_target)
}

fn get_placed_target(placed: #(Link, Int)) -> #(String, Int) {
  #(get_link_target(placed.0), placed.1)
}

fn get_link_target(link: Link) -> String {
  case link {
    TextLink(target:, ..) -> target
    ImageLink(target:, ..) -> target
    HtmlLink(target:) -> target
  }
}
