//// The comment lines of a commit message: a heading that the person typed
//// and that Git removes as a comment. The rule reports it as such only
//// when the tool knows that Git removes it, and asks at most one time.
//// The real commits show what Git does, and which process the tool finds
//// above it.

import dream_quality.{
  type Comments, Commit, EmptyLineBelowTitle, Message, SourceMessage,
  create_checked_comments, create_kept_comments, create_removed_comments,
  get_comment_lines, is_removed_by_git, no_comments, run_rules_on_messages,
}
import dream_quality/rules/git.{commit_sections, create_template}
import dream_test/matchers.{be_equal, be_false, be_true, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{GitRulesStandards, run_in_vm_with}
import fixtures/comment_hooks.{
  Direct, LoggedPs, OtherPs, ThroughShells, commit_and_show, run_steps,
}
import fixtures/doc_outputs.{load_expected}
import fixtures/git_branches.{run_git}
import fixtures/init_folders.{save_nested}
import fixtures/message_rules.{get_message}
import fixtures/projects.{
  create_comment_repository, create_package_with, start_repository,
}
import fixtures/stand_in_ps.{
  GitAbove, GitArgumentsFail, GitPastSteps, GitWithCleanup, GitWithNoArguments,
  JunkTable, TableFails, save_ps_stand_in,
}
import fixtures/valid_rules.{create_valid_rules}
import gleam/list.{each, last, map}
import gleam/option.{None}
import gleam/string.{contains, inspect, split, trim, trim_end}

/// A message with both headings, which Git removes as comments with the
/// cleanup strip.
const typed =
  "feat(cart): change the total\n\n## Why\n- It was wrong.\n\n## What\n- The sum.\n"

const why_removed =
  "the message has the line \"## Why\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again"

const what_removed =
  "the message has the line \"## What\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again"

const why_missing =
  "the text has no line \"## Why\": add the section with that heading"

pub fn tests() -> TestSuite {
  describe("the comment lines of a commit message", [
    group("the hook in the test process, with a stand-in for ps", [
      it(
        "reports the removed headings when Git is above the tool with no cleanup flag",
        fn() {
          // Arrange
          let environment =
            save_ps_stand_in("build/stand-in-ps/cl-ps-git", GitAbove)

          // Act
          let output = run_message("cl-ps-git", config: [], environment:)

          // Assert
          output
          |> should
          |> be_equal(
            "Git.CommitSections, 2 errors\ncommit message:1:1: [Git.CommitSections] the message has the line \"## What\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again\ncommit message:1:1: [Git.CommitSections] the message has the line \"## Why\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again\n\n2 problems.",
          )
          |> or_fail_with("Expected the answer of the check of the cleanup")
        },
      ),
      it("says nothing when the arguments of Git name a cleanup", fn() {
        // Arrange
        let environment =
          save_ps_stand_in("build/stand-in-ps/cl-ps-cleanup", GitWithCleanup)

        // Act
        let output = run_message("cl-ps-cleanup", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the answer of the check of the cleanup")
      }),
      it("says nothing when ps gives no arguments for Git", fn() {
        // Arrange
        let environment =
          save_ps_stand_in("build/stand-in-ps/cl-ps-empty", GitWithNoArguments)

        // Act
        let output = run_message("cl-ps-empty", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the answer of the check of the cleanup")
      }),
      it("says nothing when ps fails to give the arguments of Git", fn() {
        // Arrange
        let environment =
          save_ps_stand_in(
            "build/stand-in-ps/cl-ps-args-fail",
            GitArgumentsFail,
          )

        // Act
        let output = run_message("cl-ps-args-fail", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the answer of the check of the cleanup")
      }),
      it("says nothing when ps fails to give the table", fn() {
        // Arrange
        let environment =
          save_ps_stand_in("build/stand-in-ps/cl-ps-fail", TableFails)

        // Act
        let output = run_message("cl-ps-fail", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the answer of the check of the cleanup")
      }),
      it("stops looking for Git after the steps that it walks", fn() {
        // Arrange
        let environment =
          save_ps_stand_in("build/stand-in-ps/cl-ps-far", GitPastSteps)

        // Act
        let output = run_message("cl-ps-far", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected no answer from a Git past the steps")
      }),
      it("says nothing when the table of ps has no line for the tool", fn() {
        // Arrange
        let environment =
          save_ps_stand_in("build/stand-in-ps/cl-ps-junk", JunkTable)

        // Act
        let output = run_message("cl-ps-junk", config: [], environment:)

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected the answer of the check of the cleanup")
      }),
    ]),
    group("the hook in the test process, with no Git above it", [
      it(
        "says nothing of a heading that Git can keep when no Git process is above the tool",
        fn() {
          // Act
          let output = run_message("cl-vm-plain", config: [], environment: [])

          // Assert
          output
          |> should
          |> be_equal("No problems.")
          |> or_fail_with("Expected no report, as the cleanup is not certain")
        },
      ),
      it(
        "says nothing of a heading when Git got settings of its command line",
        fn() {
          // Act
          let output =
            run_message("cl-vm-given", config: [], environment: [
              #("GIT_CONFIG_COUNT", "1"),
              #("GIT_CONFIG_KEY_0", "commit.cleanup"),
              #("GIT_CONFIG_VALUE_0", "verbatim"),
            ])

          // Assert
          output
          |> should
          |> be_equal("No problems.")
          |> or_fail_with("Expected no report, as Git can keep the heading")
        },
      ),
      it("says nothing of a heading with core.commentChar auto", fn() {
        // Act
        let output =
          run_message(
            "cl-vm-auto",
            config: [["config", "core.commentChar", "auto"]],
            environment: [],
          )

        // Assert
        output
        |> should
        |> be_equal("No problems.")
        |> or_fail_with("Expected no report, as Git picks another sign")
      }),
    ]),
    group("the makers of comments", [
      it("says that Git removes the lines of removed comments", fn() {
        // Act
        let removed = is_removed_by_git(create_removed_comments(["# On main"]))

        // Assert
        removed
        |> should
        |> be_true
        |> or_fail_with("Expected Git to remove the lines")
      }),
      it("says that Git can keep the lines of kept comments", fn() {
        // Act
        let removed = is_removed_by_git(create_kept_comments(["# On main"]))

        // Assert
        removed
        |> should
        |> be_false
        |> or_fail_with("Expected Git to keep the lines")
      }),
      it("keeps each line of kept comments, in order, with repeats", fn() {
        // Act
        let lines =
          get_comment_lines(create_kept_comments(["# b", "# a", "# b"]))

        // Assert
        lines
        |> should
        |> be_equal(["# b", "# a", "# b"])
        |> or_fail_with("Expected the lines as they were given")
      }),
      it("makes removed comments with no line", fn() {
        // Act
        let lines = get_comment_lines(create_removed_comments([]))

        // Assert
        lines
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no line")
      }),
      it(
        "says that Git removes the lines of removed comments with no line",
        fn() {
          // Act
          let removed = is_removed_by_git(create_removed_comments([]))

          // Assert
          removed
          |> should
          |> be_true
          |> or_fail_with("Expected the fact to hold with no line")
        },
      ),
    ]),
    group("the rule Git.CommitSections", [
      it("reports a heading that Git removes as a comment", fn() {
        // Arrange
        let comments = create_removed_comments(["## Why", "## What"])

        // Act
        let problems = check_sections("- It was wrong.", comments)

        // Assert
        problems
        |> should
        |> be_equal([why_removed, what_removed])
        |> or_fail_with("Expected each removed heading to be named")
      }),
      it("says nothing of a heading that Git can keep", fn() {
        // Arrange
        let comments = create_kept_comments(["## Why", "## What"])

        // Act
        let problems = check_sections("- It was wrong.", comments)

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no report for a heading that Git can keep")
      }),
      it("asks one time for two removed headings", fn() {
        // Arrange
        reset_asks()
        let comments =
          create_checked_comments(["## Why", "## What"], check: count_ask)

        // Act
        let problems = check_sections("- It was wrong.", comments)

        // Assert
        #(problems, get_asks())
        |> should
        |> be_equal(#([why_removed, what_removed], 1))
        |> or_fail_with("Expected one question and two problems")
      }),
      it("never asks when no missing heading is a comment line", fn() {
        // Arrange
        reset_asks()
        let comments =
          create_checked_comments(
            ["# Please enter the commit message.", "## What"],
            check: count_ask,
          )

        // Act
        let problems = check_sections("## What\n- The sum.", comments)

        // Assert
        #(problems, get_asks())
        |> should
        |> be_equal(#([why_missing], 0))
        |> or_fail_with("Expected the plain problem and no question")
      }),
      it("never asks for a message that has each heading", fn() {
        // Arrange
        reset_asks()
        let comments = create_checked_comments(["## Why"], check: count_ask)

        // Act
        let problems =
          check_sections("## Why\n- It was wrong.\n\n## What\n- Sum.", comments)

        // Assert
        #(problems, get_asks())
        |> should
        |> be_equal(#([], 0))
        |> or_fail_with("Expected no problem and no question")
      }),
      it("never asks for a revert that Git wrote", fn() {
        // Arrange
        reset_asks()
        let message =
          Message(
            kind: Commit,
            title: "Revert \"feat(cart): change the total\"",
            body: "This reverts commit 1a2b3c4.",
            author: "",
            labels: None,
            comments: create_checked_comments(["## Why"], check: count_ask),
            below_title: EmptyLineBelowTitle,
          )

        // Act
        let problems =
          run_rules_on_messages(
            [SourceMessage(place: "message", message:)],
            create_valid_rules([
              commit_sections(create_template(headings: ["## Why"])),
            ]),
          )

        // Assert
        #(map(problems, get_message), get_asks())
        |> should
        |> be_equal(#([], 0))
        |> or_fail_with("Expected a revert to need no heading")
      }),
      it("reports a heading typed two times one time", fn() {
        // Arrange
        let comments = create_removed_comments(["## Why", "## Why"])

        // Act
        let problems = check_sections("## What\n- The sum.", comments)

        // Assert
        problems
        |> should
        |> be_equal([why_removed])
        |> or_fail_with("Expected one problem for the heading")
      }),
      it("names the heading of a comment line with spaces at its end", fn() {
        // Arrange
        let comments = create_removed_comments(["## Why  \t"])

        // Act
        let problems = check_sections("## What\n- The sum.", comments)

        // Assert
        problems
        |> should
        |> be_equal([why_removed])
        |> or_fail_with("Expected the heading without its spaces")
      }),
      it("gives the plain problem for a message with no comments", fn() {
        // Act
        let problems = check_sections("## What\n- The sum.", no_comments)

        // Assert
        problems
        |> should
        |> be_equal([why_missing])
        |> or_fail_with("Expected the plain problem")
      }),
    ]),
    group("a real commit", [
      it(
        "refuses a heading that the editor and the default cleanup remove",
        fn() {
          // Arrange
          let root =
            create_comment_repository(
              "cl-default",
              hook: LoggedPs,
              message: typed,
            )

          // Act
          let #(_, output) =
            run_steps(root, commit_and_show("") <> "; cat ps.log | wc -l")

          // Assert
          #(
            contains(output, why_removed),
            contains(output, "commit-exit=1"),
            contains(output, "feat(cart): start"),
            ends_with_count(output, 2),
          )
          |> should
          |> be_equal(#(True, True, True, True))
          |> or_fail_with(
            "Expected the refused commit, the comment problem and two calls of ps",
          )
        },
      ),
      it("shows the report of the docs for a removed heading", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-docs", hook: Direct, message: typed)

        // Act
        let outcome =
          run_steps(
            root,
            "HEADINGS='## Why' && export HEADINGS && echo change >> src/shop.gleam && git add src/shop.gleam && git commit --quiet",
          )

        // Assert
        #(outcome.0, trim_end(outcome.1))
        |> Ok
        |> should
        |> be_equal(load_expected("commit_sections_comment", 1))
        |> or_fail_with("Expected commit_sections_comment.txt with exit code 1")
      }),
      it("refuses a heading that the cleanup strip removes from -m", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-strip-m", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup strip && "
              <> commit_and_show("--message \"$(cat msg.txt)\""),
          )

        // Assert
        #(contains(output, why_removed), contains(output, "commit-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected strip to remove the heading of -m")
      }),
      it("refuses a heading that an amend in the editor removes", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-amend", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(root, "git commit --quiet --amend; echo commit-exit=$?")

        // Assert
        #(contains(output, why_removed), contains(output, "commit-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the amend to lose the heading")
      }),
      it("lets --cleanup=verbatim keep the heading", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-verbatim", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(root, commit_and_show("--cleanup=verbatim"))

        // Assert
        #(contains(output, "commit-exit=0"), contains(output, "\n## Why\n"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the commit with the heading")
      }),
      it("says nothing when a word of -m starts with --cl", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-word",
            hook: Direct,
            message: typed <> "Run it with --cleanup=verbatim.\n",
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup strip && "
              <> commit_and_show("--message \"$(cat msg.txt)\""),
          )

        // Assert
        #(contains(output, "commit-exit=0"), contains(output, "## Why"))
        |> should
        |> be_equal(#(True, False))
        |> or_fail_with(
          "Expected no stop, and the commit without the heading for the log to catch",
        )
      }),
      it(
        "starts no ps for -c commit.cleanup=verbatim, and keeps the heading",
        fn() {
          // Arrange
          let root =
            create_comment_repository(
              "cl-config",
              hook: LoggedPs,
              message: typed,
            )

          // Act
          let #(_, output) =
            run_steps(
              root,
              "echo change >> src/shop.gleam && git add src/shop.gleam && git -c commit.cleanup=verbatim commit --quiet; echo commit-exit=$?; git log -1 --format=%B; cat ps.log 2>/dev/null | wc -l",
            )

          // Assert
          #(
            contains(output, "commit-exit=0"),
            contains(output, "\n## Why\n"),
            ends_with_count(output, 0),
          )
          |> should
          |> be_equal(#(True, True, True))
          |> or_fail_with("Expected the commit, the heading and no ps")
        },
      ),
      it("starts no ps for a commit with no heading among its comments", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-normal",
            hook: LoggedPs,
            message: "feat(cart): change the total\n\nThe sum.\n",
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            commit_and_show("") <> "; cat ps.log 2>/dev/null | wc -l",
          )

        // Assert
        #(
          contains(output, why_missing),
          contains(output, "commit-exit=1"),
          ends_with_count(output, 0),
        )
        |> should
        |> be_equal(#(True, True, True))
        |> or_fail_with("Expected the plain problem and no ps")
      }),
      it("starts no ps for a commit with each heading from -m", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-plain-m",
            hook: LoggedPs,
            message: typed,
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            commit_and_show("--message \"$(cat msg.txt)\"")
              <> "; cat ps.log 2>/dev/null | wc -l",
          )

        // Assert
        #(contains(output, "commit-exit=0"), ends_with_count(output, 0))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the commit and no ps")
      }),
      it("says nothing with core.commentChar auto in an amend", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-auto", hook: LoggedPs, message: typed)

        // Act
        let #(_, output) =
          run_steps(
            root,
            commit_and_show("--message \"$(cat msg.txt)\"")
              <> " && git config core.commentChar auto && GIT_EDITOR=true git commit --quiet --amend; echo amend-exit=$?; git log -1 --format=%B; cat ps.log 2>/dev/null | wc -l",
          )

        // Assert
        #(
          contains(output, "amend-exit=0"),
          contains(output, "\n## Why\n"),
          ends_with_count(output, 0),
        )
        |> should
        |> be_equal(#(True, True, True))
        |> or_fail_with("Expected the amend that Git keeps, and no ps")
      }),
      it("keeps a heading that starts with # when core.commentChar is ;", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-semicolon",
            hook: Direct,
            message: typed,
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config core.commentChar ';' && " <> commit_and_show(""),
          )

        // Assert
        #(contains(output, "commit-exit=0"), contains(output, "\n## Why\n"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the heading to stay")
      }),
      it(
        "refuses a heading that starts with the sign of core.commentChar",
        fn() {
          // Arrange
          let root =
            create_comment_repository(
              "cl-semicolon-heading",
              hook: Direct,
              message: "feat(cart): change the total\n\n; Notes\n- None.\n",
            )

          // Act
          let #(_, output) =
            run_steps(
              root,
              "git config core.commentChar ';' && HEADINGS='; Notes' && export HEADINGS && "
                <> commit_and_show(""),
            )

          // Assert
          #(
            contains(output, "the message has the line \"; Notes\", but"),
            contains(output, "commit-exit=1"),
          )
          |> should
          |> be_equal(#(True, True))
          |> or_fail_with("Expected the heading with ; to be removed")
        },
      ),
      it("gives the plain problem for a heading below the scissors line", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-scissors", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup scissors && GIT_EDITOR=\"$PWD/append-editor.sh\" && export GIT_EDITOR && "
              <> commit_and_show("--verbose"),
          )

        // Assert
        #(contains(output, why_missing), contains(output, "commit-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the cut heading to be missing")
      }),
      it("passes a heading above the scissors line", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-scissors-top",
            hook: Direct,
            message: typed,
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup scissors && " <> commit_and_show(""),
          )

        // Assert
        #(contains(output, "commit-exit=0"), contains(output, "\n## Why\n"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the heading to stay")
      }),
      it(
        "starts no ps for -c core.commentChar, and lets Git keep the heading",
        fn() {
          // Arrange
          let root =
            create_comment_repository(
              "cl-config-sign",
              hook: LoggedPs,
              message: typed,
            )

          // Act
          let #(_, output) =
            run_steps(
              root,
              "echo change >> src/shop.gleam && git add src/shop.gleam && git -c core.commentChar=';' commit --quiet; echo commit-exit=$?; git log -1 --format=%B; cat ps.log 2>/dev/null | wc -l",
            )

          // Assert
          #(
            contains(output, "commit-exit=0"),
            contains(output, "\n## Why\n"),
            ends_with_count(output, 0),
          )
          |> should
          |> be_equal(#(True, True, True))
          |> or_fail_with("Expected the commit, the heading and no ps")
        },
      ),
      it(
        "starts no ps for settings of GIT_CONFIG_COUNT, and lets Git keep the heading",
        fn() {
          // Arrange
          let root =
            create_comment_repository(
              "cl-config-count",
              hook: LoggedPs,
              message: typed,
            )

          // Act
          let #(_, output) =
            run_steps(
              root,
              "echo change >> src/shop.gleam && git add src/shop.gleam && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.cleanup GIT_CONFIG_VALUE_0=verbatim git commit --quiet; echo commit-exit=$?; git log -1 --format=%B; cat ps.log 2>/dev/null | wc -l",
            )

          // Assert
          #(
            contains(output, "commit-exit=0"),
            contains(output, "\n## Why\n"),
            ends_with_count(output, 0),
          )
          |> should
          |> be_equal(#(True, True, True))
          |> or_fail_with("Expected the commit, the heading and no ps")
        },
      ),
      it("passes a heading on the line below the title", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-second-line",
            hook: Direct,
            message: "feat(cart): change the total\n## Why\n- It was wrong.\n\n## What\n- The sum.\n",
          )

        // Act
        let #(_, output) =
          run_steps(root, commit_and_show("--message \"$(cat msg.txt)\""))

        // Assert
        #(contains(output, "commit-exit=0"), contains(output, "\n## Why\n"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the heading below the title to count")
      }),
      it("says nothing when ps prints another text", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-other-ps",
            hook: OtherPs,
            message: typed,
          )

        // Act
        let #(_, output) = run_steps(root, commit_and_show(""))

        // Assert
        contains(output, "commit-exit=0")
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected no stop when ps cannot be read")
      }),
      it("finds Git through three shells", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-three-shells",
            hook: ThroughShells(3),
            message: typed,
          )

        // Act
        let #(_, output) = run_steps(root, commit_and_show(""))

        // Assert
        #(contains(output, why_removed), contains(output, "commit-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the walk to reach Git")
      }),
      it("says nothing when Git is more than eight processes up", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-ten-shells",
            hook: ThroughShells(10),
            message: typed,
          )

        // Act
        let #(_, output) = run_steps(root, commit_and_show(""))

        // Assert
        contains(output, "commit-exit=0")
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected the walk to stop")
      }),
      it("takes a program named git in a folder with a space for Git", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-fake-git", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup strip && mkdir -p 'fake git' && ln -s /bin/sh 'fake git/git' && 'fake git/git' -c '.git/hooks/commit-msg msg.txt; echo hook-exit=$?'",
          )

        // Assert
        #(contains(output, why_removed), contains(output, "hook-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the program named git to be read")
      }),
      it("reads a word --cleanup of a program named git", fn() {
        // Arrange
        let root =
          create_comment_repository(
            "cl-fake-git-flag",
            hook: Direct,
            message: typed,
          )

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config commit.cleanup strip && mkdir -p 'fake git' && ln -s /bin/sh 'fake git/git' && 'fake git/git' -c '.git/hooks/commit-msg msg.txt; echo hook-exit=$?' fake --cleanup=verbatim",
          )

        // Assert
        contains(output, "hook-exit=0")
        |> should
        |> be_equal(True)
        |> or_fail_with("Expected no report with the word --cleanup")
      }),
      it("refuses the removed heading of a commit with env -i", fn() {
        // Arrange
        let root =
          create_comment_repository("cl-env-i", hook: Direct, message: typed)

        // Act
        let #(_, output) =
          run_steps(
            root,
            "git config user.name Test && git config user.email test@example.com && git config commit.cleanup strip && G=$(command -v git) && echo change >> src/shop.gleam && git add src/shop.gleam && env -i \"$G\" commit --quiet --message \"$(cat msg.txt)\"; echo commit-exit=$?",
          )

        // Assert
        #(contains(output, why_removed), contains(output, "commit-exit=1"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with("Expected the walk to work with no environment")
      }),
    ]),
  ])
}

