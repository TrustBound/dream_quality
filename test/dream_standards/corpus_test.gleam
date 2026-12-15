//// The corpus manifest test: every example in the Dream 3.0.0 standards
//// docs has a row, and the Phase 1 rows run their mapped rule against the
//// vendored snippet and judge the verdict the docs promise — by the
//// offenses the chain carries, never a Bool. Unmapped rows stay visible as
//// future work; they never run, so they never fail.

import dream_test/matchers.{
  be_empty, be_equal, have_length, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/corpus
import fixtures/golden
import matchers/corpus_verdict.{corpus_verdict}
import matchers/offense_messages.{offense_messages}
import matchers/offense_rules.{offense_rules}

pub fn tests() -> TestSuite {
  describe("corpus", [
    it("has a row for every standards doc example", fn() {
      corpus.examples()
      |> should
      |> have_length(64)
      |> or_fail_with("Expected one row per example in the four standards docs")
    }),
    it("judges the naming namespace good example clean", fn() {
      corpus.example_for("naming_module_namespace.gleam", "11-18")
      |> should
      |> corpus_verdict()
      |> be_empty()
      |> or_fail_with(
        "Expected show_user and app_router to be clean in module user",
      )
    }),
    it("judges the naming namespace bad example an offense", fn() {
      corpus.example_for("naming_user.gleam", "18-20")
      |> should
      |> corpus_verdict()
      |> offense_rules()
      |> be_equal(["Naming.NoModulePrefix"])
      |> or_fail_with("Expected user_find to offend in module user")
    }),
    it("judges the permission check's discarded error an offense", fn() {
      corpus.example_for("naming_auth.gleam", "78-90")
      |> should
      |> corpus_verdict()
      |> offense_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with(
        "Expected Error(_error) in check_request_permission to offend",
      )
    }),
    it("judges the nested case testing example an offense", fn() {
      corpus.example_for("contributing_testing_standards.gleam", "70-97")
      |> should
      |> corpus_verdict()
      |> offense_messages()
      |> be_equal([golden.nested_message])
      |> or_fail_with("Expected the nested case in extract_text to offend")
    }),
    it("judges the discarded error testing example an offense", fn() {
      corpus.example_for("contributing_testing_standards.gleam", "99-114")
      |> should
      |> corpus_verdict()
      |> offense_messages()
      |> be_equal([golden.discard_message])
      |> or_fail_with("Expected Error(_) in get_user_id to offend")
    }),
    it("judges every phase 1 example by its mapped rule", fn() {
      corpus.phase1_failures()
      |> should
      |> be_empty()
      |> or_fail_with(
        "Expected every mapped Phase 1 example to hold its verdict",
      )
    }),
    it("keeps every manifest row complete", fn() {
      corpus.incomplete_rows()
      |> should
      |> be_empty()
      |> or_fail_with(
        "Expected every row to carry its doc, heading, snippet, verdict, module, kind, phase, and rule",
      )
    }),
  ])
}
