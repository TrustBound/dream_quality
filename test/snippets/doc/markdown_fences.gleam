import dream_quality/markdown.{type Block, Fence, parse_markdown}
import gleam/list.{filter_map}

/// The line of each code fence of the guide that names no language.
pub fn get_unnamed_fence_lines(guide: String) -> List(Int) {
  guide
  |> parse_markdown
  |> filter_map(get_unnamed_line)
}

/// The lines of the unnamed fences of a short guide: 7.
pub fn get_example_lines() -> List(Int) {
  get_unnamed_fence_lines(
    "# Shop\n\n```gleam\nlet total = 1\n```\n\n```\ngleam add shop\n```\n",
  )
}

fn get_unnamed_line(block: Block) -> Result(Int, Nil) {
  case block {
    Fence(language: "", line:, ..) -> Ok(line)
    _ -> Error(Nil)
  }
}
