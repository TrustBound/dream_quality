//// The title and body rules, and the correct example of standard 12.1, on
//// commits that Git writes, through the real command.

import dream_quality.{
  BranchName, Commit, FixupCommit, MergeCommit, PullRequest, get_message_kinds,
  is_repository_check, set_message_kinds,
}
import dream_quality/rules/git.{create_forbidden_paths, forbidden_files}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  type TestStandards, BodyRulesStandards, KindsPackageStandards, KindsStandards,
  SquashStandards, StandardCommitStandards, TitleRulesStandards, run_in_vm,
}
import fixtures/git_branches.{run_git}
import fixtures/projects.{create_package_with, start_repository}
import fixtures/rule_examples.{load_shown_report}
import gleam/list.{each}
import gleam/string.{contains, replace}
import simplifile.{write}

/// The correct example of a commit in standard 12.1.
const standard_example =
  "fix(DRM-123): keep the folder's excludes when a rule sets only severity

## Why This Change Was Made
- A user who set one severity got offenses in files that they had excluded.

## What Was Changed
- setting_exclude uses the folder's list when the rule has none of its own.

## Note to Future Engineer
- An empty list on a rule means \"not set\"."

const long_line =
  "Round the total one time, after the coupon, so that the cart and the receipt agree."

pub fn tests() -> TestSuite {
  describe("the commit rules on commits that Git writes", [
    group("the title rules", [
      it("passes a commit whose title has the form of the team", fn() {
        // Act
        let output =
          check_commits("title-pass", TitleRulesStandards, messages: [
            "[cart] Fix the total",
          ])

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected no problem")
      }),
      it("reports the pattern, the length and the end of a commit title", fn() {
        // Act
        let output =
          check_commits("title-fail", TitleRulesStandards, messages: [
            "cart: fix the total of the cart when a coupon is gone again.",
          ])

        // Assert
        #(
          output.0,
          contains(output.1, "[Git.TitlePattern] the title does not match"),
          contains(output.1, "[Git.TitleLength] the title has 60 characters"),
          contains(output.1, "[Git.TitleEnd] the title ends with ."),
        )
        |> should
        |> be_equal(#(1, True, True, True))
        |> or_fail_with("Expected the three problems of the commit")
      }),
      it("gives no report for a merge commit that Git writes", fn() {
        // Arrange
        let root = start_branch("title-merge")
        commit(root, "[cart] Fix the total")
        run_git(root, ["checkout", "--quiet", "-b", "coupon"])
        commit(root, "[cart] Add the coupon")
        run_git(root, ["checkout", "--quiet", "feature/cart"])

        // Act
        run_git(root, ["merge", "--quiet", "--no-ff", "--no-edit", "coupon"])
        let output = check(root, TitleRulesStandards(root:))

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected no report for the merge of Git")
      }),
      it("shows the report of the docs for the message of a hook", fn() {
        // Act
        let output =
          check_message(
            "title-docs",
            TitleRulesStandards,
            text: "cart: fix the total of the cart when a coupon is gone again.\n",
          )

        // Assert
        Ok(output)
        |> should
        |> be_equal(load_shown_report("title_rules", 1))
        |> or_fail_with("Expected title_rules.txt with exit code 1")
      }),
    ]),
    group("the body rules", [
      it("passes a body with its footer, and the trailer of --signoff", fn() {
        // Arrange
        let root = start_branch("body-pass")

        // Act
        run_git(root, [
          "commit", "--quiet", "--allow-empty", "--signoff", "--message",
          "fix: keep the total\n\nRound it one time.\n\nRefs: #12",
        ])
        let output = check(root, BodyRulesStandards(root:))

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected no problem")
      }),
      it("reports text right below the title", fn() {
        // Act
        let output =
          check_commits("body-below", BodyRulesStandards, messages: [
            "fix: keep the total\nRound it one time.\n\nRefs: #12",
          ])

        // Assert
        #(output.0, contains(output.1, "[Git.BlankLineAfterTitle]"))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the empty line")
      }),
      it("reports a line of the body that is too long", fn() {
        // Act
        let output =
          check_commits("body-long", BodyRulesStandards, messages: [
            "fix: keep the total\n\n" <> long_line <> "\n\nRefs: #12",
          ])

        // Assert
        #(output.0, contains(output.1, "[Git.BodyLineLength]"))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the long line")
      }),
      it("reports a commit with no footer Refs", fn() {
        // Act
        let output =
          check_commits("body-refs", BodyRulesStandards, messages: [
            "fix: keep the total\n\nRound it one time.",
          ])

        // Assert
        #(output.0, contains(output.1, "[Git.RequiredFooter]"))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the missing footer")
      }),
      it("reports a breaking title with no footer BREAKING CHANGE", fn() {
        // Act
        let output =
          check_commits("body-breaking", BodyRulesStandards, messages: [
            "feat!: drop the old total\n\nRefs: #12",
          ])

        // Assert
        #(output.0, contains(output.1, "[Git.BreakingChangeFooter]"))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the breaking footer")
      }),
      it("passes a breaking title with the footer BREAKING CHANGE", fn() {
        // Act
        let output =
          check_commits("body-breaking-pass", BodyRulesStandards, messages: [
            "feat!: drop the old total\n\nRefs: #12\nBREAKING CHANGE: the total is gone",
          ])

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected no problem")
      }),
      it("shows the report of the docs for the message of a hook", fn() {
        // Act
        let output =
          check_message(
            "body-docs",
            BodyRulesStandards,
            text: "feat(api)!: drop the v1 routes\nThe v1 routes are gone, and each client of them must move to the v2 routes now.\n",
          )

        // Assert
        Ok(output)
        |> should
        |> be_equal(load_shown_report("body_rules", 1))
        |> or_fail_with("Expected body_rules.txt with exit code 1")
      }),
    ]),
    group("the kinds of message of a rule", [
      it("reports the title of a pull request with its better title", fn() {
        // Act
        let output =
          check_pull_request(
            "kinds-pr-bad",
            SquashStandards,
            title: "Feat(cart): add the coupon",
            reporter: "terminal",
          )

        // Assert
        Ok(output)
        |> should
        |> be_equal(load_shown_report("squash_title", 1))
        |> or_fail_with("Expected squash_title.txt with exit code 1")
      }),
      it("passes the correct title of a pull request", fn() {
        // Act
        let output =
          check_pull_request(
            "kinds-pr-good",
            SquashStandards,
            title: "feat(cart): add the coupon",
            reporter: "terminal",
          )

        // Assert
        #(output.0, contains(output.1, "[Git.CommitTitle]"))
        |> should
        |> be_equal(#(0, False))
        |> or_fail_with("Expected no problem of the title")
      }),
      it("still reports the title of a commit in the hook", fn() {
        // Act
        let output =
          check_message(
            "kinds-hook",
            SquashStandards,
            text: "Feat(cart): add the coupon\n",
          )

        // Assert
        #(
          output.0,
          contains(
            output.1,
            "commit message:1:1: [Git.CommitTitle] the type Feat is not one of feat, fix\n  Better: feat(cart): add the coupon",
          ),
        )
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem and the better title")
      }),
      it(
        "says nothing about a commit when the rule reads pull requests only",
        fn() {
          // Act
          let output =
            check_commits(
              "kinds-pr-only",
              KindsStandards(_, [PullRequest]),
              messages: [
                "Feat(cart): add the coupon",
              ],
            )

          // Assert
          #(output.0, contains(output.1, "[Git.CommitTitle]"))
          |> should
          |> be_equal(#(0, False))
          |> or_fail_with("Expected no problem for the commit")
        },
      ),
      it("stops a run whose rule reads no kind of message", fn() {
        // Act
        let output =
          check_commits("kinds-none", KindsStandards(_, []), messages: [
            "feat(cart): add the coupon",
          ])

        // Assert
        #(
          output.0,
          contains(
            output.1,
            "Git.CommitTitle reads no kind of message, so it checks nothing: give set_message_kinds a kind, such as [Commit]",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the run to stop and name the rule")
      }),
      it("names the new kinds as a change of the rule of the package", fn() {
        // Act
        let output =
          check_commits(
            "kinds-package",
            KindsPackageStandards(_, [Commit, PullRequest]),
            messages: [
              "feat(cart): add the coupon",
            ],
          )

        // Assert
        #(
          output.0,
          contains(
            output.1,
            "Changed: Git.CommitTitle (kinds: commit -> commit pull_request)",
          ),
        )
        |> should
        |> be_equal(#(0, True))
        |> or_fail_with("Expected the change of the kinds and no other")
      }),
      it("names each kind of message in the change of the kinds", fn() {
        // Act
        let output =
          check_commits(
            "kinds-package-all",
            KindsPackageStandards(_, [
              Commit,
              MergeCommit,
              FixupCommit,
              BranchName,
              PullRequest,
            ]),
            messages: ["feat(cart): add the coupon"],
          )

        // Assert
        contains(
          output.1,
          "kinds: commit -> commit merge_commit fixup_commit branch_name pull_request",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the name of each of the five kinds")
      }),
      it("gives the agent reporter the better title", fn() {
        // Act
        let output =
          check_pull_request(
            "kinds-pr-agent",
            SquashStandards,
            title: "Feat(cart): add the coupon",
            reporter: "agent",
          )

        // Assert
        contains(
          output.1,
          "the type Feat is not one of feat, fix\n  code: Feat(cart): add the coupon\n  better: feat(cart): add the coupon\n",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the better line below the problem")
      }),
      it("gives the GitHub reporter the better title in the summary", fn() {
        // Act
        let output =
          check_pull_request(
            "kinds-pr-github",
            SquashStandards,
            title: "Feat(cart): add the coupon",
            reporter: "github",
          )

        // Assert
        contains(
          output.1,
          "fix</code> Better: <code>feat\\\\(cart\\\\)\\\\: add the coupon</code>",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the better title after the message")
      }),
      it("lists the kinds of the rule in the final settings", fn() {
        // Arrange
        let root = start_branch("kinds-config")
        commit(root, "feat(cart): add the coupon")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--config"],
            standards: KindsPackageStandards(root:, kinds: [Commit, PullRequest]),
          )

        // Assert
        contains(
          outcome.output,
          "  Git.CommitTitle from shop_commits: severity error, kinds commit pull_request (the package has commit), ",
        )
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the kinds and the kinds of the package")
      }),
      it("leaves a rule that reads no message as it is", fn() {
        // Arrange
        let rule =
          forbidden_files(create_forbidden_paths(patterns: ["**/.env"]))

        // Act
        let changed = set_message_kinds(rule, [Commit])

        // Assert
        #(get_message_kinds(changed), is_repository_check(changed))
        |> should
        |> be_equal(#([], True))
        |> or_fail_with("Expected no kinds and the check of the repository")
      }),
      it("keeps the kinds in a saved run and in report", fn() {
        // Arrange
        let root = start_branch("kinds-saved")
        commit(root, "feat(cart): add the coupon")
        let standards = KindsStandards(root:, kinds: [Commit, PullRequest])
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "-run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let shown =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        #(
          contains(
            saved.output,
            "\"messageKinds\":[\"commit\",\"pull_request\"]",
          ),
          shown.output == saved.output,
        )
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected both kinds in the log and the same log back")
      }),
    ]),
    group("the correct example of the standard", [
      it("passes the correct example of a commit in standard 12.1", fn() {
        // Act
        let output =
          check_commits("standard-pass", StandardCommitStandards, messages: [
            standard_example,
          ])

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected no problem for the example of the standard")
      }),
      it(
        "passes the example of the standard with the trailer of --signoff",
        fn() {
          // Arrange
          let root = start_branch("standard-signoff")

          // Act
          run_git(root, [
            "commit", "--quiet", "--allow-empty", "--signoff", "--message",
            standard_example,
          ])
          let output = check(root, StandardCommitStandards(root:))

          // Assert
          output
          |> should
          |> be_equal(#(0, "No problems."))
          |> or_fail_with("Expected no problem for the signed example")
        },
      ),
      it("reports the example of the standard with no sections", fn() {
        // Act
        let output =
          check_commits("standard-fail", StandardCommitStandards, messages: [
            "fix(DRM-123): keep the folder's excludes when a rule sets only severity",
          ])

        // Assert
        #(output.0, contains(output.1, "[Git.CommitSections]"))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the rules of the standard to read the commit")
      }),
    ]),
  ])
}

/// A package in a repository, on the branch feature/cart.
fn start_branch(name: String) -> String {
  let root =
    create_package_with("commit-rules-" <> name, [
      #("README.md", "# Shop\n"),
      #(
        "src/shop.gleam",
        "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
      ),
    ])
  start_repository(root)
  run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
  root
}

fn commit(root: String, message: String) -> Nil {
  run_git(root, ["commit", "--quiet", "--allow-empty", "--message", message])
}

/// Makes each commit on a new branch, then runs the full run on the
/// commits of the branch.
fn check_commits(
  name: String,
  standards: fn(String) -> TestStandards,
  messages messages: List(String),
) -> #(Int, String) {
  let root = start_branch(name)
  each(messages, commit(root, _))
  check(root, standards(root))
}

fn check(root: String, standards: TestStandards) -> #(Int, String) {
  let outcome = run_in_vm(arguments: [], standards:)
  #(outcome.exit_code, replace(outcome.output, root <> "/", ""))
}

/// Runs the word `message` on the text, as the hook of a commit does.
fn check_message(
  name: String,
  standards: fn(String) -> TestStandards,
  text text: String,
) -> #(Int, String) {
  let root = start_branch(name)
  let file = root <> "/msg.txt"
  let assert Ok(Nil) = write(file, text)
  let outcome =
    run_in_vm(arguments: ["message", file], standards: standards(root))
  #(outcome.exit_code, replace(outcome.output, root <> "/", ""))
}

/// Runs the full run with a pull request file that has this title, as CI
/// does for a team that squashes.
fn check_pull_request(
  name: String,
  standards: fn(String) -> TestStandards,
  title title: String,
  reporter reporter: String,
) -> #(Int, String) {
  let root = start_branch(name)
  let file = root <> "/pull_request.json"
  let assert Ok(Nil) =
    write(file, "{\"title\": \"" <> title <> "\", \"body\": \"\"}")
  let outcome =
    run_in_vm(
      arguments: [
        "--pull-request=" <> file,
        "--branch=feature/cart",
        "--reporter=" <> reporter,
      ],
      standards: standards(root),
    )
  #(outcome.exit_code, replace(outcome.output, root <> "/", ""))
}
