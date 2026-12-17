//// The text of the checklist: the items of the rules that a reader checks,
//// each with its steps, what good looks like, and what to do if not. The
//// template of a pull request gets it in Markdown, with a box for each
//// item, and the `commit-msg` hook gets it as plain text.

import dream_quality.{
  type Rule, get_description, get_reader_fix, get_reader_good, get_reader_steps,
  get_severity, is_reader_check,
}
import dream_quality/severity.{Off}
import gleam/int.{to_string}
import gleam/list.{filter, index_map, map}
import gleam/string.{join}

/// The rules that are items of the checklist: a reader checks them, and
/// they are on.
pub fn get_items(rules: List(Rule)) -> List(Rule) {
  filter(rules, is_item)
}

/// The part of the template between the markers: a heading, what a tick
/// means, and a box for each item, with its steps in a closed section.
pub fn create_template_part(items: List(Rule)) -> String {
  [
    "## Checklist",
    "**Do not tick a box unless you did the check. If you did not do it, do it now, and then tick it.**",
    "The ticks are true for everything in this pull request until it is merged. If a later change touches an item, do that check again. If this change has nothing for an item, the check is done: tick it.",
    join(map(items, format_box_item), "\n"),
  ]
  |> join("\n\n")
}

/// The items for a commit, as plain text: the title of each item, then its
/// steps, what good looks like, and what to do if not.
pub fn create_commit_text(items: List(Rule)) -> String {
  ["The checklist of this commit:", ..map(items, format_plain_item)]
  |> join("\n\n")
}

fn is_item(rule: Rule) -> Bool {
  is_reader_check(rule) && get_severity(rule) != Off
}

fn format_box_item(rule: Rule) -> String {
  [
    "- [ ] **" <> get_description(rule) <> "**",
    "  <details><summary>How to check</summary>",
    "",
    join(index_map(get_reader_steps(rule), format_step), "\n"),
    "",
    "  **Good:** " <> get_reader_good(rule),
    "",
    "  **If not:** " <> get_reader_fix(rule),
    "",
    "  </details>",
  ]
  |> join("\n")
}

fn format_step(step: String, index: Int) -> String {
  "  " <> to_string(index + 1) <> ". " <> step
}

fn format_plain_item(rule: Rule) -> String {
  [
    get_description(rule),
    join(index_map(get_reader_steps(rule), format_step), "\n"),
    "  Good: " <> get_reader_good(rule),
    "  If not: " <> get_reader_fix(rule),
  ]
  |> join("\n")
}
