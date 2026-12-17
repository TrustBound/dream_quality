//// The Naming.NoModulePrefix rule: the module is the namespace. A function
//// whose name repeats the module's last segment says twice what the import
//// already says.

import dream_quality
import dream_quality/rules/names.{no_module_prefix}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.NoModulePrefix", [
    it("passes a name that ends with the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "user",
          kind: dream_quality.Source,
          lines: [
            "pub fn show_user(id: Int) -> Int {",
            "  id",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected only the start of a name to count")
    }),
    it("reports a public function that starts with the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn pool_open(config: Config) -> Pool {",
          message: "the function name starts with the module name pool: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected pool_open to be reported")
    }),
    it("takes the module name from the last segment of the path", fn() {
      // Arrange
      // the module path ends in runner, so the prefix is runner.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_quality.Source,
          lines: [
            "pub fn runner_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn runner_open(config: Config) -> Runner {",
          message: "the function name starts with the module name runner: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected runner_open to be reported")
    }),
    it("derives the problem message from the matched segment", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_quality.Source,
          lines: [
            "pub fn runner_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn runner_open(config: Config) -> Runner {",
          message: "the function name starts with the module name runner: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected the message to name the segment")
    }),
    it("lets a private function repeat the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "fn pool_open(size: Int) -> Int {",
            "  size",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private function to pass")
    }),
    it("accepts a conversion from the module's own type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected vector_to_list on a Vector to pass")
    }),
    it("accepts a conversion from the module's own type alias", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "dream_postgres/vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a conversion from the alias to pass")
    }),
    it("accepts a conversion from a type whose name has several words", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "http_client",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected http_client_to_string on an HttpClient to pass")
    }),
    it("passes a name with _to_ whose first argument is another type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it("passes a name with _to_ from a type of another module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it(
      "passes a name with _to_ from a type that the module does not declare",
      fn() {
        // Arrange
        let snapshot =
          snapshots.create_kit_sample_with(
            name: "vector",
            kind: dream_quality.Source,
            lines: [
              "pub fn vector_to_list(vector: Vector) -> List(Float) {",
              "  []",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      },
    ),
    it("passes a name with _to_ from a declared type with another name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it("passes a name with _to_ whose first argument has no type", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it("passes a name with _to_ and no arguments", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it("passes a name that ends in _to_", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "vector",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected no report: the name has _to_")
    }),
    it("reports a property reader that starts with the module name", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "cookie",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn cookie_name(cookie: Cookie) -> String {",
          message: "the function name starts with the module name cookie: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected cookie_name to be reported")
    }),
    it("accepts a property reader that starts with get_", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "cookie",
          kind: dream_quality.Source,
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
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected get_cookie_name to pass")
    }),
    it("passes a function named after what it does", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "pub fn open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected open to pass")
    }),
    it("passes pooled in module pool, no word boundary", fn() {
      // Arrange
      // pooled does not start with pool_.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "pub fn pooled(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected pooled to pass")
    }),
    it("compares only the last segment of the module path", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "dream_postgres/internal/query/runner",
          kind: dream_quality.Source,
          lines: [
            "pub fn query_open(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected query_open to pass")
    }),
    it("accepts a factory named exactly after the module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "runner",
          kind: dream_quality.Source,
          lines: [
            "pub fn runner(config: Config) -> Runner {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the factory exception to pass")
    }),
    it("passes main in any module", fn() {
      // Arrange
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "pub fn main() -> Nil {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected main to pass")
    }),
    it("passes test files, defined by the snapshot kind", fn() {
      // Arrange
      // the same function, but the file is a test file.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Test,
          lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the test file to pass")
    }),
    it("passes an external function", fn() {
      // Arrange
      // the implementation is Erlang, the name is the contract.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "@external(erlang, \"pool_ffi\", \"open\")",
            "pub fn pool_open(config: Config) -> Pool",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the external function to pass")
    }),
    it(
      "passes a conversion from a type whose name is longer than the module",
      fn() {
        // Arrange
        // Part 1: StoreFailure is the type of the module failure.
        let snapshot =
          snapshots.create_kit_sample_with(
            name: "failure",
            kind: dream_quality.Source,
            lines: [
              "pub type StoreFailure {",
              "  StoreDown(host: String)",
              "}",
              "",
              "pub fn failure_to_text(failure: StoreFailure) -> String {",
              "  failure.host",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report for failure_to_text")
      },
    ),
    it("reports a verb module whose function starts with the verb", fn() {
      // Arrange
      // Part 1 and 4.2: name the module after its subject, not after a verb.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "format",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_price(cents: Int) -> String {",
            "  int.to_string(cents)",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn format_price(cents: Int) -> String {",
          message: "the function name starts with the module name format: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected format_price to be reported")
    }),
    it("reports a name with into, which is not the _to_ of a conversion", fn() {
      // Arrange
      // 4.2 allows only {from}_to_{to}. `_into_` holds `to_`, not `_to_`.
      let snapshot =
        snapshots.create_kit_sample_with(
          name: "pool",
          kind: dream_quality.Source,
          lines: [
            "pub type Pool {",
            "  Pool(size: Int)",
            "}",
            "",
            "pub fn pool_into_list(pool: Pool) -> List(Int) {",
            "  [pool.size]",
            "}",
          ],
        )

      // Act
      let problems =
        snapshot
        |> run_rule(no_module_prefix())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn pool_into_list(pool: Pool) -> List(Int) {",
          message: "the function name starts with the module name pool: remove it, or name the module after its subject",
        ),
      ])
      |> or_fail_with("Expected pool_into_list to be reported")
    }),
  ])
}
