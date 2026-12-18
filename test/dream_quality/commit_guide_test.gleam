//// The outputs of the guide of commit messages: each step of the
//// standards of the shop runs `message` on the message of the guide, and
//// the output must be the file in test/snippets/output.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  type ShopCommitStep, GuidanceStep, ShopCommitStandards, TemplateStep,
  TitleStep, run_in_vm,
}
import fixtures/git_branches.{run_git, start_repository}
import fixtures/packages.{create_package_with}
import fixtures/rule_examples.{get_shown_report}
import gleam/list.{each}
import gleam/string.{contains, replace}
import simplifile.{read}

pub fn tests() {
  describe("the guide of commit messages", [
    group("the output of each step", [
      it("reports each wrong part of the title at step 1", fn() {
        // Act
        let output =
          run_step("title", message: "shop_bad_title", step: TitleStep)

        // Assert
        output
        |> should
        |> be_equal(get_shown_report("shop_commit_title", 1))
        |> or_fail_with("Expected shop_commit_title.txt with exit code 1")
      }),
      it("reports the sections of the template at step 2", fn() {
        // Act
        let output =
          run_step("template", message: "shop_bad_sections", step: TemplateStep)

        // Assert
        output
        |> should
        |> be_equal(get_shown_report("shop_commit_template", 1))
        |> or_fail_with("Expected shop_commit_template.txt with exit code 1")
      }),
      it("prints the guidance of the team at step 3", fn() {
        // Act
        let output =
          run_step("guidance", message: "shop_guided", step: GuidanceStep)

        // Assert
        output
        |> should
        |> be_equal(get_shown_report("shop_commit_guidance", 1))
        |> or_fail_with("Expected shop_commit_guidance.txt with exit code 1")
      }),
      it("passes the message of the guide that has each part", fn() {
        // Act
        let output = run_step("good", message: "shop_good", step: GuidanceStep)

        // Assert
        output
        |> should
        |> be_equal(get_shown_report("shop_commit_good", 0))
        |> or_fail_with("Expected shop_commit_good.txt with exit code 0")
      }),
    ]),
    group("the commits that Git writes", [
      it("reports a commit of the branch that has no section", fn() {
        // Arrange
        let root = start_branch("nosection")

        // Act
        let output =
          check_branch(root, steps: [
            [
              "commit",
              "--quiet",
              "--allow-empty",
              "--message",
              "fix(cart): keep the total",
            ],
          ])

        // Assert
        #(
          output.0,
          contains(
            output.1,
            "[Git.CommitSections] the text has no line \"## Why\"",
          ),
        )
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the report of the commits of the branch")
      }),
      it(
        "passes a commit whose sections end with the trailer that Git adds",
        fn() {
          // Arrange
          let root = start_branch("signed")

          // Act
          let output =
            check_branch(root, steps: [
              [
                "commit",
                "--quiet",
                "--allow-empty",
                "--signoff",
                "--message",
                "fix(cart): keep the total\n\n## Why\n- the total changed\n\n## What\n- round it one time",
              ],
            ])

          // Assert
          output
          |> should
          |> be_equal(#(0, "No problems."))
          |> or_fail_with("Expected the report of the commits of the branch")
        },
      ),
      it("gives no report for a merge commit that Git writes", fn() {
        // Arrange
        let root = start_branch("merge")

        // Act
        let output =
          check_branch(root, steps: [
            ["checkout", "--quiet", "-b", "side"],
            [
              "commit",
              "--quiet",
              "--allow-empty",
              "--message",
              "fix(cart): keep the total\n\n## Why\n- the total changed\n\n## What\n- round it one time",
            ],
            ["checkout", "--quiet", "feature/cart"],
            [
              "commit",
              "--quiet",
              "--allow-empty",
              "--message",
              "fix(cart): keep the total\n\n## Why\n- the total changed\n\n## What\n- round it one time",
            ],
            ["merge", "--quiet", "--no-ff", "--no-edit", "side"],
          ])

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected the report of the commits of the branch")
      }),
      it("gives no report for a revert that Git writes", fn() {
        // Arrange
        let root = start_branch("revert")

        // Act
        let output =
          check_branch(root, steps: [
            ["mv", "README.md", "READ.md"],
            [
              "commit",
              "--quiet",
              "--message",
              "fix(cart): keep the total\n\n## Why\n- the total changed\n\n## What\n- round it one time",
            ],
            ["revert", "--quiet", "--no-edit", "HEAD"],
          ])

        // Assert
        output
        |> should
        |> be_equal(#(0, "No problems."))
        |> or_fail_with("Expected the report of the commits of the branch")
      }),
    ]),
  ])
}

/// Runs `message` with the standards of the step on the message file of
/// the guide, in a repository with `commit.cleanup` set to `scissors`, as
/// the guide says, and gives the exit code and the output.
fn run_step(
  name: String,
  message message: String,
  step step: ShopCommitStep,
) -> Result(#(Int, String), simplifile.FileError) {
  let assert Ok(text) = read("test/snippets/messages/" <> message <> ".txt")
  let root =
    create_package_with("shop-commit-" <> name, [
      #("README.md", "# Shop\n"),
      #("msg.txt", text),
    ])
  start_repository(root)
  run_git(root, ["config", "commit.cleanup", "scissors"])
  let outcome =
    run_in_vm(
      arguments: ["message", root <> "/msg.txt"],
      standards: ShopCommitStandards(step:, root:),
    )
  Ok(#(outcome.exit_code, replace(outcome.output, root <> "/", "")))
}

/// A package in a repository that keeps the headings, on the branch
/// feature/cart.
fn start_branch(name: String) -> String {
  let root =
    create_package_with("shop-branch-" <> name, [
      #("README.md", "# Shop\n"),
      #(
        "src/shop.gleam",
        "//// The shop.\n\npub fn get_price() -> Int {\n  1\n}\n",
      ),
    ])
  start_repository(root)
  run_git(root, ["config", "commit.cleanup", "scissors"])
  run_git(root, ["checkout", "--quiet", "-b", "feature/cart"])
  root
}

/// Runs the Git steps, then checks the commits of the branch with the
/// standards of step 2 of the guide.
fn check_branch(
  root: String,
  steps steps: List(List(String)),
) -> #(Int, String) {
  each(steps, run_git(root, _))
  let outcome =
    run_in_vm(
      arguments: [],
      standards: ShopCommitStandards(step: TemplateStep, root:),
    )
  #(outcome.exit_code, replace(outcome.output, root <> "/", ""))
}
