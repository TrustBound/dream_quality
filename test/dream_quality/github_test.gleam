//// The `github` reporter: the requests of a check run, with at most 50
//// annotations each, a summary under the limit of GitHub, escaped text,
//// and paths from the root of the repository.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  BaselineStandards, EveryLineRule, MessageRule, MissingFilesRule, NoNestedCase,
  RootedStandards, ShowAllStandards, WarnLineRule, run_in_vm, run_in_vm_at,
}
import fixtures/git_branches.{start_branch}
import fixtures/init_folders.{save_nested}
import fixtures/packages.{get_current_directory}
import fixtures/projects.{create_package_with, start_repository}
import gleam/bit_array.{byte_size, from_string}
import gleam/dynamic/decode.{at, list, string}
import gleam/json.{parse}
import gleam/list.{all, length, map}
import gleam/result
import gleam/string.{contains, repeat}
import simplifile.{set_permissions_octal}

pub fn tests() -> TestSuite {
  describe("the github reporter", [
    group("all problems", [
      it(
        "shows a problem that the baseline holds as a notice with AllProblems",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-notice", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(
            outcome.output,
            list(at(
              ["output", "annotations"],
              list(at(["annotation_level"], string)),
            )),
          )
          |> should
          |> be_equal(Ok([["notice"]]))
          |> or_fail_with("Expected one notice")
        },
      ),
      it("shows no problem that the baseline holds with the default", fn() {
        // Arrange
        let root =
          create_package_with("gh-all-default", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--reporter=github"],
            standards: BaselineStandards(root:),
          )

        // Assert
        parse(
          outcome.output,
          list(at(
            ["output", "annotations"],
            list(at(["annotation_level"], string)),
          )),
        )
        |> should
        |> be_equal(Ok([[]]))
        |> or_fail_with("Expected no annotation")
      }),
      it(
        "says why a problem that the baseline holds does not fail the branch",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-reason", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(
            outcome.output,
            list(at(["output", "annotations"], list(at(["message"], string)))),
          )
          |> result.map(list.flatten)
          |> should
          |> be_equal(
            Ok([
              "case nested inside case, factor it into a helper The baseline holds it, so it does not fail this branch.",
            ]),
          )
          |> or_fail_with("Expected the message and the reason")
        },
      ),
      it(
        "gives success when only the baseline holds problems, with AllProblems",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-success", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(outcome.output, list(at(["conclusion"], string)))
          |> should
          |> be_equal(Ok(["success"]))
          |> or_fail_with("Expected success")
        },
      ),
      it(
        "lists a problem that the baseline holds in the summary with AllProblems",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-summary", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(outcome.output, list(at(["output", "summary"], string)))
          |> result.map(
            list.any(_, contains(
              _,
              "</code> The baseline holds it, so it does not fail this branch.",
            )),
          )
          |> should
          |> be_equal(Ok(True))
          |> or_fail_with("Expected the item with the reason")
        },
      ),
      it(
        "lists the new problem before the problem that the baseline holds",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-order", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(
            outcome.output,
            list(at(
              ["output", "annotations"],
              list(at(["annotation_level"], string)),
            )),
          )
          |> should
          |> be_equal(Ok([["failure", "notice"]]))
          |> or_fail_with("Expected the failure first, then the notice")
        },
      ),
      it(
        "says why an old problem with no line in the baseline does not fail the branch",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-all-old", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )
          let _ = run_in_vm(arguments: [], standards: ShowAllStandards(root:))
          save_nested(
            root <> "/src/shop.gleam",
            "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
          )
          start_repository(root)
          start_branch(root, "feature")
          save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check", "--reporter=github"],
              standards: ShowAllStandards(root:),
            )

          // Assert
          parse(
            outcome.output,
            list(at(["output", "annotations"], list(at(["message"], string)))),
          )
          |> result.map(list.flatten)
          |> result.map(
            list.any(_, contains(
              _,
              "It was there before this branch, with no line in the baseline, so it does not fail this branch.",
            )),
          )
          |> should
          |> be_equal(Ok(True))
          |> or_fail_with("Expected the reason of the old problem")
        },
      ),
    ]),
    group("the requests", [
      it("sends 50 problems in one request", fn() {
        // Arrange
        let root =
          create_package_with("gh-50", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 50)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(decode.dynamic))
        |> result.map(length)
        |> should
        |> be_equal(Ok(1))
        |> or_fail_with("Expected one request")
      }),
      it("sends 51 problems in two requests", fn() {
        // Arrange
        let root =
          create_package_with("gh-51", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 51)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(decode.dynamic))
        |> result.map(length)
        |> should
        |> be_equal(Ok(2))
        |> or_fail_with("Expected two requests")
      }),
      it("completes the check only in the last request", fn() {
        // Arrange
        let root =
          create_package_with("gh-status", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 51)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["status"], string)))
        |> should
        |> be_equal(Ok(["in_progress", "completed"]))
        |> or_fail_with("Expected the last request to complete the check")
      }),
      it("puts at most 50 annotations in each request", fn() {
        // Arrange
        let root =
          create_package_with("gh-chunks", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 120)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(["output", "annotations"], list(decode.dynamic))),
        )
        |> result.map(map(_, length))
        |> should
        |> be_equal(Ok([50, 50, 20]))
        |> or_fail_with("Expected 50, 50 and 20 annotations")
      }),
      it("gives the same summary in each request", fn() {
        // Arrange
        let root =
          create_package_with("gh-same", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 51)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(fn(summaries) { length(list.unique(summaries)) })
        |> should
        |> be_equal(Ok(1))
        |> or_fail_with("Expected one summary in both requests")
      }),
      it("gives success with no problems", fn() {
        // Arrange
        let root =
          create_package_with("gh-clean", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["conclusion"], string)))
        |> should
        |> be_equal(Ok(["success"]))
        |> or_fail_with("Expected success")
      }),
      it("gives failure with a problem", fn() {
        // Arrange
        let root =
          create_package_with("gh-failure", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 1)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["conclusion"], string)))
        |> should
        |> be_equal(Ok(["failure"]))
        |> or_fail_with("Expected failure")
      }),
      it("gives a warning as a warning", fn() {
        // Arrange
        let root =
          create_package_with("gh-warning", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards = RootedStandards(rules: [WarnLineRule(line: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(
            ["output", "annotations"],
            list(at(["annotation_level"], string)),
          )),
        )
        |> should
        |> be_equal(Ok([["warning"]]))
        |> or_fail_with("Expected the level warning")
      }),
      it("shows a file that does not parse as an annotation", fn() {
        // Arrange
        let root =
          create_package_with("gh-broken", [#("src/a.gleam", "pub fn {")])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(["output", "annotations"], list(at(["title"], string)))),
        )
        |> should
        |> be_equal(Ok([["The run stopped"]]))
        |> or_fail_with("Expected the file that does not parse")
      }),
    ]),
    group("the limit of the summary", [
      it("keeps the summary of 3,000 problems under 65,535 characters", fn() {
        // Arrange
        let root =
          create_package_with("gh-3000", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 3000)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(
          all(_, fn(summary) { byte_size(from_string(summary)) <= 65_535 }),
        )
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected each summary under the limit")
      }),
      it(
        "says how many problems the summary of 3,000 problems leaves out",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-left-out", [
              #("src/a.gleam", repeat("pub const a = 1\n", times: 3000)),
            ])
          let standards = RootedStandards(rules: [EveryLineRule], root:)

          // Act
          let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

          // Assert
          outcome.output
          |> should
          |> contain_string(
            " more are not in this list, because a summary has at most 65,535 characters.",
          )
          |> or_fail_with("Expected the count of the problems left out")
        },
      ),
      it("keeps every problem of 3,000 in the annotations", fn() {
        // Arrange
        let root =
          create_package_with("gh-all", [
            #("src/a.gleam", repeat("pub const a = 1\n", times: 3000)),
          ])
        let standards = RootedStandards(rules: [EveryLineRule], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(["output", "annotations"], list(decode.dynamic))),
        )
        |> result.map(fn(chunks) {
          list.fold(chunks, 0, fn(total, chunk) { total + length(chunk) })
        })
        |> should
        |> be_equal(Ok(3000))
        |> or_fail_with("Expected 3,000 annotations")
      }),
    ]),
    group("the text of the code", [
      it(
        "puts the text of a message in a code element with each HTML character escaped",
        fn() {
          // Arrange
          let root =
            create_package_with("gh-html", [
              #("src/a.gleam", "pub const a = 1\n"),
            ])
          let standards =
            RootedStandards(
              rules: [
                MessageRule(
                  message: "@octocat <b>x</b> [link](https://example.com) `tick` | *star* %0A ::error::",
                  why: "it matters",
                ),
              ],
              root:,
            )

          // Act
          let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

          // Assert
          parse(outcome.output, list(at(["output", "summary"], string)))
          |> result.map(list.any(_, contains(_, "<b>")))
          |> should
          |> be_equal(Ok(False))
          |> or_fail_with("Expected no HTML element of the message")
        },
      ),
      it("tells the problems that the base branch had with no line", fn() {
        // Arrange
        let root =
          create_package_with("gh-ck-old-problem", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: BaselineStandards(root:),
          )
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        save_nested(
          root <> "/src/shop.gleam",
          "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n\npub fn get_fee(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        )
        start_repository(root)
        start_branch(root, "feature")
        save_nested(root <> "/README.md", "# Shop\n\nThe prices.\n")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--reporter=github"],
            standards: BaselineStandards(root:),
          )

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(
          list.any(_, contains(
            _,
            "Before this branch: 1 problem with no line in the baseline",
          )),
        )
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the old problem in the summary")
      }),
      it("tells a stop that names no file in the summary", fn() {
        // Arrange
        let root =
          create_package_with("gh-no-rule", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--reporter=github"],
            standards: RootedStandards(rules: [], root:),
          )

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(
          list.any(_, contains(
            _,
            "- The run stopped: <code>No rule that checks the code",
          )),
        )
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the stop in the summary")
      }),
      it("escapes an ampersand in the summary", fn() {
        // Arrange
        let root =
          create_package_with("gh-ampersand", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--reporter=github"],
            standards: RootedStandards(
              rules: [MessageRule(message: "salt & pepper", why: "it matters")],
              root:,
            ),
          )

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(list.any(_, contains(_, "salt &amp; pepper")))
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the ampersand escaped")
      }),
      it("points a problem about a whole file at line 1", fn() {
        // Arrange
        let root =
          create_package_with("gh-whole-file-line", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards =
          RootedStandards(
            rules: [MissingFilesRule(wanted: ["NOTES.md"])],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(
            ["output", "annotations"],
            list(at(["start_line"], decode.int)),
          )),
        )
        |> should
        |> be_equal(Ok([[1]]))
        |> or_fail_with("Expected line 1 for a whole file")
      }),
      it("gives no column for a problem about a whole file", fn() {
        // Arrange
        let root =
          create_package_with("gh-whole-file", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards =
          RootedStandards(
            rules: [MissingFilesRule(wanted: ["NOTES.md"])],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        contains(outcome.output, "start_column")
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no column for a whole file")
      }),
      it("gives the line and the column of a file that does not parse", fn() {
        // Arrange
        let root =
          create_package_with("gh-broken-place", [
            #("src/a.gleam", "pub fn get() -> Int {\n  1 +\n}\n"),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        contains(outcome.output, "\"start_column\"")
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the column of the parse error")
      }),
      it("keeps an absolute path as it is", fn() {
        // Arrange
        let folder =
          create_package_with("gh-absolute", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let root = get_current_directory() <> "/" <> folder
        let standards =
          RootedStandards(
            rules: [MissingFilesRule(wanted: ["NOTES.md"])],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(["output", "annotations"], list(at(["path"], string)))),
        )
        |> should
        |> be_equal(Ok([[root <> "/NOTES.md"]]))
        |> or_fail_with("Expected the absolute path")
      }),
      it("points a file that cannot be read at line 1", fn() {
        // Arrange
        let root =
          create_package_with("gh-unreadable", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let assert Ok(Nil) =
          set_permissions_octal(root <> "/src/a.gleam", 0o000)
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        let _restored = set_permissions_octal(root <> "/src/a.gleam", 0o644)
        parse(
          outcome.output,
          list(at(
            ["output", "annotations"],
            list(at(["start_line"], decode.int)),
          )),
        )
        |> should
        |> be_equal(Ok([[1]]))
        |> or_fail_with("Expected line 1 for a file that cannot be read")
      }),
      it("escapes the mention of a person in the summary", fn() {
        // Arrange
        let root =
          create_package_with("gh-mention", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards =
          RootedStandards(
            rules: [
              MessageRule(
                message: "@octocat <b>x</b> [link](https://example.com) `tick` | *star* %0A ::error::",
                why: "it matters",
              ),
            ],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(
          list.any(_, contains(_, "<code>\\@octocat &lt;b&gt;x&lt;\\/b&gt;")),
        )
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the mention and the element escaped in code")
      }),
      it("keeps the message of an annotation as the rule wrote it", fn() {
        // Arrange
        let root =
          create_package_with("gh-raw", [#("src/a.gleam", "pub const a = 1\n")])
        let standards =
          RootedStandards(
            rules: [
              MessageRule(
                message: "@octocat <b>x</b> [link](https://example.com) `tick` | *star* %0A ::error::",
                why: "it matters",
              ),
            ],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(
          outcome.output,
          list(at(["output", "annotations"], list(at(["message"], string)))),
        )
        |> should
        |> be_equal(
          Ok([
            [
              "@octocat <b>x</b> [link](https://example.com) `tick` | *star* %0A ::error::",
            ],
          ]),
        )
        |> or_fail_with("Expected the message as JSON text")
      }),
      it("shows a line break of a message as a space in the summary", fn() {
        // Arrange
        let root =
          create_package_with("gh-break", [
            #("src/a.gleam", "pub const a = 1\n"),
          ])
        let standards =
          RootedStandards(
            rules: [
              MessageRule(
                message: "first
second",
                why: "it matters",
              ),
            ],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--reporter=github"], standards:)

        // Assert
        parse(outcome.output, list(at(["output", "summary"], string)))
        |> result.map(list.any(_, contains(_, "<code>first second</code>")))
        |> should
        |> be_equal(Ok(True))
        |> or_fail_with("Expected the line break as a space")
      }),
    ]),
    group("a package in a folder of its repository", [
      it(
        "gives the path of an annotation from the root of the repository",
        fn() {
          // Arrange
          let top =
            create_package_with("gh-folder", [
              #("one/gleam.toml", "name = \"one\"\n"),
              #("one/src/a.gleam", "pub const a = 1\n"),
            ])
          start_repository(top)
          let standards =
            RootedStandards(rules: [WarnLineRule(line: 1)], root: ".")

          // Act
          let outcome =
            run_in_vm_at(
              folder: top <> "/one",
              arguments: ["--reporter=github"],
              standards:,
            )

          // Assert
          parse(
            outcome.output,
            list(at(["output", "annotations"], list(at(["path"], string)))),
          )
          |> should
          |> be_equal(Ok([["one/src/a.gleam"]]))
          |> or_fail_with("Expected the path from the root of the repository")
        },
      ),
      it("gives the path of the summary from the root of the repository", fn() {
        // Arrange
        let top =
          create_package_with("gh-folder-summary", [
            #("one/gleam.toml", "name = \"one\"\n"),
            #("one/src/a.gleam", "pub const a = 1\n"),
          ])
        start_repository(top)
        let standards =
          RootedStandards(rules: [WarnLineRule(line: 1)], root: ".")

        // Act
        let outcome =
          run_in_vm_at(
            folder: top <> "/one",
            arguments: ["--reporter=github"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "<code>one\\\\/src\\\\/a\\\\.gleam\\\\:1\\\\:1</code>",
        )
        |> or_fail_with("Expected the path from the root of the repository")
      }),
      it(
        "gives the path of a SARIF result from the root of the repository",
        fn() {
          // Arrange
          let top =
            create_package_with("gh-folder-sarif", [
              #("one/gleam.toml", "name = \"one\"\n"),
              #("one/src/a.gleam", "pub const a = 1\n"),
            ])
          start_repository(top)
          let standards =
            RootedStandards(rules: [WarnLineRule(line: 1)], root: ".")

          // Act
          let outcome =
            run_in_vm_at(
              folder: top <> "/one",
              arguments: ["--reporter=sarif"],
              standards:,
            )

          // Assert
          parse(
            outcome.output,
            at(
              ["runs"],
              list(at(
                ["results"],
                list(at(
                  ["locations"],
                  list(at(
                    ["physicalLocation", "artifactLocation", "uri"],
                    string,
                  )),
                )),
              )),
            ),
          )
          |> should
          |> be_equal(Ok([[["one/src/a.gleam"]]]))
          |> or_fail_with("Expected the URI from the root of the repository")
        },
      ),
      it("shows the paths of the package again from a saved log", fn() {
        // Arrange
        let top =
          create_package_with("gh-folder-report", [
            #("one/gleam.toml", "name = \"one\"\n"),
            #("one/src/a.gleam", "pub const a = 1\n"),
          ])
        start_repository(top)
        let standards =
          RootedStandards(rules: [WarnLineRule(line: 1)], root: ".")

        // Act
        let shown =
          run_in_vm_at(folder: top <> "/one", arguments: [], standards:)
        let _saved =
          run_in_vm_at(
            folder: top <> "/one",
            arguments: ["--save-result=run.sarif"],
            standards:,
          )
        let outcome =
          run_in_vm_at(
            folder: top <> "/one",
            arguments: ["report", "run.sarif"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with(
          "Expected the paths of the package, as the run showed them",
        )
      }),
    ]),
  ])
}
