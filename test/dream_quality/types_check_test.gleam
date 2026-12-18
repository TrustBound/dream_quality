//// `check` and a full run in a branch with a rule that reads types: the
//// old side gets its own export of the commit where the branch began, and
//// only when a problem must be judged.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  BaselineStandards, Printed, TypedBaselineStandards, run_in_vm,
}
import fixtures/git_branches.{commit_all, start_branch}
import fixtures/init_folders.{save_nested}
import fixtures/projects.{
  create_package_toml, create_package_with, start_repository,
}
import gleam/string.{contains}
import simplifile.{delete, read, write}

/// A module with no problem of the rules that read types.
const good_source = "pub fn charge() -> Int {\n  1\n}\n"

/// A module with one problem of `Api.NoTextError`, in `fn charge`.
const text_error_source =
  "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n"

/// A second function with one problem of `Api.NoTextError`.
const refund_source = "\npub fn refund() -> Result(Int, String) {\n  Ok(2)\n}\n"

/// A module with one problem of `Lint.NoNestedCase`, a rule that reads no
/// types.
const nested_source =
  "pub fn price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n"

/// The same function with no problem.
const flat_source =
  "pub fn price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n"

/// A second function with no problem.
const price_source = "\npub fn price() -> Int {\n  2\n}\n"

/// A module that parses and does not compile.
const mismatch_source = "pub fn total() -> Int {\n  \"one\"\n}\n"

/// A module that does not parse.
const unparsed_source = "pub fn total( -> Int {\n"

