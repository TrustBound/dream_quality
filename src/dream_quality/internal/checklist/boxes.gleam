//// The boxes of the checklist in the text of a pull request. A box is a
//// line such as `- [x] **Comments say what the code does**`. A line
//// inside a fenced code block is no box, because GitHub shows no box there.

import dream_quality.{type Message}
import gleam/list.{fold, index_map, reverse}
import gleam/string.{split, split_once, starts_with, trim_start}

/// One box of the checklist.
pub type Box {
  /// A box and the item that it names.
  Box(
    /// The title of the item, between the two `**`.
    title: String,
    /// True when the box has `x` or `X`.
    ticked: Bool,
    /// The line of the message, counted from 1: line 1 is the title.
    line: Int,
  )
}

/// The lines that came before, and the boxes in them.
type Reading {
  Reading(in_code: Bool, boxes: List(Box))
}

/// The boxes of the message, in their order.
pub fn get_boxes(message: Message) -> List(Box) {
  [message.title, "", ..split(message.body, "\n")]
  |> index_map(create_numbered_line)
  |> fold(Reading(in_code: False, boxes: []), parse_line)
  |> get_read_boxes
}

fn create_numbered_line(line: String, index: Int) -> #(String, Int) {
  #(line, index + 1)
}

fn get_read_boxes(reading: Reading) -> List(Box) {
  reverse(reading.boxes)
}

fn parse_line(reading: Reading, line: #(String, Int)) -> Reading {
  parse_box_text(reading, text: trim_start(line.0), line: line.1)
}

fn parse_box_text(
  reading: Reading,
  text text: String,
  line line: Int,
) -> Reading {
  case is_fence(text), reading.in_code {
    True, in_code -> Reading(..reading, in_code: !in_code)
    False, True -> reading
    False, False -> add_box(reading, text:, line:)
  }
}

fn is_fence(text: String) -> Bool {
  starts_with(text, "```") || starts_with(text, "~~~")
}

fn add_box(reading: Reading, text text: String, line line: Int) -> Reading {
  case parse_box(text) {
    Ok(#(title, ticked)) ->
      Reading(..reading, boxes: [Box(title:, ticked:, line:), ..reading.boxes])
    Error(Nil) -> reading
  }
}

/// A list line with a box, then the title in `**`.
fn parse_box(text: String) -> Result(#(String, Bool), Nil) {
  case text {
    "- [ ] **" <> rest | "* [ ] **" <> rest -> parse_title(rest, ticked: False)
    "- [x] **" <> rest | "* [x] **" <> rest -> parse_title(rest, ticked: True)
    "- [X] **" <> rest | "* [X] **" <> rest -> parse_title(rest, ticked: True)
    _ -> Error(Nil)
  }
}

fn parse_title(
  rest: String,
  ticked ticked: Bool,
) -> Result(#(String, Bool), Nil) {
  case split_once(rest, "**") {
    Ok(#(title, _after)) -> Ok(#(title, ticked))
    Error(Nil) -> Error(Nil)
  }
}
