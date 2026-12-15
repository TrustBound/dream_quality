//// The Naming.NoModulePrefix rule: the module is the namespace. A function
//// whose name repeats the module's last segment says twice what the import
//// already says.

import dream_standards
import dream_test/matchers.{
  be_empty, be_equal, have_length, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/lint_with.{lint_with}
import matchers/offense_messages.{offense_messages}

pub fn tests() -> TestSuite {
  describe("Naming.NoModulePrefix", [
    it("reports pool_open in module pool", fn() {
      snapshots.snapshot_with(
        name: "pool",
        kind: dream_standards.Source,
        lines: [
          "pub fn pool_open(config: Config) -> Pool {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> have_length(1)
      |> or_fail_with("Expected pool_open to be reported")
    }),
    it("reports runner_open in internal/query/runner, the last segment", fn() {
      // Arrange: the module path ends in runner, so the prefix is runner.
      snapshots.snapshot_with(
        name: "dream_postgres/internal/query/runner",
        kind: dream_standards.Source,
        lines: [
          "pub fn runner_open(config: Config) -> Runner {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> have_length(1)
      |> or_fail_with("Expected runner_open to be reported")
    }),
    it("derives the offense message from the matched segment", fn() {
      snapshots.snapshot_with(
        name: "dream_postgres/internal/query/runner",
        kind: dream_standards.Source,
        lines: [
          "pub fn runner_open(config: Config) -> Runner {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> offense_messages()
      |> be_equal(["the function name repeats the module segment runner"])
      |> or_fail_with("Expected the message to name the segment")
    }),
    it("passes a function named after what it does", fn() {
      snapshots.snapshot_with(
        name: "pool",
        kind: dream_standards.Source,
        lines: [
          "pub fn open(config: Config) -> Pool {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> be_empty()
      |> or_fail_with("Expected open to pass")
    }),
    it("passes pooled in module pool, no word boundary", fn() {
      // Arrange: pooled does not start with pool_.
      snapshots.snapshot_with(
        name: "pool",
        kind: dream_standards.Source,
        lines: [
          "pub fn pooled(config: Config) -> Pool {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> be_empty()
      |> or_fail_with("Expected pooled to pass")
    }),
    it(
      "passes query_open in internal/query/runner, query is not the last segment",
      fn() {
        snapshots.snapshot_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn query_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )
        |> should
        |> lint_with([dream_standards.no_module_prefix()])
        |> be_empty()
        |> or_fail_with("Expected query_open to pass")
      },
    ),
    it(
      "passes a function named exactly after the module, the factory exception",
      fn() {
        snapshots.snapshot_with(
          name: "runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn runner(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )
        |> should
        |> lint_with([dream_standards.no_module_prefix()])
        |> be_empty()
        |> or_fail_with("Expected the factory exception to pass")
      },
    ),
    it("passes main in any module", fn() {
      snapshots.snapshot_with(
        name: "pool",
        kind: dream_standards.Source,
        lines: [
          "pub fn main() -> Nil {",
          "  Nil",
          "}",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> be_empty()
      |> or_fail_with("Expected main to pass")
    }),
    it("passes test files, defined by the snapshot kind", fn() {
      // Arrange: the same function, but the file is a test file.
      snapshots.snapshot_with(name: "pool", kind: dream_standards.Test, lines: [
        "pub fn pool_open(config: Config) -> Pool {",
        "  Nil",
        "}",
      ])
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> be_empty()
      |> or_fail_with("Expected the test file to pass")
    }),
    it("passes an external function", fn() {
      // Arrange: the implementation is Erlang, the name is the contract.
      snapshots.snapshot_with(
        name: "pool",
        kind: dream_standards.Source,
        lines: [
          "@external(erlang, \"pool_ffi\", \"open\")",
          "pub fn pool_open(config: Config) -> Pool",
        ],
      )
      |> should
      |> lint_with([dream_standards.no_module_prefix()])
      |> be_empty()
      |> or_fail_with("Expected the external function to pass")
    }),
  ])
}
