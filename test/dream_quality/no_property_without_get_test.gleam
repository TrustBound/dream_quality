//// The rule Naming.NoPropertyWithoutGet: a function that reads a field starts with `get_`.

import dream_quality
import dream_quality/rules/names.{no_property_without_get}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.NoPropertyWithoutGet", [
    it("reports a function named after the type and the field it reads", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn cookie_name",
          message: "cookie_name only reads the field name of a Cookie: name it get_cookie_name",
        ),
      ])
      |> or_fail_with("Expected cookie_name to be reported")
    }),
    it("splits a type name of two words", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn cookie_jar_size(jar: CookieJar) -> Int {",
            "  jar.size",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn cookie_jar_size",
          message: "cookie_jar_size only reads the field size of a CookieJar: name it get_cookie_jar_size",
        ),
      ])
      |> or_fail_with("Expected the words of CookieJar to make the name")
    }),
    it("accepts a name that starts with get_", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected get_cookie_name to pass")
    }),
    it("accepts a function that does more than read the field", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  string.uppercase(cookie.name)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a function that changes the value to pass")
    }),
    it("accepts a name that is not the type and the field", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn label(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected another name to be a question for the checklist",
      )
    }),
    it("accepts a private function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a private function to pass")
    }),
    it("accepts a test file", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop_test",
          kind: dream_quality.Test,
          lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, no_property_without_get())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a test file to pass")
    }),
  ])
}
