//// The corpus manifest test: every example in the Dream 3.0.0 standards
//// docs has a row, and the Phase 1 rows run their mapped rule against the
//// vendored snippet and judge the verdict the docs promise. Unmapped rows
//// stay visible as future work; they never run, so they never fail.

import dream_standards
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionOk}
import dream_test/unit.{describe, it}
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

fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] ->
      case first {
        Error(message) -> Error(message)
        Ok(_) -> all(rest)
      }
  }
}

/// The manifest rows, in order.
fn examples() -> List(Example) {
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
fn phase1_examples() -> List(Example) {
  list.filter(examples(), fn(example) {
    example.phase == 1 && example.rule != ""
  })
}

/// The row for one snippet and line range.
fn example_for(snippet: String, lines: String) -> Example {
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

/// Runs the row's rule over the vendored snippet and judges the verdict:
/// the findings whose span starts inside the row's line range decide it.
fn verdict_holds(example: Example) -> Bool {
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
  let in_range =
    list.filter(findings, fn(offense) {
      let #(line, _) =
        dream_standards.convert_byte_to_position(source, offense.span.start)
      start <= line && line <= end
    })
  case example.verdict {
    "clean" -> list.is_empty(in_range)
    "offense" -> !list.is_empty(in_range)
    _ -> False
  }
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

pub fn tests() -> TestSuite {
  describe("corpus", [
    it("has a row for every standards doc example", fn() {
      // Act
      let count = list.length(examples())

      // Assert
      count
      |> should
      |> be_equal(64)
      |> or_fail_with("Expected one row per example in the four standards docs")
    }),
    it("judges the naming namespace good example clean", fn() {
      // Act
      let holds =
        verdict_holds(example_for("naming_module_namespace.gleam", "11-18"))

      // Assert
      holds
      |> should
      |> be_equal(True)
      |> or_fail_with(
        "Expected show_user and app_router to be clean in module user",
      )
    }),
    it("judges the naming namespace bad example an offense", fn() {
      // Act
      let holds = verdict_holds(example_for("naming_user.gleam", "18-20"))

      // Assert
      holds
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected user_find to offend in module user")
    }),
    it("judges the permission check's discarded error an offense", fn() {
      // Act
      let holds = verdict_holds(example_for("naming_auth.gleam", "78-90"))

      // Assert
      holds
      |> should
      |> be_equal(True)
      |> or_fail_with(
        "Expected Error(_error) in check_request_permission to offend",
      )
    }),
    it("judges the nested case testing example an offense", fn() {
      // Act
      let holds =
        verdict_holds(example_for(
          "contributing_testing_standards.gleam",
          "70-97",
        ))

      // Assert
      holds
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected the nested case in extract_text to offend")
    }),
    it("judges the discarded error testing example an offense", fn() {
      // Act
      let holds =
        verdict_holds(example_for(
          "contributing_testing_standards.gleam",
          "99-114",
        ))

      // Assert
      holds
      |> should
      |> be_equal(True)
      |> or_fail_with("Expected Error(_) in get_user_id to offend")
    }),
    it("judges every phase 1 example by its mapped rule", fn() {
      // Act
      let results = list.map(phase1_examples(), verdict_holds)

      // Assert
      list.all(results, fn(holds) { holds })
      |> should
      |> be_equal(True)
      |> or_fail_with(
        "Expected every mapped Phase 1 example to hold its verdict",
      )
    }),
    it("keeps every manifest row complete", fn() {
      // Act
      let known_rules = dream_standards.default_rules()
      let incomplete =
        list.filter(examples(), fn(example) {
          case row_is_complete(example, known_rules) {
            True -> False
            False -> True
          }
        })

      // Assert
      list.length(incomplete)
      |> should
      |> be_equal(0)
      |> or_fail_with(
        "Expected every row to carry its doc, heading, snippet, verdict, module, kind, phase, and rule",
      )
    }),
  ])
}
