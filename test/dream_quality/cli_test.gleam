//// The CLI edge: argument parsing, the exit code policy, the human and
//// SARIF forms, the sort order, and the run that keeps going when one file
//// cannot be parsed.

import dream_test/matchers.{
  be_equal, contain_string, end_with, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  KitchenSinkStandards, LineOneTextRule, MissingFilesRule, OurStandards,
  RulesStandards, WarningStandards,
}
import fixtures/golden.{
  cli_walk, create_config_package_walk, create_locked_manifest, cycle_skipped,
  diagnostics_sorted, expand_target_follow, format_warn_only_off, help_sarif,
  help_warn_fails, missing_path, non_gleam_file, not_a_directory, parent_walk,
  parse_and_continue, pkgmix_stat_failure, pool_human, repository_walk,
  root_target, same_line_pair, single_dash_option, twin_unused, unknown_option,
  usage_line,
}
import fixtures/golden_files.{read_golden_sarif}
import fixtures/packages.{
  create_cycle, create_expand_target, create_locked_directory,
  create_long_name_target, create_notdir, get_current_directory, remove_cycle,
  remove_double_locked, remove_expand_target, remove_locked_tree,
  remove_long_name, remove_notdir, remove_paths, remove_pkgmix,
  set_full_permissions,
}
import fixtures/projects.{
  create_config_package, create_package_with, create_pkgmix, create_warn_package,
}
import matchers/exit_code.{exit_code}
import matchers/output.{output}
import matchers/run_cli.{run_cli}
import matchers/run_cli_in.{run_cli_in}
import matchers/sarif_value.{sarif_value}

