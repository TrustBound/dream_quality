import dream_quality/markdown.{
  type Link, HtmlLink, ImageLink, TextLink, parse_links,
}
import gleam/list.{map}

/// The target of each link and image of a line of a README:
/// `["logo.png", "docs/guides/start.md", "#install"]`.
pub fn get_example_targets() -> List(String) {
  "![Shop](logo.png) Read [the first guide](docs/guides/start.md \"Start\"), then <a href=\"#install\">install it</a>."
  |> parse_links
  |> map(get_link_target)
}

fn get_link_target(link: Link) -> String {
  case link {
    TextLink(target:, ..) -> target
    ImageLink(target:, ..) -> target
    HtmlLink(target:) -> target
  }
}
