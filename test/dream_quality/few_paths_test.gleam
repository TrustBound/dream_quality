//// The rule Functions.FewPaths: a function that does more than route has few paths.

import dream_quality
import dream_quality/rules/code.{few_paths}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Functions.FewPaths", [
    it(
      "reports a function that calculates and chooses between three texts",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "pub fn format_delivery(hours: Int) -> String {",
              "  let days = hours / 24",
              "  case days {",
              "    0 -> \"Today\"",
              "    1 -> \"Tomorrow\"",
              "    _ -> \"Later\"",
              "  }",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn format_delivery",
            message: "format_delivery has 3 paths and does more than route, the most is 2: move the case at line 3 into a function of its own",
          ),
        ])
        |> or_fail_with("Expected three paths to be reported")
      },
    ),
    it("accepts a function that only routes, with many branches", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_days(days: Int) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    1 -> \"Tomorrow\"",
            "    2 -> \"In two days\"",
            "    _ -> to_text(days)",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a router to pass")
    }),
    it("accepts a function with two paths", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn load_name(id: Int) -> Result(String, Nil) {",
            "  let key = id * 2",
            "  case find(key) {",
            "    Ok(user) -> Ok(user.name)",
            "    Error(Nil) -> Error(Nil)",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with(
        "Expected the case that works and the case that fails to pass",
      )
    }),
    it("counts each && and each || as a path", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn is_open(shop: Shop) -> Bool {",
            "  shop.open && shop.staffed || shop.online",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn is_open",
          message: "is_open has 3 paths and does more than route, the most is 2: move the condition at line 2 into a function of its own",
        ),
      ])
      |> or_fail_with("Expected two operators to add two paths")
    }),
    it("counts the branches of a case inside an anonymous function", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn get_names(users: List(User)) -> List(String) {",
            "  map(users, fn(user) {",
            "    case user.name {",
            "      \"\" -> \"none\"",
            "      \"admin\" -> \"root\"",
            "      name -> name",
            "    }",
            "  })",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn get_names",
          message: "get_names has 3 paths and does more than route, the most is 2: move the case at line 3 into a function of its own",
        ),
      ])
      |> or_fail_with("Expected the anonymous function to count")
    }),
    it("counts a branch with steps as work, not as routing", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_days(days: Int) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    1 -> \"Tomorrow\"",
            "    _ -> {",
            "      let text = to_text(days)",
            "      text <> \" days\"",
            "    }",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn format_days",
          message: "format_days has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
        ),
      ])
      |> or_fail_with(
        "Expected a block with steps to make the function do work",
      )
    }),
    it("counts a branch with a case as work, not as routing", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_days(days: Int, short: Bool) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    _ -> case short {",
            "      True -> \"Later\"",
            "      False -> \"Some day\"",
            "    }",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn format_days",
          message: "format_days has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
        ),
      ])
      |> or_fail_with("Expected an inner case to make the function do work")
    }),
    it("counts a case with a condition in its subject as work", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn format_state(open: Bool, staffed: Bool) -> String {",
            "  case open && staffed {",
            "    True -> \"Open\"",
            "    False -> \"Closed\"",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, few_paths(max_paths: 2))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn format_state",
          message: "format_state has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
        ),
      ])
      |> or_fail_with(
        "Expected a condition in the subject to make the function do work",
      )
    }),
  ])
}
