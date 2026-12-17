//// The rule Naming.NoGetFromStorage: a `get_` function reads no storage.

import dream_quality
import dream_quality/rules/names.{no_get_from_storage}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.NoGetFromStorage", [
    it("reports a get_ function that reads a file", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import simplifile",
            "",
            "pub fn get_config(path: String) -> Result(String, Nil) {",
            "  simplifile.read(path)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_config",
          message: "get_config calls simplifile.read, which is on your list of storage: start the name with the verb that your standards give for storage",
        ),
      ])
      |> or_fail_with("Expected the read to be reported")
    }),
    it("reports a call of a module on the list", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import shop/database.{query}",
            "",
            "pub fn get_user(id: Int) -> User {",
            "  id |> query",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_user",
          message: "get_user calls shop/database.query, which is on your list of storage: start the name with the verb that your standards give for storage",
        ),
      ])
      |> or_fail_with("Expected a function of a listed module to be reported")
    }),
    it("accepts a load_ function that reads a file", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import simplifile",
            "",
            "pub fn load_config(path: String) -> Result(String, Nil) {",
            "  simplifile.read(path)",
            "}",
          ],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected another verb to pass")
    }),
    it("accepts a get_ function that reads a field", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn get_name(user: User) -> String {", "  user.name", "}"],
        )

      // Act
      let problems =
        run_rule(
          sample,
          no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a get_ function with no storage to pass")
    }),
    it(
      "accepts another function of the same module as the listed function",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "import simplifile",
              "",
              "pub fn get_exists(path: String) -> Bool {",
              "  simplifile.is_file(path)",
              "}",
            ],
          )

        // Act
        let problems =
          run_rule(
            sample,
            no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the listed function to count")
      },
    ),
  ])
}
