//// The corpus manifest: one row per example in the Dream 3.0.0 standards
//// docs, and the machinery that runs a row's rule over its vendored snippet
//// and returns the findings inside the row's line range. Unmapped rows stay
//// visible as future work; they never run, so they never fail.

import dream_standards
import glance
import gleam/dict
import gleam/int
import gleam/list
import gleam/string
import simplifile
import tom

/// One manifest row.
pub type Example {
  Example(
    doc: String,
    heading: String,
    snippet: String,
    lines: String,
    verdict: String,
    rule: String,
    module: String,
    kind: String,
    phase: Int,
  )
}

/// The manifest rows, in order.
pub fn examples() -> List(Example) {
  let assert Ok(source) = simplifile.read("corpus/manifest.toml")
  let assert Ok(parsed) = tom.parse(source)
  let assert Ok(tom.ArrayOfTables(rows)) = dict.get(parsed, "example")
  list.map(rows, row_to_example)
}

fn row_to_example(row: dict.Dict(String, tom.Toml)) -> Example {
  Example(
    doc: string_field(row, "doc"),
    heading: string_field(row, "heading"),
    snippet: string_field(row, "snippet"),
    lines: string_field(row, "lines"),
    verdict: string_field(row, "verdict"),
    rule: string_field(row, "rule"),
    module: string_field(row, "module"),
    kind: string_field(row, "kind"),
    phase: case dict.get(row, "phase") {
      Ok(tom.Int(phase)) -> phase
      _ -> 0
    },
  )
}

fn string_field(row: dict.Dict(String, tom.Toml), key: String) -> String {
  case dict.get(row, key) {
    Ok(tom.String(value)) -> value
    _ -> ""
  }
}

/// The rows whose rule is mapped and whose phase has arrived.
pub fn phase1_examples() -> List(Example) {
  list.filter(examples(), fn(example) {
    example.phase == 1 && example.rule != ""
  })
}

/// The row for one snippet and line range.
pub fn example_for(snippet: String, lines: String) -> Example {
  let assert Ok(found) =
    list.find(examples(), fn(example) {
      example.snippet == snippet && example.lines == lines
    })
  found
}

/// The 1-based line range a row's `lines` field names. An empty field is
/// the whole snippet.
fn line_range(lines: String, source: String) -> #(Int, Int) {
  case lines {
    "" -> #(1, list.length(string.split(source, "\n")))
    _ -> {
      let assert Ok(#(start_text, end_text)) = string.split_once(lines, "-")
      let assert Ok(start) = int.parse(start_text)
      let assert Ok(end) = int.parse(end_text)
      #(start, end)
    }
  }
}

fn kind_of(name: String) -> dream_standards.ModuleKind {
  case name {
    "test" -> dream_standards.Test
    _ -> dream_standards.Source
  }
}

/// The offenses the row's rule finds inside the row's line range: the
/// findings whose span starts in the range, in rule order.
pub fn offenses_in_range(example: Example) -> List(dream_standards.Offense) {
  let assert Ok(source) = simplifile.read("corpus/snippets/" <> example.snippet)
  let assert Ok(ast) = glance.module(source)
  let snapshot =
    dream_standards.ModuleSnapshot(
      path: example.module <> ".gleam",
      name: example.module,
      kind: kind_of(example.kind),
      source: source,
      ast: ast,
    )
  let rules =
    list.filter(dream_standards.default_rules(), fn(rule) {
      rule.name == example.rule
    })
  let findings = dream_standards.run_rules(rules, snapshot)
  let #(start, end) = line_range(example.lines, source)
  list.filter(findings, fn(offense) {
    let #(line, _) =
      dream_standards.convert_byte_to_position(source, offense.span.start)
    start <= line && line <= end
  })
}

/// The phase 1 rows whose verdict does not hold, one description per row:
/// the snippet, the line range, and the verdict the docs promise. The suite
/// holds the list empty.
pub fn phase1_failures() -> List(String) {
  list.filter(phase1_examples(), fn(example) {
    let in_range = offenses_in_range(example)
    case example.verdict {
      "clean" -> !list.is_empty(in_range)
      "offense" -> list.is_empty(in_range)
      _ -> True
    }
  })
  |> list.map(fn(example) {
    example.snippet <> " " <> example.lines <> " (" <> example.verdict <> ")"
  })
}

/// The rows missing a field the manifest promises, one description per row.
/// A row is complete when it carries its doc, heading, snippet, verdict,
/// module, kind, phase, and rule, and its rule is one the tool knows.
pub fn incomplete_rows() -> List(String) {
  let known_rules = dream_standards.default_rules()
  list.filter(examples(), fn(example) { !row_is_complete(example, known_rules) })
  |> list.map(fn(example) { example.snippet <> " " <> example.lines })
}

fn row_is_complete(
  example: Example,
  known_rules: List(dream_standards.Rule),
) -> Bool {
  let doc_ok = example.doc != ""
  let heading_ok = example.heading != ""
  let snippet_ok = example.snippet != ""
  let module_ok = example.module != ""
  let kind_ok = example.kind == "source" || example.kind == "test"
  let verdict_ok = example.verdict == "clean" || example.verdict == "offense"
  let phase_ok = example.phase >= 1 && example.phase <= 3
  let rule_ok =
    example.rule == ""
    || list.any(known_rules, fn(rule) { rule.name == example.rule })
  doc_ok
  && heading_ok
  && snippet_ok
  && module_ok
  && kind_ok
  && verdict_ok
  && phase_ok
  && rule_ok
}