/// A package named `shop` with these files and an up-to-date baseline,
/// then a Git repository with one commit.
fn create_shop(folder: String, files: List(#(String, String))) -> String {
  let root =
    create_package_with(folder, [#("src/shop.gleam", good_source), ..files])
  create_package_toml(root, name: "shop")
  let _ = run_in_vm(arguments: [], standards: TypedBaselineStandards(root:))
  start_repository(root)
  root
}

/// Saves these files, commits them, and starts the branch `feature`.
fn start_feature(root: String, files: List(#(String, String))) -> Nil {
  save_all(root, files)
  commit_all(root)
  start_branch(root, "feature")
}

/// Saves these files and commits them on the branch.
fn commit_files(root: String, files: List(#(String, String))) -> Nil {
  save_all(root, files)
  commit_all(root)
}

fn save_all(root: String, files: List(#(String, String))) -> Nil {
  case files {
    [] -> Nil
    [#(path, text), ..rest] -> {
      save_nested(root <> "/" <> path, text)
      save_all(root, rest)
    }
  }
}

pub fn tests() -> TestSuite {
  describe("check with a rule that reads types", [
    it("passes a problem of the base branch in a file that changed", fn() {
      // Arrange
      let root = create_shop("typed_old", [])
      start_feature(root, [#("src/shop.gleam", text_error_source)])
      commit_files(root, [
        #("src/shop.gleam", text_error_source <> price_source),
      ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["check"],
          standards: TypedBaselineStandards(root:),
        )

      let _ = delete(root)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Before this branch: 1 problem of Api.NoTextError with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected the problem of main to pass")
    }),
    it("fails a problem that the branch added", fn() {
      // Arrange
      let root = create_shop("typed_new", [])
      start_feature(root, [#("src/shop.gleam", text_error_source)])
      commit_files(root, [
        #("src/shop.gleam", text_error_source <> refund_source),
      ])

      // Act
      let outcome =
        run_in_vm(
          arguments: ["check"],
          standards: TypedBaselineStandards(root:),
        )

      let _ = delete(root)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 1,
        output: "Api.NoTextError, 1 error\nbuild/test-cli-typed_new/src/shop.gleam:5:1: [Api.NoTextError] refund returns a Result with a String error: give the error a type with one constructor for each case\n\nBefore this branch: 1 problem of Api.NoTextError with no line in the baseline. They do not fail this branch.\n1 problem. standards_baseline/rules.jsonl is up to date.",
        errors: "",
      ))
      |> or_fail_with("Expected the new problem to fail")
    }),
    it(
      "passes a problem of the base branch that came back after a repair",
      fn() {
        // Arrange
        let root = create_shop("typed_back", [])
        start_feature(root, [#("src/shop.gleam", text_error_source)])
        commit_files(root, [#("src/shop.gleam", good_source)])
        commit_files(root, [#("src/shop.gleam", text_error_source)])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Before this branch: 1 problem of Api.NoTextError with no line in the baseline. They do not fail this branch.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the old problem to pass")
      },
    ),
    it(
      "fails a function that a moved type made wrong in a file that did not change",
      fn() {
        // Arrange
        let root =
          create_shop("typed_moved", [
            #(
              "src/shop/order.gleam",
              "pub type Order {\n  Order(total: Int)\n}\n\npub fn create(total: Int) -> Order {\n  Order(total:)\n}\n",
            ),
          ])
        start_feature(root, [
          #(
            "src/shop.gleam",
            "import shop/order.{type Order}\n\npub fn open() -> Order {\n  order.create(0)\n}\n",
          ),
        ])
        commit_files(root, [
          #(
            "src/shop/internal/kind.gleam",
            "pub type Order {\n  Order(total: Int)\n}\n",
          ),
          #(
            "src/shop/order.gleam",
            "import shop/internal/kind\n\npub type Order =\n  kind.Order\n\npub fn create(total: Int) -> Order {\n  kind.Order(total:)\n}\n",
          ),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 1,
          output: "Api.NoHiddenType, 3 errors\nbuild/test-cli-typed_moved/src/shop.gleam:3:1: [Api.NoHiddenType] open shows the hidden type shop/internal/kind.Order: declare the type in a public module, or keep the item out of the public API\nbuild/test-cli-typed_moved/src/shop/order.gleam:3:1: [Api.NoHiddenType] the type alias Order shows the hidden type shop/internal/kind.Order: declare the type in a public module, or keep the item out of the public API\nbuild/test-cli-typed_moved/src/shop/order.gleam:6:1: [Api.NoHiddenType] create shows the hidden type shop/internal/kind.Order: declare the type in a public module, or keep the item out of the public API\n\n3 problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the problem in the file that did not change")
      },
    ),
    it(
      "stops for a problem with no line when the base branch does not compile",
      fn() {
        // Arrange
        let root = create_shop("typed_broken", [])
        start_feature(root, [#("src/total.gleam", mismatch_source)])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/shop.gleam", text_error_source),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "the same rules stop on the commit where the branch began: gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error: Type mismatch at src/total.gleam:2:3\n\nApi.NoTextError, 1 error\nbuild/test-cli-typed_broken/src/shop.gleam:1:1: [Api.NoTextError] charge returns a Result with a String error: give the error a type with one constructor for each case\n\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 1 problem.",
          errors: "",
        ))
        |> or_fail_with("Expected the run to stop and name the old commit")
      },
    ),
    it(
      "passes a branch with no problem when the base branch does not compile",
      fn() {
        // Arrange
        let root = create_shop("typed_repair", [])
        start_feature(root, [#("src/total.gleam", mismatch_source)])
        commit_files(root, [#("src/total.gleam", good_source)])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "No problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the repair to pass")
      },
    ),
    it(
      "passes a full run with no problem when the base branch does not compile",
      fn() {
        // Arrange
        let root = create_shop("typed_full", [])
        start_feature(root, [#("src/total.gleam", mismatch_source)])
        commit_files(root, [#("src/total.gleam", good_source)])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: TypedBaselineStandards(root:))
        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "No problems. standards_baseline is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the full run to pass")
      },
    ),
    it(
      "passes a branch with no problem when a file of the base branch does not parse",
      fn() {
        // Arrange
        let root =
          create_package_with("typed_parse", [
            #("src/shop.gleam", "//// The shop.\n\n" <> good_source),
            #("README.md", "# Shop\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_feature(root, [#("src/total.gleam", unparsed_source)])
        commit_files(root, [
          #("src/total.gleam", "//// The total.\n\n" <> good_source),
        ])

        // Act
        let outcome =
          run_in_vm(arguments: ["check"], standards: BaselineStandards(root:))
        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Off: Lint.NoPanic\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the repair to pass")
      },
    ),
    it(
      "passes a repair of a start that does not parse when the run saves a log, and the log says why it has no numbers",
      fn() {
        // Arrange
        let root =
          create_package_with("typed_parse_log", [
            #("src/shop.gleam", "//// The shop.\n\n" <> good_source),
            #("README.md", "# Shop\n"),
          ])
        let _ = run_in_vm(arguments: [], standards: BaselineStandards(root:))
        start_repository(root)
        start_feature(root, [#("src/total.gleam", unparsed_source)])
        commit_files(root, [
          #("src/total.gleam", "//// The total.\n\n" <> good_source),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--save-result=" <> root <> "/run.sarif"],
            standards: BaselineStandards(root:),
          )
        let log = read(root <> "/run.sarif")
        let _ = delete(root)

        // Assert
        #(outcome.exit_code, case log {
          Ok(text) ->
            contains(
              text,
              "the same rules stop on the commit where the branch began: ",
            )
          Error(_) -> False
        })
        |> should
        |> be_equal(#(0, True))
        |> or_fail_with(
          "Expected the repair to pass, and the reason in the log",
        )
      },
    ),
    it(
      "says that the rules that read types stop at the start, when --numbers asks for its numbers",
      fn() {
        // Arrange
        let root =
          create_shop("typed_back_numbers", [
            #("src/shop.gleam", text_error_source),
          ])
        record_rule(root, "Api.NoTextError")
        start_feature(root, [
          #("src/shop.gleam", good_source),
          #("src/total.gleam", mismatch_source),
        ])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/shop.gleam", text_error_source),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check", "--numbers"],
            standards: TypedBaselineStandards(root:),
          )
        let _ = delete(root)

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "No comparison with the commit where the branch began: the rules that read types stop on the commit where the branch began: gleam export package-interface stopped",
        )
        |> or_fail_with("Expected the reason to name the rules that read types")
      },
    ),
    it(
      "passes a problem with its line that came back when the base branch does not compile, and says why",
      fn() {
        // Arrange
        let root =
          create_shop("typed_back_broken", [
            #("src/shop.gleam", text_error_source),
          ])
        record_rule(root, "Api.NoTextError")
        start_feature(root, [
          #("src/shop.gleam", good_source),
          #("src/total.gleam", mismatch_source),
        ])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/shop.gleam", text_error_source),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 0,
          output: "Baseline: 1 problem in 1 file\nThe rules that read types were not compared with the commit where the branch began, so each of their problems that has its line counts as old. At that commit, gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error: Type mismatch at src/total.gleam:2:3.\nNo problems. standards_baseline/rules.jsonl is up to date.",
          errors: "",
        ))
        |> or_fail_with("Expected the repair to pass, with the note")
      },
    ),
    it(
      "gives back the SARIF log of a run that did not compare its types with the start",
      fn() {
        // Arrange
        let root =
          create_shop("typed_back_sarif", [
            #("src/shop.gleam", text_error_source),
          ])
        record_rule(root, "Api.NoTextError")
        start_feature(root, [
          #("src/shop.gleam", good_source),
          #("src/total.gleam", mismatch_source),
        ])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/shop.gleam", text_error_source),
        ])
        let saved =
          run_in_vm(
            arguments: ["check", "--reporter=sarif"],
            standards: TypedBaselineStandards(root:),
          )
        let file = root <> "-run.sarif"
        let _ = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file, "--reporter=sarif"],
            standards: TypedBaselineStandards(root:),
          )
        let _ = delete(root)
        let _ = delete(file)

        // Assert
        #(
          contains(saved.output, "\"state\":\"types_not_compared\""),
          outcome.output == saved.output,
        )
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with(
          "Expected the state of types that were not compared, and the same log from report",
        )
      },
    ),
    it(
      "passes a full run with a problem with its line when the base branch does not compile, and says why",
      fn() {
        // Arrange
        let root =
          create_shop("typed_back_full", [
            #("src/shop.gleam", text_error_source),
          ])
        record_rule(root, "Api.NoTextError")
        start_feature(root, [
          #("src/shop.gleam", good_source),
          #("src/total.gleam", mismatch_source),
        ])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/shop.gleam", text_error_source),
        ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: TypedBaselineStandards(root:))

        let _ = delete(root)

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "At that commit, gleam export package-interface stopped with exit code 1",
          ),
        )
        |> should
        |> be_equal(#(0, True))
        |> or_fail_with("Expected the full run to pass, with the note")
      },
    ),
    it(
      "still fails a problem that came back of a rule that reads no types when the base branch does not compile",
      fn() {
        // Arrange
        let root =
          create_shop("typed_untyped_back", [
            #("src/price.gleam", nested_source),
          ])
        record_rule(root, "Lint.NoNestedCase")
        start_feature(root, [
          #("src/price.gleam", flat_source),
          #("src/total.gleam", mismatch_source),
        ])
        commit_files(root, [
          #("src/total.gleam", good_source),
          #("src/price.gleam", nested_source),
        ])

        // Act
        let outcome =
          run_in_vm(
            arguments: ["check"],
            standards: TypedBaselineStandards(root:),
          )

        let _ = delete(root)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected the problem that came back to fail")
      },
    ),
  ])
}

/// Writes the line of each problem of `rule`, then the rest of the
/// baseline with a full run.
fn record_rule(root: String, rule: String) -> Nil {
  let _ =
    run_in_vm(
      arguments: ["baseline", "record", rule],
      standards: TypedBaselineStandards(root:),
    )
  let _ = run_in_vm(arguments: [], standards: TypedBaselineStandards(root:))
  Nil
}
