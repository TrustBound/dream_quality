//// Rules with links, and the problems of their links.

import dream_quality.{
  type Rule, type RuleProblem, InvalidLink, set_link, set_name,
}

import fixtures/rules.{span_rule}
import gleam/int.{to_string}

/// The rule `Test.Link<index>` with this link.
pub fn create_linked_rule(link: String, index: Int) -> Rule {
  span_rule(start: 0, end: 0)
  |> set_name("Test.Link" <> to_string(index))
  |> set_link(link)
}

/// The problem of the link of `Test.Link<index>`.
pub fn create_link_problem(link: String, index: Int) -> RuleProblem {
  InvalidLink(rule: "Test.Link" <> to_string(index), link: link)
}
