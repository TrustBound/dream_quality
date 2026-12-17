//// The rule Lint.BannedCalls: the code calls no function on the list.

import dream_quality
import dream_quality/rules/code.{banned_calls}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Lint.BannedCalls", [
    it("reports a call through the name of the module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait() -> Nil {",
            "  process.sleep(10)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "process.sleep(10)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected the qualified call to be reported")
    }),
    it("reports a call of a function imported by name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process.{sleep}",
            "",
            "pub fn wait() -> Nil {",
            "  sleep(10)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "sleep(10)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected the unqualified call to be reported")
    }),
    it("reports a call through an alias", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process as timer",
            "import gleam/erlang/process.{sleep as pause}",
            "",
            "pub fn wait() -> Nil {",
            "  timer.sleep(10)",
            "  pause(5)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "timer.sleep(10)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "pause(5)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected calls through aliases to be reported")
    }),
    it("reports a step of a pipe", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/io",
            "",
            "pub fn show(text: String) -> Nil {",
            "  text |> io.println",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "text |> io.println",
          message: "this code calls gleam/io.println, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected a pipe step of a banned module to be reported")
    }),
    it("reports an external function that names a banned function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "@external(erlang, \"persistent_term\", \"put\")",
            "fn put_term(key: String, value: Int) -> Nil",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fn put_term",
          message: "this external function calls persistent_term:put, which your standards ban: remove it",
        ),
      ])
      |> or_fail_with("Expected the external function to be reported")
    }),
    it("accepts a local function with the same name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn wait() -> Nil {",
            "  sleep(10)",
            "}",
            "",
            "fn sleep(time: Int) -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a function of the module to pass")
    }),
    it("accepts another function of the same module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process",
            "",
            "pub fn get_self() -> Pid {",
            "  process.self()",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the listed function to count")
    }),
    it("accepts a variable that hides the name of the module", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait(process: Timer) -> Nil {",
            "  process.sleep(10)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a field of a variable to pass")
    }),
    it("finds calls in each kind of expression", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process.{sleep}",
            "",
            "pub fn wait(data: BitArray) -> #(Nil, Int) {",
            "  let a = #(sleep(1), -get_time(sleep(2)))",
            "  let b = get_pair(sleep(3)).0",
            "  let c = <<get_byte(sleep(4)):int, data:bits-size(get_size(sleep(5)))>>",
            "  let d = !is_ready(sleep(6))",
            "  record(time: sleep(7), size:)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "sleep(1)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(2)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(3)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(4)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(5)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(6)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
        create_expected_problem(
          at: "sleep(7)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with(
        "Expected a call in a tuple, a negation, a tuple index, a bit array and a labelled argument to be found",
      )
    }),
    it("accepts a call of the value of a call", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn wait() -> Nil {", "  get_handler()(1)", "}"],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a call with no name to pass")
    }),
    it("reports a pipe into a capture", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait(time: Int) -> Nil {",
            "  time |> process.sleep(_)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "time |> process.sleep(_)",
          message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
        ),
      ])
      |> or_fail_with("Expected a pipe into a capture to be reported")
    }),
    it("accepts a pipe into an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn wait(time: Int) -> Int {",
            "  time |> fn(value) { value }",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an anonymous function to be no call")
    }),
    it("accepts an attribute that is not external", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "@deprecated(\"Use pause\")",
            "pub fn wait(time: Int) -> Int {",
            "  time",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          banned_calls(calls: [
            "gleam/erlang/process.sleep",
            "gleam/io",
            "persistent_term:put",
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only an external attribute to name a function")
    }),
  ])
}
