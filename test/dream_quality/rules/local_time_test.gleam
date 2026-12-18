//// Local time outside the user interface: `Lint.BannedCalls` with the calls
//// that give local time, under a name of the team, with the folders of the
//// user interface left out. The tests give it code that only looks like
//// local time first.

import dream_quality.{set_exclude, set_name}
import dream_quality/rules/code.{banned_calls}
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{be_error, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

const local_time_calls = [
  "gleam/time/calendar.local_offset", "calendar:local_time", "erlang:localtime",
  "erlang:universaltime_to_localtime",
]

pub fn tests() -> TestSuite {
  describe("local time outside the user interface", [
    it("reports the local offset through the module name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/receipt.gleam",
          source: "import gleam/time/calendar\nimport gleam/time/timestamp.{type Timestamp}\n\npub fn format_paid(paid: Timestamp) -> String {\n  timestamp.to_rfc3339(paid, calendar.local_offset())\n}\n",
        )
      let rule =
        banned_calls(calls: local_time_calls)
        |> set_name("Time.NoLocalTime")
        |> set_exclude(["src/shop/views/**"])

      // Act
      let problems = run_rule(sample, rule)

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "calendar.local_offset()",
          message: "this code calls gleam/time/calendar.local_offset, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected the call of the local offset")
    }),
    it("reports the local offset through an imported name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/receipt.gleam",
          source: "import gleam/time/calendar.{local_offset}\n\npub fn get_offset() {\n  local_offset()\n}\n",
        )
      let rule =
        banned_calls(calls: local_time_calls) |> set_name("Time.NoLocalTime")

      // Act
      let problems = run_rule(sample, rule)

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "local_offset()\n}",
          message: "this code calls gleam/time/calendar.local_offset, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected the call of the local offset")
    }),
    it("reports an external function that gives the local time of Erlang", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/clock.gleam",
          source: "@external(erlang, \"calendar\", \"local_time\")\nfn get_local_time() -> #(#(Int, Int, Int), #(Int, Int, Int))\n",
        )
      let rule =
        banned_calls(calls: local_time_calls) |> set_name("Time.NoLocalTime")

      // Act
      let problems = run_rule(sample, rule)

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn get_local_time",
          message: "this external function calls calendar:local_time, which your standards ban: remove it",
        ),
      ])
      |> or_fail_with("Expected the external function of the local time")
    }),
    it("passes the time in UTC", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/receipt.gleam",
          source: "import gleam/time/calendar\nimport gleam/time/timestamp.{type Timestamp}\n\npub fn format_paid(paid: Timestamp) -> String {\n  timestamp.to_rfc3339(paid, calendar.utc_offset)\n}\n",
        )
      let rule =
        banned_calls(calls: local_time_calls) |> set_name("Time.NoLocalTime")

      // Act
      let problems = run_rule(sample, rule)

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no problem for UTC")
    }),
    it("passes a function of the module with the same name", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/receipt.gleam",
          source: "pub fn get_offset() -> Int {\n  local_offset()\n}\n\nfn local_offset() -> Int {\n  0\n}\n",
        )
      let rule =
        banned_calls(calls: local_time_calls) |> set_name("Time.NoLocalTime")

      // Act
      let problems = run_rule(sample, rule)

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no problem for a function of the module")
    }),
    it("passes the user interface, which the team leaves out", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop/views/receipt.gleam",
          source: "import gleam/time/calendar\n\npub fn get_offset() {\n  calendar.local_offset()\n}\n",
        )
      let rule =
        banned_calls(calls: local_time_calls)
        |> set_name("Time.NoLocalTime")
        |> set_exclude(["src/shop/views/**"])

      // Act
      let outcome = run_rule(sample, rule)

      // Assert
      outcome
      |> should
      |> be_error()
      |> or_fail_with("Expected the sample to be outside the rule")
    }),
  ])
}
