//// The CLI edge: argument parsing, the exit code policy, the human and
//// JSON forms, the sort order, and the run that keeps going when one file
//// cannot be parsed.

import dream_test/matchers.{
  be_equal, contain_string, end_with, or_fail_with, should, start_with,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/golden
import fixtures/packages
import matchers/exit_code.{exit_code}
import matchers/output.{output}
import matchers/run_cli.{run_cli}

pub fn tests() -> TestSuite {
  describe("cli", [
    it("exits 0 for a clean file", fn() {
      ["fixtures/cli/clean.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected a clean run to exit 0")
    }),
    it("summarizes no offenses for a clean file", fn() {
      ["fixtures/cli/clean.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal("0 offense(s)")
      |> or_fail_with("Expected the clean summary")
    }),
    it("prints offenses as path:line:column with the rule and a summary", fn() {
      ["fixtures/cli/pool.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected offenses to exit 1")
    }),
    it("prints the human form, line by line, then the summary", fn() {
      ["fixtures/cli/pool.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.pool_human)
      |> or_fail_with("Expected the human form, line by line, then the summary")
    }),
    it("sorts offenses by path, then line, then column, then rule", fn() {
      // pool first (two offenses, line 1 before line 3), then sub/a, then
      // sub/b.
      [
        "--json",
        "fixtures/cli/pool.gleam",
        "fixtures/cli/sub/a.gleam",
        "fixtures/cli/sub/b.gleam",
      ]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.json_sorted_offenses)
      |> or_fail_with("Expected the sorted offenses in the JSON form")
    }),
    it("carries the schema version in the JSON output", fn() {
      ["--json", "fixtures/cli/clean.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.json_clean)
      |> or_fail_with("Expected the schema version and empty lists")
    }),
    it("exits 2 when a file cannot be parsed", fn() {
      ["fixtures/cli/broken.gleam", "fixtures/cli/pool.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected a parse failure to exit 2")
    }),
    it("reports a parse failure as a diagnostic and keeps going", fn() {
      // The diagnostic first, then the offenses of the file that parsed,
      // then both summaries.
      ["fixtures/cli/broken.gleam", "fixtures/cli/pool.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.parse_and_continue)
      |> or_fail_with("Expected the diagnostic and the continued run")
    }),
    it("walks a directory for Gleam files and skips the rest", fn() {
      // fixtures/cli holds clean, pool, café, taste, broken, sub/, a
      // notes.txt, and a hidden file. The walk keeps the Gleam files. The
      // directory target is a package: it finds its own gleam.toml, so the
      // default config applies and the raw discards in same_line.gleam and
      // sub/b.gleam offend.
      ["fixtures/cli"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.cli_walk)
      |> or_fail_with(
        "Expected the walked files in path order, with the grapheme column for the emoji clause",
      )
    }),
    it("reports a missing path as a read diagnostic", fn() {
      ["fixtures/cli/missing.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.missing_path)
      |> or_fail_with("Expected the read diagnostic and the summary")
    }),
    it("treats an unknown option as an error", fn() {
      ["--nope"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unknown option to exit 2")
    }),
    it("names the unknown option in the error", fn() {
      ["--nope"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.unknown_option)
      |> or_fail_with("Expected the unknown option to be named")
    }),
    it("prints the usage with --help", fn() {
      ["--help"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected help to exit 0")
    }),
    it("carries the usage line in the help output", fn() {
      ["--help"]
      |> should
      |> run_cli()
      |> output()
      |> contain_string(golden.usage_line)
      |> or_fail_with("Expected the usage line")
    }),
    it("names the JSON flag in the usage", fn() {
      ["--help"]
      |> should
      |> run_cli()
      |> output()
      |> contain_string(golden.help_json_flag)
      |> or_fail_with("Expected the JSON flag in the usage")
    }),
    it("names warn_fails in the usage", fn() {
      ["--help"]
      |> should
      |> run_cli()
      |> output()
      |> contain_string(golden.help_warn_fails)
      |> or_fail_with("Expected warn_fails in the usage")
    }),
    it("treats -h as a synonym for --help", fn() {
      ["-h"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected -h to print the usage")
    }),
    it("treats a single-dash argument as an option, not a path", fn() {
      ["-x"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.single_dash_option)
      |> or_fail_with("Expected the single-dash option to be an error")
    }),
    it("renders an argument error as JSON when --json is present", fn() {
      // The unknown option comes before --json, which is still the command
      // line's choice of form.
      ["-x", "--json"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.json_arg_error)
      |> or_fail_with("Expected the argument error in JSON")
    }),
    it("renders a parse failure after --json as JSON", fn() {
      // The path comes first, the form switch second.
      ["fixtures/cli/broken.gleam", "--json"]
      |> should
      |> run_cli()
      |> output()
      |> start_with(golden.json_parse_prefix)
      |> or_fail_with("Expected the parse diagnostic in JSON")
    }),
    it("keeps the empty offenses list after a JSON parse failure", fn() {
      ["fixtures/cli/broken.gleam", "--json"]
      |> should
      |> run_cli()
      |> output()
      |> end_with(golden.json_parse_suffix)
      |> or_fail_with("Expected the empty offenses list")
    }),
    it("lints an absolute file target", fn() {
      // The target is absolute; the leading slash must survive the canonical
      // form.
      [packages.cwd() <> "/fixtures/cli/clean.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the clean file to exit 0")
    }),
    it("canonicalizes the root target and reports the missing package", fn() {
      // The target is the filesystem root. The canonical form keeps the
      // leading slash, and discovery finds no package at or above it.
      ["/"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.root_target)
      |> or_fail_with("Expected the root target's no-package diagnostic")
    }),
    it("lints an absolute directory target", fn() {
      // The offenses carry the absolute target's spelling, and the run sees
      // the same files the relative target does.
      [packages.cwd() <> "/fixtures/cli"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected the broken fixture to exit 2")
    }),
    it(
      "keeps the absolute spelling in the offenses of an absolute target",
      fn() {
        [packages.cwd() <> "/fixtures/cli"]
        |> should
        |> run_cli()
        |> output()
        |> contain_string(packages.cwd() <> "/fixtures/cli/pool.gleam:1:1:")
        |> or_fail_with("Expected the absolute path in the offense")
      },
    ),
    it("sees the same files the relative target does", fn() {
      [packages.cwd() <> "/fixtures/cli"]
      |> should
      |> run_cli()
      |> output()
      |> end_with("\n10 offense(s)\n1 diagnostic(s)")
      |> or_fail_with("Expected the same run as the relative target")
    }),
    it("sorts diagnostics by path like the offenses", fn() {
      // The targets are given in the order that the sort must fix.
      ["fixtures/cli/notes.txt", "fixtures/cli/broken.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.diagnostics_sorted)
      |> or_fail_with("Expected the diagnostics sorted by path")
    }),
    it("keeps both diagnostics of a doubly-targeted locked directory", fn() {
      // The locked directory is walked from its parent and targeted itself,
      // and each route reports it.
      let dir = packages.double_locked()
      let ran = [dir, dir <> "/sub"] |> should |> run_cli()
      packages.clear_double_locked()
      ran
      |> output()
      |> be_equal(golden.double_locked)
      |> or_fail_with("Expected both routes to report the locked directory")
    }),
    it("exits 0 for a warning-only run by default", fn() {
      // A package whose only offense is a warning.
      let root = packages.warn_package("off-exit", False)
      [root <> "/src"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the warning-only run to exit 0")
    }),
    it("shows the warning in the human form of a warning-only run", fn() {
      let root = packages.warn_package("off-output", False)
      [root <> "/src"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.warn_only_off("off-output"))
      |> or_fail_with("Expected the warning in the output")
    }),
    it("exits 1 for a warning-only run when warn_fails is on", fn() {
      // The same package with warn_fails on.
      let root = packages.warn_package("on", True)
      [root <> "/src"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected warn_fails to make the warning fail the run")
    }),
    it("takes paths after the separator", fn() {
      // Everything after `--` is a path, even a flag-shaped one.
      ["--", "fixtures/cli/clean.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(0)
      |> or_fail_with("Expected the path after the separator to lint")
    }),
    it("applies the configured severities", fn() {
      // The module prefix is a warning, the error discard is off, and the
      // nested case is an error.
      let root = packages.config_package("severities")
      ["--json", root <> "/src/mixed.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.json_severities)
      |> or_fail_with("Expected the config's severities in the offenses")
    }),
    it("applies a rule's exclude globs", fn() {
      // The rule exclude covers src/named, so the module prefix of pool_open
      // does not fire; the nested case does.
      let root = packages.config_package("exclude")
      ["--json", root <> "/src/named/pool.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.json_rule_exclude)
      |> or_fail_with("Expected the excluded rule to stay silent")
    }),
    it("applies the global exclude over a walked directory", fn() {
      // The walk covers three files; whole_file.gleam is excluded by the
      // global glob.
      let root = packages.config_package("walk-exit")
      [root <> "/src"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected the offenses to exit 1")
    }),
    it("keeps the excluded file out of the walked package", fn() {
      let root = packages.config_package("walk-output")
      [root <> "/src"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.config_package_walk("walk-output"))
      |> or_fail_with("Expected the excluded file to stay out")
    }),
    it("walks the repo root when the target is the current directory", fn() {
      // The explicit "." target walks the whole repo under the repo's
      // config: the corpus and the root fixtures offend, the test fixtures
      // are excluded, and the off discard rule stays silent.
      ["."]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.repo_walk)
      |> or_fail_with("Expected the repo walk under the repo's config")
    }),
    it(
      "honors the configured paths, excludes, and severities with no paths",
      fn() {
        // The no-argument run discovers the package from the current directory
        // and loads its config. The config's paths are src and test, so the
        // root fixtures and the corpus are not walked: a root walk would
        // report their deliberate offenses. The exclude keeps test/fixtures
        // out, and the config's off severity keeps the raw discard in
        // discard_probe.gleam silent: with the rule on, the run would exit 1.
        []
        |> should
        |> run_cli()
        |> exit_code()
        |> be_equal(0)
        |> or_fail_with("Expected the configured run to be clean")
      },
    ),
    it("carries the path and message in JSON diagnostics", fn() {
      // The message detail is glance's, so pin the shape around it.
      ["--json", "fixtures/cli/broken.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> start_with(golden.json_parse_prefix)
      |> or_fail_with("Expected the diagnostic with its path")
    }),
    it("reports a target behind a non-directory as a diagnostic", fn() {
      // A plain file stands where a directory should be, so the manifest
      // stat fails with not-a-directory.
      let file = packages.notdir()
      let ran = [file <> "/x.gleam"] |> should |> run_cli()
      packages.clear_notdir()
      ran
      |> output()
      |> be_equal(golden.not_a_directory)
      |> or_fail_with("Expected the not-a-directory diagnostic")
    }),
    it("compares offenses that share path, line, and column", fn() {
      // The two stale suppressions sit at the same byte, so their offenses
      // share path, line, and column, and the sort falls through to the
      // rule.
      ["fixtures/cli/twin.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected the stale suppressions to exit 1")
    }),
    it("keeps both stale suppressions at the same spot", fn() {
      ["fixtures/cli/twin.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.twin_stale)
      |> or_fail_with("Expected both stale suppressions at the same spot")
    }),
    it("reports a config error and exits 2", fn() {
      // A package whose config names a key the strict validator does not
      // know.
      let _root = packages.bad_config_package()
      ["build/test-cli-bad/src/anything.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.bad_config)
      |> or_fail_with("Expected the unknown key to be named")
    }),
    it("reports a target it cannot stat as a diagnostic", fn() {
      // Discovery stats the package manifest inside the target's directory
      // first, so the stat failure surfaces there.
      let locked = "build/locked-target"
      packages.locked_dir(locked)
      let ran = [locked <> "/x.gleam"] |> should |> run_cli()
      packages.unlock(locked)
      packages.remove([locked])
      ran
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected an unreadable target to exit 2")
    }),
    it("pins the stat-failure diagnostic of an unreadable target", fn() {
      // Discovery stats the package manifest inside the locked directory,
      // and the stat failure is the diagnostic.
      let locked = "build/locked-stat"
      packages.locked_dir(locked)
      let ran = [locked <> "/x.gleam"] |> should |> run_cli()
      packages.unlock(locked)
      packages.remove([locked])
      ran
      |> output()
      |> be_equal(golden.locked_manifest("locked-stat"))
      |> or_fail_with("Expected the manifest stat failure as the diagnostic")
    }),
    it("reports a target whose name is too long as a diagnostic", fn() {
      // A component past the filesystem's name limit makes the target's own
      // stat fail with too-long-name, while the ancestor stats for discovery
      // stay short and succeed.
      let target = packages.long_name_target()
      let ran = [target] |> should |> run_cli()
      packages.clear_long_name()
      ran
      |> output()
      |> be_equal(
        target
        <> ": could not read "
        <> target
        <> ": File name too long\n0 offense(s)\n1 diagnostic(s)",
      )
      |> or_fail_with("Expected the too-long name as the diagnostic")
    }),
    it("reports a locked target's unreadable walk as a diagnostic", fn() {
      // The target is a directory, so discovery checks it first; the locked
      // directory makes its manifest stat fail, and the failure is the
      // diagnostic, not an empty walk.
      let locked = "build/locked-walk"
      packages.locked_dir(locked)
      let ran = [locked] |> should |> run_cli()
      packages.unlock(locked)
      packages.remove([locked])
      ran
      |> output()
      |> be_equal(golden.locked_manifest("locked-walk"))
      |> or_fail_with("Expected the locked manifest as the diagnostic")
    }),
    it("diagnoses the entries whose stat fails inside a walked directory", fn() {
      // A tree of its own under build/, so the no-argument walk never meets
      // its locked entries. The manifest sits in the tree's parent, the
      // directory discovery reaches for a target, so the tree resolves to
      // the default config and both rules run. A locked directory and a
      // symlink into it: the directory cannot be read, the symlink's stat
      // follows into it and fails. The files beside them still offend.
      let dir = packages.locked_tree()
      let ran = [dir] |> should |> run_cli()
      packages.clear_locked_tree()
      ran
      |> output()
      |> be_equal(golden.locked_tree)
      |> or_fail_with(
        "Expected the broken entries as diagnostics and the files as offenses",
      )
    }),
    it("reports an explicit non-Gleam file target as a diagnostic", fn() {
      // The target is a file, and the tool lints Gleam source only.
      ["fixtures/cli/notes.txt"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.non_gleam_file)
      |> or_fail_with("Expected the not-a-Gleam-file diagnostic")
    }),
    it("walks an artifact-named directory outside a package root", fn() {
      // A readable but not traversable directory: reading it works, statting
      // anything inside it fails. Its gen/ entry is checked against the
      // package-root rule, the stat fails, and the entry is treated as
      // source like any other — which then fails its own stat, a diagnostic.
      let dir = packages.pkgmix()
      let ran = [dir] |> should |> run_cli()
      packages.clear_pkgmix()
      ran
      |> output()
      |> be_equal(golden.pkgmix_stat_failure)
      |> or_fail_with("Expected the stat failure inside the locked directory")
    }),
    it("skips a symlink cycle instead of following it forever", fn() {
      // A directory whose symlink points back at itself. The walk records
      // each directory's fingerprint and skips a directory it has already
      // walked.
      let dir = packages.cycle()
      let ran = [dir] |> should |> run_cli()
      packages.clear_cycle()
      ran
      |> output()
      |> be_equal(golden.cycle_skipped)
      |> or_fail_with("Expected the cycle to be skipped without looping")
    }),
    it(
      "walks a parent target with the package root stripped from snapshots",
      fn() {
        // The target walks up one directory. Discovery finds the package at
        // fixtures/cli among the target's ancestors, the files keep the
        // target's spelling in the output, and the snapshot paths are
        // root-relative.
        ["fixtures/cli/.."]
        |> should
        |> run_cli()
        |> output()
        |> be_equal(golden.parent_walk)
        |> or_fail_with("Expected the parent walk with root-relative snapshots")
      },
    ),
    it("compares offenses that share path and line but differ in column", fn() {
      // The nested case and the error discard sit on the same line at
      // different columns, so the sort reaches the column comparison.
      ["fixtures/cli/same_line.gleam"]
      |> should
      |> run_cli()
      |> exit_code()
      |> be_equal(1)
      |> or_fail_with("Expected the two offenses to exit 1")
    }),
    it("orders the same-line offenses by column", fn() {
      ["fixtures/cli/same_line.gleam"]
      |> should
      |> run_cli()
      |> output()
      |> be_equal(golden.same_line_pair)
      |> or_fail_with("Expected the offenses ordered by column")
    }),
    it("reports a target whose stat follows into a locked directory", fn() {
      // A symlink stands where the target is given; the symlink exists, but
      // following it into the locked directory fails.
      let link = packages.expand_target("exit")
      let ran = [link] |> should |> run_cli()
      packages.clear_expand_target("exit")
      ran
      |> exit_code()
      |> be_equal(2)
      |> or_fail_with("Expected the locked target to exit 2")
    }),
    it("names the followed stat failure of the expand target", fn() {
      let link = packages.expand_target("diagnostic")
      let ran = [link] |> should |> run_cli()
      packages.clear_expand_target("diagnostic")
      ran
      |> output()
      |> contain_string(golden.expand_target_follow)
      |> or_fail_with("Expected the followed stat failure to be a diagnostic")
    }),
  ])
}