pub fn tests() -> TestSuite {
  describe("cli", [
    it("exits 0 for a clean file", fn() {
      // Arrange
      let arguments = ["fixtures/cli/clean.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected a clean run to exit 0")
    }),
    it("summarizes no problems for a clean file", fn() {
      // Arrange
      let arguments = ["fixtures/cli/clean.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal("No problems.")
      |> or_fail_with("Expected the clean summary")
    }),
    it("exits 1 when a file has problems", fn() {
      // Arrange
      let arguments = ["fixtures/cli/pool.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected problems to exit 1")
    }),
    it("prints the human form, line by line, then the summary", fn() {
      // Arrange
      let arguments = ["fixtures/cli/pool.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(pool_human)
      |> or_fail_with("Expected the human form, line by line, then the summary")
    }),
    it("sorts problems by file, then by place in the file", fn() {
      // Arrange
      // pool first (two problems, line 1 before line 3), then sub/a, then
      // sub/b.
      let arguments = [
        "--reporter=sarif",
        "fixtures/cli/pool.gleam",
        "fixtures/cli/sub/a.gleam",
        "fixtures/cli/sub/b.gleam",
      ]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("sorted_problems"))
      |> or_fail_with("Expected the log in test/golden/sorted_problems.sarif")
    }),
    it("gives a clean file an empty list of results in SARIF", fn() {
      // Arrange
      let arguments = ["--reporter=sarif", "fixtures/cli/clean.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("clean"))
      |> or_fail_with("Expected the log in test/golden/clean.sarif")
    }),
    it("exits 2 when a file cannot be parsed", fn() {
      // Arrange
      let arguments = ["fixtures/cli/broken.gleam", "fixtures/cli/pool.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected a parse failure to exit 2")
    }),
    it("reports a parse failure as a diagnostic and keeps going", fn() {
      // Arrange
      // The diagnostic first, then the problems of the file that parsed,
      // then both summaries.
      let arguments = ["fixtures/cli/broken.gleam", "fixtures/cli/pool.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(parse_and_continue)
      |> or_fail_with("Expected the diagnostic and the continued run")
    }),
    it("walks a directory for Gleam files and skips the rest", fn() {
      // Arrange
      // fixtures/cli holds clean, pool, café, taste, broken, sub/, a
      // notes.txt, and a hidden file. The walk keeps the Gleam files. The
      // directory target is a package: it finds its own gleam.toml, so the
      // default config applies and the raw discards in same_line.gleam and
      // sub/b.gleam offend.
      let arguments = ["fixtures/cli"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(cli_walk)
      |> or_fail_with(
        "Expected the walked files in path order, with the grapheme column for the emoji clause",
      )
    }),
    it("reports a missing path as a read diagnostic", fn() {
      // Arrange
      let arguments = ["fixtures/cli/missing.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(missing_path)
      |> or_fail_with("Expected the read diagnostic and the summary")
    }),
    it("treats an unknown option as an error", fn() {
      // Arrange
      let arguments = ["--nope"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unknown option to exit 2")
    }),
    it("names the unknown option in the error", fn() {
      // Arrange
      let arguments = ["--nope"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(unknown_option)
      |> or_fail_with("Expected the unknown option to be named")
    }),
    it("prints the usage with --help", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected help to exit 0")
    }),
    it("carries the usage line in the help output", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(usage_line)
      |> or_fail_with("Expected the usage line")
    }),
    it("names the flags of the Git hooks in the usage", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(
        "Git hook options, for a full run or check of the whole package, and for\nmessage. The first two go only together:\n  --git-dir=FOLDER",
      )
      |> or_fail_with("Expected the Git hook flags in the usage")
    }),
    it("names the flags of the rules of messages in the usage", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(
        "  --commits=RANGE    Read the commits of this Git range, such as\n                     --commits=main..HEAD.\n  --branch=NAME",
      )
      |> or_fail_with("Expected the message flags in the usage")
    }),
    it("names the flag of the base branch in the usage", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(
        "Base option, for a full run, check and changed:\n  --base=BRANCH      Compare with this base branch in place of the base\n",
      )
      |> or_fail_with("Expected the base flag in the usage")
    }),
    it("names SARIF, the OASIS standard, in the usage", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(help_sarif)
      |> or_fail_with("Expected the SARIF reporter in the usage")
    }),
    it("names warn_fails in the usage", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(help_warn_fails)
      |> or_fail_with("Expected warn_fails in the usage")
    }),
    it("treats -h as a synonym for --help", fn() {
      // Arrange
      let arguments = ["-h"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected -h to print the usage")
    }),
    it("treats a single-dash argument as an option, not a path", fn() {
      // Arrange
      let arguments = ["-x"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(single_dash_option)
      |> or_fail_with("Expected the single-dash option to be an error")
    }),
    it(
      "gives an argument error in SARIF when --reporter=sarif comes after it",
      fn() {
        // Arrange
        // The unknown option comes before --reporter=sarif, which is still
        // the command line's choice of form.
        let arguments = ["-x", "--reporter=sarif"]

        // Act
        let result =
          arguments
          |> should
          |> run_cli()

        // Assert
        result
        |> output()
        |> sarif_value()
        |> be_equal(read_golden_sarif("argument_error"))
        |> or_fail_with("Expected the log in test/golden/argument_error.sarif")
      },
    ),
    it(
      "gives a parse failure in SARIF when --reporter=sarif comes after the path",
      fn() {
        // Arrange
        // The path comes first, the form switch second.
        let arguments = ["fixtures/cli/broken.gleam", "--reporter=sarif"]

        // Act
        let result =
          arguments
          |> should
          |> run_cli()

        // Assert
        result
        |> output()
        |> sarif_value()
        |> be_equal(read_golden_sarif("parse_failure"))
        |> or_fail_with("Expected the log in test/golden/parse_failure.sarif")
      },
    ),
    it("lints an absolute file target", fn() {
      // Arrange
      // The target is absolute; the leading slash must survive the canonical
      // form.
      let arguments = [
        get_current_directory() <> "/fixtures/cli/clean.gleam",
      ]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the clean file to exit 0")
    }),
    it("canonicalizes the root target and reports the missing package", fn() {
      // Arrange
      // The target is the filesystem root. The canonical form keeps the
      // leading slash, and discovery finds no package at or above it.
      let arguments = ["/"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(root_target)
      |> or_fail_with("Expected the root target's no-package diagnostic")
    }),
    it("lints an absolute directory target", fn() {
      // Arrange
      // The problems carry the absolute target's spelling, and the run sees
      // the same files the relative target does.
      let arguments = [get_current_directory() <> "/fixtures/cli"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected the broken fixture to exit 2")
    }),
    it("keeps an absolute target's spelling in the problems", fn() {
      // Arrange
      let arguments = [get_current_directory() <> "/fixtures/cli"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> contain_string(
        get_current_directory() <> "/fixtures/cli/pool.gleam:1:1:",
      )
      |> or_fail_with("Expected the absolute path in the problem")
    }),
    it("sees the same files the relative target does", fn() {
      // Arrange
      let arguments = [get_current_directory() <> "/fixtures/cli"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> end_with(
        "\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: 10 problems.",
      )
      |> or_fail_with("Expected the same run as the relative target")
    }),
    it("sorts diagnostics by path like the problems", fn() {
      // Arrange
      // The targets are given in the order that the sort must fix.
      let arguments = ["fixtures/cli/notes.txt", "fixtures/cli/broken.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(diagnostics_sorted)
      |> or_fail_with("Expected the diagnostics sorted by path")
    }),
    it("reports a doubly-targeted locked directory one time", fn() {
      // Arrange
      // The locked directory is walked from its parent and targeted itself.
      // Both routes meet the same path with the same cause, and the run
      // shows each diagnostic one time.
      let scratch_folder = packages.create_double_locked()

      // Act
      let ran =
        [scratch_folder, scratch_folder <> "/sub"] |> should |> run_cli()
      remove_double_locked()

      // Assert
      ran
      |> output()
      |> be_equal(golden.create_double_locked)
      |> or_fail_with("Expected one diagnostic for the locked directory")
    }),
    it("exits 0 for a warning-only run by default", fn() {
      // Arrange
      // A package whose only problem is a warning.
      let root = create_warn_package("off-exit")

      // Act
      let result =
        [root <> "/src"]
        |> should
        |> run_cli_in(WarningStandards(warn_fails: False))

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the warning-only run to exit 0")
    }),
    it("shows the warning in the human form of a warning-only run", fn() {
      // Arrange
      let root = create_warn_package("off-output")

      // Act
      let result =
        [root <> "/src"]
        |> should
        |> run_cli_in(WarningStandards(warn_fails: False))

      // Assert
      result
      |> output()
      |> be_equal(format_warn_only_off("off-output"))
      |> or_fail_with("Expected the warning in the output")
    }),
    it("exits 1 for a warning-only run when warn_fails is on", fn() {
      // Arrange
      // The same package with warn_fails on.
      let root = create_warn_package("on")

      // Act
      let result =
        [root <> "/src"]
        |> should
        |> run_cli_in(WarningStandards(warn_fails: True))

      // Assert
      result
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected warn_fails to make the warning fail the run")
    }),
    it("takes paths after the separator", fn() {
      // Arrange
      // Everything after `--` is a path, even a flag-shaped one.
      let arguments = ["--", "fixtures/cli/clean.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the path after the separator to lint")
    }),
    it("applies the severities of the standards", fn() {
      // Arrange
      // The module prefix is a warning, the error discard is off, and the
      // nested case is an error.
      let root = create_config_package("severities")

      // Act
      let result =
        ["--reporter=sarif", root <> "/src/mixed.gleam"]
        |> should
        |> run_cli_in(KitchenSinkStandards)

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("severities"))
      |> or_fail_with("Expected the log in test/golden/severities.sarif")
    }),
    it("applies a rule's exclude patterns", fn() {
      // Arrange
      // The rule exclude covers src/named, so the module prefix of pool_open
      // does not fire; the nested case does.
      let root = create_config_package("exclude")

      // Act
      let result =
        ["--reporter=sarif", root <> "/src/named/pool.gleam"]
        |> should
        |> run_cli_in(KitchenSinkStandards)

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("rule_exclude"))
      |> or_fail_with("Expected the log in test/golden/rule_exclude.sarif")
    }),
    it("applies the run's exclude over a walked directory", fn() {
      // Arrange
      // The walk covers three files; the run's exclude leaves out
      // whole_file.gleam.
      let root = create_config_package("walk-exit")

      // Act
      let result =
        [root <> "/src"]
        |> should
        |> run_cli_in(KitchenSinkStandards)

      // Assert
      result
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected the problems to exit 1")
    }),
    it("keeps the excluded file out of the walked package", fn() {
      // Arrange
      let root = create_config_package("walk-output")

      // Act
      let result =
        [root <> "/src"]
        |> should
        |> run_cli_in(KitchenSinkStandards)

      // Assert
      result
      |> output()
      |> be_equal(create_config_package_walk("walk-output"))
      |> or_fail_with("Expected the excluded file to stay out")
    }),
    it("walks the repo root when the target is the current directory", fn() {
      // Arrange
      // The explicit "." target walks the whole repo under the repo's own
      // standards: the root fixtures offend, and the one test
      // fixture with a deliberate problem is excluded.
      let arguments = ["."]

      // Act
      let result =
        arguments
        |> should
        |> run_cli_in(OurStandards)

      // Assert
      result
      |> output()
      |> be_equal(repository_walk)
      |> or_fail_with("Expected the repo walk under the repo's config")
    }),
    it("passes its own code with the rules of its own standards", fn() {
      // Arrange: the no-argument run discovers this package from the current
      // directory. The repo's own standards lint src and test, add the
      // parameter rule, turn no rule off, and leave out only the two places
      // that offend on purpose. They write no document: the run of the
      // Dream rule set writes AGENTS.md and the template.
      let arguments = []

      // Act
      let result =
        arguments
        |> should
        |> run_cli_in(OurStandards)

      // Assert
      result
      |> output()
      |> be_equal("Exceptions: 1 in 1 file\nNo problems.")
      |> or_fail_with("Expected the tool's own code to pass")
    }),
    it("gives a parse failure in SARIF when --reporter=sarif comes first", fn() {
      // Arrange
      // The message detail is glance's, so pin the shape around it.
      let arguments = ["--reporter=sarif", "fixtures/cli/broken.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> sarif_value()
      |> be_equal(read_golden_sarif("parse_failure"))
      |> or_fail_with("Expected the log in test/golden/parse_failure.sarif")
    }),
    it("reports a target behind a non-directory as a diagnostic", fn() {
      // Arrange
      // A plain file stands where a directory should be, so the manifest
      // stat fails with not-a-directory.
      let file = create_notdir()

      // Act
      let ran = [file <> "/x.gleam"] |> should |> run_cli()
      remove_notdir()

      // Assert
      ran
      |> output()
      |> be_equal(not_a_directory)
      |> or_fail_with("Expected the not-a-directory diagnostic")
    }),
    it("puts two problems of one place in the groups of their rules", fn() {
      // Arrange: one comment holds a unused directive and its duplicate. The
      // scan makes the unused problem first; the sort puts the duplicate,
      // whose message sorts first, before it.
      let root =
        create_package_with("same-place", [
          #(
            "src/twice.gleam",
            "pub fn twice() -> Int {\n"
              <> "  1 // nolint:Lint.NoNestedCase -- one nolint:Lint.NoNestedCase -- two\n"
              <> "}\n",
          ),
        ])

      // Act
      let result =
        [root]
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(
        "Exceptions.Repeated, 1 error\n  Two reasons for one exception leave a reviewer to guess which one is true.\n"
        <> root
        <> "/src/twice.gleam:2:5: [Exceptions.Repeated] this exception repeats one for Lint.NoNestedCase on line 2: remove one of them\n\n"
        <> "Exceptions.Unused, 1 error\n  When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n"
        <> root
        <> "/src/twice.gleam:2:5: [Exceptions.Unused] this exception covers no problem of Lint.NoNestedCase on line 2: remove it\n\n2 problems.",
      )
      |> or_fail_with("Expected each problem in the group of its rule")
    }),
    it("keeps both unused exceptions at the same spot", fn() {
      // Arrange
      let arguments = ["fixtures/cli/twin.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(twin_unused)
      |> or_fail_with("Expected both unused exceptions at the same spot")
    }),
    it("reports a target it cannot stat as a diagnostic", fn() {
      // Arrange
      // Discovery stats the package manifest inside the target's directory
      // first, so the stat failure surfaces there.
      let locked = "build/locked-target"
      create_locked_directory(locked)

      // Act
      let ran = [locked <> "/x.gleam"] |> should |> run_cli()
      set_full_permissions(locked)
      remove_paths([locked])

      // Assert
      ran
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unreadable target to exit 2")
    }),
    it("pins the stat-failure diagnostic of an unreadable target", fn() {
      // Arrange
      // Discovery stats the package manifest inside the locked directory,
      // and the stat failure is the diagnostic.
      let locked = "build/locked-stat"
      create_locked_directory(locked)

      // Act
      let ran = [locked <> "/x.gleam"] |> should |> run_cli()
      set_full_permissions(locked)
      remove_paths([locked])

      // Assert
      ran
      |> output()
      |> be_equal(create_locked_manifest("locked-stat"))
      |> or_fail_with("Expected the manifest stat failure as the diagnostic")
    }),
    it("reports a target whose name is too long as a diagnostic", fn() {
      // Arrange
      // A component past the filesystem's name limit makes the target's own
      // stat fail with too-long-name, while the ancestor stats for discovery
      // stay short and succeed.
      let target = create_long_name_target()

      // Act
      let ran = [target] |> should |> run_cli()
      remove_long_name()

      // Assert
      ran
      |> output()
      |> be_equal(target <> ": could not read: File name too long")
      |> or_fail_with("Expected the too-long name as the diagnostic")
    }),
    it("reports a locked target's unreadable walk as a diagnostic", fn() {
      // Arrange
      // The target is a directory, so discovery checks it first; the locked
      // directory makes its manifest stat fail, and the failure is the
      // diagnostic, not an empty walk.
      let locked = "build/locked-walk"
      create_locked_directory(locked)

      // Act
      let ran = [locked] |> should |> run_cli()
      set_full_permissions(locked)
      remove_paths([locked])

      // Assert
      ran
      |> output()
      |> be_equal(create_locked_manifest("locked-walk"))
      |> or_fail_with("Expected the locked manifest as the diagnostic")
    }),
    it("diagnoses the entries whose stat fails inside a walked directory", fn() {
      // Arrange
      // A tree of its own under build/, so the no-argument walk never meets
      // its locked entries. The manifest sits in the tree's parent, the
      // directory discovery reaches for a target, so the tree resolves to
      // the default config and both rules run. A locked directory and a
      // symlink into it: the directory cannot be read, the symlink's stat
      // follows into it and fails. The files beside them still offend.
      let scratch_folder = projects.create_locked_tree()

      // Act
      let ran = [scratch_folder] |> should |> run_cli()
      remove_locked_tree()

      // Assert
      ran
      |> output()
      |> be_equal(golden.create_locked_tree)
      |> or_fail_with(
        "Expected the broken entries as diagnostics and the files as problems",
      )
    }),
    it("reports an explicit non-Gleam file target as a diagnostic", fn() {
      // Arrange
      // The target is a file, and the tool lints Gleam source only.
      let arguments = ["fixtures/cli/notes.txt"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(non_gleam_file)
      |> or_fail_with("Expected the not-a-Gleam-file diagnostic")
    }),
    it("reports a package root it cannot check, and walks on", fn() {
      // Arrange
      // A readable but not traversable directory: reading it works, statting
      // anything inside it fails. Its src/ entry asks whether the directory
      // is a package root; that check fails and is reported, and the entry
      // is walked as a folder, which then fails its own stat.
      let scratch_folder = create_pkgmix()

      // Act
      let ran = [scratch_folder] |> should |> run_cli()
      remove_pkgmix()

      // Assert
      ran
      |> output()
      |> be_equal(pkgmix_stat_failure)
      |> or_fail_with("Expected the stat failure inside the locked directory")
    }),
    it("skips a symlink cycle instead of following it forever", fn() {
      // Arrange
      // A directory whose symlink points back at itself. The walk never
      // follows a link to a directory, so the circle gives nothing.
      let scratch_folder = create_cycle()

      // Act
      let ran = [scratch_folder] |> should |> run_cli()
      remove_cycle()

      // Assert
      ran
      |> output()
      |> be_equal(cycle_skipped)
      |> or_fail_with("Expected the cycle to be skipped without looping")
    }),
    it("judges the files under a parent target by their package", fn() {
      // Arrange
      // The target walks up one directory. Discovery finds the package at
      // fixtures/cli among the target's ancestors, the files keep the
      // target's spelling in the output, and the snapshot paths are
      // root-relative.
      let arguments = ["fixtures/cli/.."]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(parent_walk)
      |> or_fail_with("Expected the parent walk with root-relative snapshots")
    }),
    it("orders the same-line problems by column", fn() {
      // Arrange
      let arguments = ["fixtures/cli/same_line.gleam"]

      // Act
      let result =
        arguments
        |> should
        |> run_cli()

      // Assert
      result
      |> output()
      |> be_equal(same_line_pair)
      |> or_fail_with("Expected the problems ordered by column")
    }),
    it("reports a target whose stat follows into a locked directory", fn() {
      // Arrange
      // A symlink stands where the target is given; the symlink exists, but
      // following it into the locked directory fails.
      let link = create_expand_target("exit")

      // Act
      let ran = [link] |> should |> run_cli()
      remove_expand_target("exit")

      // Assert
      ran
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected the locked target to exit 2")
    }),
    it("names the followed stat failure of the expand target", fn() {
      // Arrange
      let link = create_expand_target("diagnostic")

      // Act
      let ran = [link] |> should |> run_cli()
      remove_expand_target("diagnostic")

      // Assert
      ran
      |> output()
      |> contain_string(expand_target_follow)
      |> or_fail_with("Expected the followed stat failure to be a diagnostic")
    }),
    it(
      "reports a text with no ./ before its path, when the command has no paths",
      fn() {
        // Arrange
        let rules = [LineOneTextRule(paths: ["README.md"])]

        // Act
        let result =
          []
          |> should
          |> run_cli_in(RulesStandards(rules:))

        // Assert
        result
        |> output()
        |> end_with(
          "\nTest.LineOne, 1 error\nREADME.md:1:1: [Test.LineOne] line of README.md\n\nThe run stopped with 2 diagnostics, so it is not complete. In the part that it checked: 7 problems.",
        )
        |> or_fail_with("Expected the path of the text with no ./")
      },
    ),
    it(
      "reports a missing file with no ./ before its path, when the command has no paths",
      fn() {
        // Arrange
        let rules = [MissingFilesRule(wanted: ["NO_SUCH_FILE.md"])]

        // Act
        let result =
          []
          |> should
          |> run_cli_in(RulesStandards(rules:))

        // Assert
        result
        |> output()
        |> end_with(
          "\nTest.Missing, 1 error\nNO_SUCH_FILE.md: [Test.Missing] no NO_SUCH_FILE.md\n\nThe run stopped with 2 diagnostics, so it is not complete. In the part that it checked: 7 problems.",
        )
        |> or_fail_with("Expected the path of the missing file with no ./")
      },
    ),
    it("reads a named text file that a rule of the run reads", fn() {
      // Arrange
      let rules = [LineOneTextRule(paths: ["README.md"])]

      // Act
      let result =
        ["README.md"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "Test.LineOne, 1 error\nREADME.md:1:1: [Test.LineOne] line of README.md\n\n1 problem.",
      )
      |> or_fail_with("Expected the report of the text")
    }),
    it("refuses a named file that no rule of the run reads", fn() {
      // Arrange
      let rules = [LineOneTextRule(paths: ["README.md"])]

      // Act
      let result =
        ["CHANGELOG.md"]
        |> should
        |> run_cli_in(RulesStandards(rules:))

      // Assert
      result
      |> output()
      |> be_equal(
        "CHANGELOG.md: not a Gleam file, and no rule of the run reads it as text",
      )
      |> or_fail_with("Expected the diagnostic of the file")
    }),
  ])
}