fn check_sections(body: String, comments: Comments) -> List(String) {
  let message =
    Message(
      kind: Commit,
      title: "feat(cart): change the total",
      body:,
      author: "",
      labels: None,
      comments:,
      below_title: EmptyLineBelowTitle,
    )
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules([
      commit_sections(create_template(headings: ["## Why", "## What"])),
    ]),
  )
  |> map(get_message)
}

/// Whether the last line of the output is the count, as `wc -l` prints
/// it, with spaces before it.
fn ends_with_count(output: String, count: Int) -> Bool {
  case last(split(string.trim(output), "\n")) {
    Ok(line) -> string.trim(line) == inspect(count)
    Error(Nil) -> False
  }
}

@external(erlang, "comment_hooks_ffi", "count_ask")
fn count_ask() -> Bool

@external(erlang, "comment_hooks_ffi", "get_asks")
fn get_asks() -> Int

@external(erlang, "comment_hooks_ffi", "reset_asks")
fn reset_asks() -> Nil

/// The output of the command `message` on a message with the headings of
/// the template, in a new repository with the Git settings of `config`.
fn run_message(
  name: String,
  config config: List(List(String)),
  environment environment: List(#(String, String)),
) -> String {
  let root = create_package_with(name, [#("README.md", "# Shop\n")])
  start_repository(root)
  // Git shows comment lines only in a message that an editor opens.
  run_git(root, ["config", "core.editor", "vi"])
  each(config, run_git(root, _))
  save_nested(
    root <> "/msg.txt",
    "feat(cart): keep the total\n\n## Why\n- a\n\n## What\n- b\n",
  )
  run_in_vm_with(
    arguments: ["message", root <> "/msg.txt"],
    standards: GitRulesStandards(root:),
    environment:,
  ).output
  |> trim
}
