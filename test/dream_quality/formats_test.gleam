//// The words of the tool for an input, a kind of message and a reported
//// place: one public copy of each, which the reports of the tool use too.

import dream_quality.{
  AllFiles, BranchName, Commit, EachFile, FixupCommit, MergeCommit, PullRequest,
  ReportedBytes, ReportedLine, format_input, format_message_kind,
  format_reported_place, get_setting_changes, set_input, set_message_kinds,
}
import dream_quality/rules/code.{no_echo}
import dream_quality/rules/git.{OptionalScope, commit_title, create_title_form}
import dream_test/matchers.{be_equal, be_false, be_true, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import snippets/doc/input_change.{is_input_widened}
import snippets/doc/outside_place.{format_outside_place}
import snippets/doc/rule_kinds.{format_message_kinds}

pub fn tests() -> TestSuite {
  describe("the words of the tool for its values", [
    it("gives the words each file for the input of each file", fn() {
      // Act
      let words = format_input(EachFile)

      // Assert
      words
      |> should
      |> be_equal("each file")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words all files for the input of all files", fn() {
      // Act
      let words = format_input(AllFiles)

      // Assert
      words
      |> should
      |> be_equal("all files")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words commit for a commit", fn() {
      // Act
      let words = format_message_kind(Commit)

      // Assert
      words
      |> should
      |> be_equal("commit")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words merge_commit for a merge commit", fn() {
      // Act
      let words = format_message_kind(MergeCommit)

      // Assert
      words
      |> should
      |> be_equal("merge_commit")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words fixup_commit for a fixup commit", fn() {
      // Act
      let words = format_message_kind(FixupCommit)

      // Assert
      words
      |> should
      |> be_equal("fixup_commit")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words branch_name for the name of a branch", fn() {
      // Act
      let words = format_message_kind(BranchName)

      // Assert
      words
      |> should
      |> be_equal("branch_name")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the words pull_request for a pull request", fn() {
      // Act
      let words = format_message_kind(PullRequest)

      // Assert
      words
      |> should
      |> be_equal("pull_request")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives the line of a place reported by line", fn() {
      // Act
      let words = format_reported_place(ReportedLine(line: 9))

      // Assert
      words
      |> should
      |> be_equal("the line 9")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("gives both bytes of a span, in the order the rule gave them", fn() {
      // Act
      let words = format_reported_place(ReportedBytes(start: 40, end: 12))

      // Assert
      words
      |> should
      |> be_equal("the bytes 40 to 12")
      |> or_fail_with("Expected the words of the tool")
    }),
    it("finds the input that a team widened from each file to all files", fn() {
      // Arrange
      let changes =
        get_setting_changes(no_echo() |> set_input(AllFiles), from: no_echo())

      // Act
      let widened = is_input_widened(changes)

      // Assert
      widened
      |> should
      |> be_true
      |> or_fail_with("Expected the change of the input to be found")
    }),
    it("finds no widened input when the team narrowed it to each file", fn() {
      // Arrange
      let wide = no_echo() |> set_input(AllFiles)
      let changes = get_setting_changes(wide |> set_input(EachFile), from: wide)

      // Act
      let widened = is_input_widened(changes)

      // Assert
      widened
      |> should
      |> be_false
      |> or_fail_with("Expected a narrowed input not to count as widened")
    }),
    it("lists the kinds of message of a rule in the words of the tool", fn() {
      // Arrange
      let rule =
        commit_title(create_title_form(types: ["feat"], scope: OptionalScope))
        |> set_message_kinds([Commit, MergeCommit, PullRequest])

      // Act
      let kinds = format_message_kinds(rule)

      // Assert
      kinds
      |> should
      |> be_equal(["commit", "merge_commit", "pull_request"])
      |> or_fail_with("Expected the kinds that the rule reads")
    }),
    it("lists no kind for a rule that reads modules", fn() {
      // Act
      let kinds = format_message_kinds(no_echo())

      // Assert
      kinds
      |> should
      |> be_equal([])
      |> or_fail_with("Expected no kind for a rule of modules")
    }),
    it("writes a place outside a file with its path", fn() {
      // Act
      let words =
        format_outside_place(ReportedLine(line: 9), path: "src/app.gleam")

      // Assert
      words
      |> should
      |> be_equal("the line 9 of src/app.gleam")
      |> or_fail_with("Expected the place and the path")
    }),
  ])
}
