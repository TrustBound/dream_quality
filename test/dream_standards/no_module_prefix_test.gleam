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
    it("reports a public function that starts with the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> have_length(1)
      |> or_fail_with("Expected pool_open to be reported")
    }),
    it("takes the module name from the last segment of the path", fn() {
      // Arrange
      // the module path ends in runner, so the prefix is runner.
      let snapshot =
        snapshots.create_snapshot_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn runner_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> have_length(1)
      |> or_fail_with("Expected runner_open to be reported")
    }),
    it("derives the offense message from the matched segment", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn runner_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name runner: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected the message to name the segment")
    }),
    it("lets a private function repeat the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "fn pool_open(size: Int) -> Int {",
            "  size",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([])
      |> or_fail_with("Expected a private function to pass")
    }),
    it("accepts a conversion from the module's own type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(vector: Vector) -> List(Float) {",
            "  vector.items",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([])
      |> or_fail_with("Expected vector_to_list on a Vector to pass")
    }),
    it("accepts a conversion from the module's own type alias", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "dream_postgres/vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector =",
            "  List(Float)",
            "",
            "pub fn vector_to_list(vector: Vector) -> List(Float) {",
            "  vector",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([])
      |> or_fail_with("Expected a conversion from the alias to pass")
    }),
    it("accepts a conversion from a type whose name has several words", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "http_client",
          kind: dream_standards.Source,
          lines: [
            "pub type HttpClient {",
            "  HttpClient(host: String)",
            "}",
            "",
            "pub fn http_client_to_string(client: HttpClient) -> String {",
            "  client.host",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([])
      |> or_fail_with("Expected http_client_to_string on an HttpClient to pass")
    }),
    it("reports a conversion whose first argument is another type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(items: List(Float)) -> List(Float) {",
            "  items",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name vector: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected the conversion from a list to be reported")
    }),
    it(
      "reports a conversion from a type of the same name in another module",
      fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot_with(
            name: "vector",
            kind: dream_standards.Source,
            lines: [
              "pub type Vector {",
              "  Vector(items: List(Float))",
              "}",
              "",
              "pub fn vector_to_list(vector: other.Vector) -> List(Float) {",
              "  []",
              "}",
            ],
          )

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_module_prefix()])

        // Assert
        offenses
        |> offense_messages()
        |> be_equal([
          "the function name starts with the module name vector: remove it, or start the name with a verb",
        ])
        |> or_fail_with("Expected the other module's type to be reported")
      },
    ),
    it(
      "reports a conversion from a type that the module does not declare",
      fn() {
        // Arrange
        let snapshot =
          snapshots.create_snapshot_with(
            name: "vector",
            kind: dream_standards.Source,
            lines: [
              "pub fn vector_to_list(vector: Vector) -> List(Float) {",
              "  []",
              "}",
            ],
          )

        // Act
        let offenses =
          snapshot
          |> should
          |> lint_with([dream_standards.no_module_prefix()])

        // Assert
        offenses
        |> offense_messages()
        |> be_equal([
          "the function name starts with the module name vector: remove it, or start the name with a verb",
        ])
        |> or_fail_with("Expected an undeclared type to be reported")
      },
    ),
    it("reports a conversion from a declared type with another name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Options {",
            "  Options(size: Int)",
            "}",
            "",
            "pub fn vector_to_list(options: Options) -> List(Float) {",
            "  []",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name vector: remove it, or start the name with a verb",
      ])
      |> or_fail_with(
        "Expected a conversion from another of the module's types to be reported",
      )
    }),
    it("reports a conversion whose first argument has no type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(vector) -> List(Float) {",
            "  []",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name vector: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected an argument with no type to be reported")
    }),
    it("reports a conversion with no arguments", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list() -> List(Float) {",
            "  []",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name vector: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected a conversion with no argument to be reported")
    }),
    it("reports a conversion that names no target", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "vector",
          kind: dream_standards.Source,
          lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_(vector: Vector) -> List(Float) {",
            "  vector.items",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name vector: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected a conversion without a target to be reported")
    }),
    it("reports a property reader that starts with the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "cookie",
          kind: dream_standards.Source,
          lines: [
            "pub type Cookie {",
            "  Cookie(name: String)",
            "}",
            "",
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([
        "the function name starts with the module name cookie: remove it, or start the name with a verb",
      ])
      |> or_fail_with("Expected cookie_name to be reported")
    }),
    it("accepts a property reader that starts with get_", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "cookie",
          kind: dream_standards.Source,
          lines: [
            "pub type Cookie {",
            "  Cookie(name: String)",
            "}",
            "",
            "pub fn get_cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> offense_messages()
      |> be_equal([])
      |> or_fail_with("Expected get_cookie_name to pass")
    }),
    it("passes a function named after what it does", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "pub fn open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected open to pass")
    }),
    it("passes pooled in module pool, no word boundary", fn() {
      // Arrange
      // pooled does not start with pool_.
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "pub fn pooled(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected pooled to pass")
    }),
    it("compares only the last segment of the module path", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn query_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected query_open to pass")
    }),
    it("accepts a factory named exactly after the module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "runner",
          kind: dream_standards.Source,
          lines: [
            "pub fn runner(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected the factory exception to pass")
    }),
    it("passes main in any module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "pub fn main() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected main to pass")
    }),
    it("passes test files, defined by the snapshot kind", fn() {
      // Arrange
      // the same function, but the file is a test file.
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Test,
          lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected the test file to pass")
    }),
    it("passes an external function", fn() {
      // Arrange
      // the implementation is Erlang, the name is the contract.
      let snapshot =
        snapshots.create_snapshot_with(
          name: "pool",
          kind: dream_standards.Source,
          lines: [
            "@external(erlang, \"pool_ffi\", \"open\")",
            "pub fn pool_open(config: Config) -> Pool",
          ],
        )

      // Act
      let offenses =
        snapshot
        |> should
        |> lint_with([dream_standards.no_module_prefix()])

      // Assert
      offenses
      |> be_empty()
      |> or_fail_with("Expected the external function to pass")
    }),
  ])
}
