import dream_quality/markdown.{get_plain_text}

/// The text of a heading with a badge, as a reader sees it: `Install shop`.
pub fn get_heading_name() -> String {
  get_plain_text(
    "**Install** `shop` <a href=\"https://hex.pm\"><img alt=\"Hex\" src=\"badge.svg\"></a>",
  )
}
