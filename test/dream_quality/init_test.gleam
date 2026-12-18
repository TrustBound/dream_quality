//// The word init: it writes the first dev/our_standards.gleam of a
//// package, blank or from a rule package, also for a package in another
//// folder. It never changes a file, and each file that it writes compiles:
//// the files in test/snippets/init are what it writes.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  BlankStandards, InitStandards, LineRule, NoNestedCase, Printed, run_in_vm,
  run_in_vm_at, run_init_in_vm, run_main_in_vm,
}
import fixtures/init_folders.{
  create_manifest, get_init_arguments, read_output, read_text, save_nested,
  set_read_only, shop_source,
}
import fixtures/packages.{create_directory_if_missing, get_current_directory}
import fixtures/projects.{
  create_init_folder, create_long_standards_project, create_named_package_folder,
  create_package_folder, create_package_toml, create_project_folder,
  create_standards_project,
}
import gleam/list.{filter, take}
import gleam/string.{contains, join, replace, split, split_once, trim_end}
import simplifile.{is_directory, is_file}

pub fn tests() -> TestSuite {
  describe("init", [
    it("names the gleam.toml that it cannot parse", fn() {
      // Arrange
      let folder = create_init_folder("toml-broken")
      save_nested(folder <> "/gleam.toml", "name = \n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not parse "
          <> get_current_directory()
          <> "/"
          <> folder
          <> "/./gleam.toml: found \n where value must be",
        errors: "",
      ))
      |> or_fail_with("Expected the file that does not parse, with its cause")
    }),
    it("writes a blank file that compiles", fn() {
      // Arrange
      let folder = create_init_folder("blank")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/blank.gleam"))
      |> or_fail_with("Expected the text of test/snippets/init/blank.gleam")
    }),
    it(
      "gives the file of the guides with one rule only the lines that the guides add",
      fn() {
        // Arrange
        let added = [
          "import dream_quality.{set_severity}",
          "import dream_quality/rules/code.{no_nested_case}",
          "import dream_quality/severity.{Warn}",
          "  |> add_rule(no_nested_case(max_depth: 2) |> set_severity(Warn))",
        ]

        // Act
        let without_added =
          read_text("test/snippets/init/one_rule.gleam")
          |> split("\n")
          |> filter(fn(line) { !list.contains(added, line) })
          |> join("\n")
          |> replace(
            "  type Standards, add_rule, create_standards, set_agent_document, set_baseline,\n  set_document,",
            "  type Standards, create_standards, set_agent_document, set_baseline,\n  set_document,",
          )

        // Assert
        without_added
        |> should
        |> be_equal(read_text("test/snippets/init/blank.gleam"))
        |> or_fail_with(
          "Expected init/one_rule.gleam to be init/blank.gleam with the rule added",
        )
      },
    ),
    it("runs the file that it writes, which stops until a rule is on", fn() {
      // Arrange
      let folder = create_init_folder("runs-blank")

      // Act
      let outcome =
        run_in_vm_at(
          folder:,
          arguments: [],
          standards: InitStandards(rules: []),
        )

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(2, read_output("no_rule")))
      |> or_fail_with("Expected the run with no rule of the guide")
    }),
    it(
      "checks the package of its folder with the file that it writes and a rule",
      fn() {
        // Arrange
        let folder = create_init_folder("runs-rule")
        save_nested(
          folder <> "/src/shop.gleam",
          "pub fn get_total() -> Int {\n  1\n}\n",
        )

        // Act
        let outcome =
          run_in_vm_at(
            folder:,
            arguments: [],
            standards: InitStandards(rules: [LineRule(line: 1)]),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "src/shop.gleam:1:1: [Test.Line]"),
          contains(
            outcome.output,
            "STANDARDS.md was written. AGENTS.md was written.",
          ),
        )
        |> should
        |> be_equal(#(1, True, True))
        |> or_fail_with(
          "Expected the problem of the file and both documents written",
        )
      },
    ),
    it(
      "writes the baseline folder with the first run that finds no problem",
      fn() {
        // Arrange
        let folder = create_init_folder("baseline-clean")
        save_nested(
          folder <> "/src/shop.gleam",
          "pub fn get_total() -> Int {\n  1\n}\n",
        )

        // Act
        let outcome =
          run_in_vm_at(
            folder:,
            arguments: [],
            standards: InitStandards(rules: [NoNestedCase(max_depth: 1)]),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "standards_baseline was written."),
          is_file(folder <> "/standards_baseline/rules.jsonl"),
        )
        |> should
        |> be_equal(#(0, True, Ok(True)))
        |> or_fail_with(
          "Expected exit 0, the line of the baseline and its folder",
        )
      },
    ),
    it(
      "writes no baseline folder while a run finds a problem, and says so",
      fn() {
        // Arrange
        let folder = create_init_folder("baseline-problem")
        save_nested(
          folder <> "/src/shop.gleam",
          "pub fn get_total() -> Int {\n  1\n}\n",
        )

        // Act
        let outcome =
          run_in_vm_at(
            folder:,
            arguments: [],
            standards: InitStandards(rules: [LineRule(line: 1)]),
          )

        // Assert
        #(
          outcome.exit_code,
          contains(
            outcome.output,
            "standards_baseline was not written, because the run found a problem that it does not have.",
          ),
          is_directory(folder <> "/standards_baseline"),
        )
        |> should
        |> be_equal(#(1, True, Ok(False)))
        |> or_fail_with(
          "Expected exit 1, the line of the baseline, and no folder",
        )
      },
    ),
    it(
      "writes the baseline folder when the problems of the rule are recorded, and passes",
      fn() {
        // Arrange
        let folder = create_init_folder("baseline-record")
        save_nested(
          folder <> "/src/shop.gleam",
          "pub fn get_total() -> Int {\n  1\n}\n",
        )
        let standards = InitStandards(rules: [LineRule(line: 1)])
        let _ =
          run_in_vm_at(
            folder:,
            arguments: ["baseline", "record", "Test.Line"],
            standards:,
          )

        // Act
        let outcome = run_in_vm_at(folder:, arguments: [], standards:)

        // Assert
        #(
          outcome.exit_code,
          contains(outcome.output, "Baseline: 1 problem in 1 file"),
          is_file(folder <> "/standards_baseline/src/shop.gleam.jsonl"),
        )
        |> should
        |> be_equal(#(0, True, Ok(True)))
        |> or_fail_with(
          "Expected the recorded problem to pass, with its line in the folder",
        )
      },
    ),
    it("says what to do after a blank start", fn() {
      // Arrange
      let folder = create_init_folder("blank-text")

      // Act
      let outcome =
        run_init_in_vm(arguments: get_init_arguments("init_blank"), folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: read_output("init_blank"),
        errors: "",
      ))
      |> or_fail_with(
        "Expected the text of test/snippets/output/init_blank.txt",
      )
    }),
    it("writes a file that starts from a rule package", fn() {
      // Arrange
      let folder = create_package_folder("package", source: shop_source())

      // Act
      let _ = run_init_in_vm(arguments: ["--package=shop_standards"], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/package.gleam"))
      |> or_fail_with("Expected the text of test/snippets/init/package.gleam")
    }),
    it("says what to do after a start from a rule package", fn() {
      // Arrange
      let folder = create_package_folder("package-text", source: shop_source())

      // Act
      let outcome =
        run_init_in_vm(arguments: get_init_arguments("init_package"), folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: read_output("init_package"),
        errors: "",
      ))
      |> or_fail_with(
        "Expected the text of test/snippets/output/init_package.txt",
      )
    }),
    it("writes the standards of a package in the folder above", fn() {
      // Arrange
      let folder = create_standards_project("root")

      // Act
      let _ = run_init_in_vm(arguments: ["--root=.."], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/root.gleam"))
      |> or_fail_with("Expected the text of test/snippets/init/root.gleam")
    }),
    it("says where the standards look after a start with --root", fn() {
      // Arrange
      let folder = create_standards_project("root-text")

      // Act
      let outcome =
        run_init_in_vm(arguments: get_init_arguments("init_root"), folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: read_output("init_root"),
        errors: "",
      ))
      |> or_fail_with("Expected the text of test/snippets/output/init_root.txt")
    }),
    it("leaves out no folder when this folder is outside the root", fn() {
      // Arrange
      let other = create_init_folder("root-other")
      let folder = create_init_folder("root-outside")
      let _ = other

      // Act
      let _ =
        run_init_in_vm(
          arguments: [
            "--root=../test-init-root-other",
            "--package=shop_standards",
          ],
          folder:,
        )
      let outcome =
        run_init_in_vm(arguments: ["--root=../test-init-root-other"], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")
      let _ = outcome

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command_line}\nimport dream_quality/standards.{\n  type Standards, create_standards, set_agent_document, set_baseline,\n  set_document, set_root,\n}\n\npub fn main() -> Nil {\n  run_command_line(create_shop_standards())\n}\n\n/// The standards of the package, for `main`.\npub fn create_shop_standards() -> Standards {\n  create_standards()\n  |> set_root(\"../test-init-root-other\")\n  |> set_document(\"STANDARDS.md\")\n  |> set_baseline(\"standards_baseline\")\n  |> set_agent_document(\"AGENTS.md\")\n}\n",
      )
      |> or_fail_with("Expected set_root, and no set_exclude")
    }),
    it("never changes a file that is there", fn() {
      // Arrange
      let folder = create_init_folder("exists")
      save_nested(folder <> "/dev/our_standards.gleam", "keep")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal("keep")
      |> or_fail_with("Expected the file to stay as it was")
    }),
    it("writes AGENTS.md with the two markers of the package", fn() {
      // Arrange
      let folder = create_init_folder("agents-new")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/AGENTS.md")

      // Assert
      written
      |> should
      |> be_equal(
        "# Agents\n\n<!-- dream_quality:agents:start shop -->\n\n<!-- dream_quality:agents:end shop -->\n",
      )
      |> or_fail_with("Expected the markers of shop")
    }),
    it(
      "never changes an AGENTS.md that is there, and prints the two lines to add",
      fn() {
        // Arrange
        let folder = create_init_folder("agents-kept")
        save_nested(folder <> "/AGENTS.md", "# Ours\r\nÜ\n")

        // Act
        let outcome = run_init_in_vm(arguments: [], folder:)
        let kept = read_text(folder <> "/AGENTS.md")

        // Assert
        #(outcome.exit_code, outcome.output, kept)
        |> should
        |> be_equal(#(
          0,
          "Wrote dev/our_standards.gleam and STANDARDS.md.\nEach full run writes the rules into STANDARDS.md, between its two markers. Your own text around them stays.\nAGENTS.md exists, so init did not change it. Each full run writes the rules for agents between these two lines in it, so add them if they are not there:\n<!-- dream_quality:agents:start shop -->\n<!-- dream_quality:agents:end shop -->\nA full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.\nTo accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE\nFor no baseline, remove the line set_baseline.\n\nNo rule is on yet. Next:\n1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html\n2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html\n3. Run the checks: gleam run -m our_standards\nUntil you add a rule, the run says that no rule is on, and stops with exit code 2.",
          "# Ours\r\nÜ\n",
        ))
        |> or_fail_with("Expected the file as it was, and the two lines")
      },
    ),
    it("names only the module when STANDARDS.md and AGENTS.md are there", fn() {
      // Arrange
      let folder = create_init_folder("both-kept")
      save_nested(folder <> "/STANDARDS.md", "# Ours\n")
      save_nested(folder <> "/AGENTS.md", "# Ours\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      split_once(outcome.output, "\n")
      |> should
      |> be_equal(
        Ok(#(
          "Wrote dev/our_standards.gleam.",
          "STANDARDS.md exists, so init did not change it. Each full run writes the rules between the lines <!-- dream_quality:start --> and <!-- dream_quality:end --> in it, so add them if they are not there.\nAGENTS.md exists, so init did not change it. Each full run writes the rules for agents between these two lines in it, so add them if they are not there:\n<!-- dream_quality:agents:start shop -->\n<!-- dream_quality:agents:end shop -->\nA full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.\nTo accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE\nFor no baseline, remove the line set_baseline.\n\nNo rule is on yet. Next:\n1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html\n2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html\n3. Run the checks: gleam run -m our_standards\nUntil you add a rule, the run says that no rule is on, and stops with exit code 2.",
        )),
      )
      |> or_fail_with("Expected only the module to be written")
    }),
    it("never changes a STANDARDS.md that is there", fn() {
      // Arrange
      let folder = create_init_folder("standards-kept")
      save_nested(folder <> "/STANDARDS.md", "# Ours\r\n")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/STANDARDS.md")

      // Assert
      written
      |> should
      |> be_equal("# Ours\r\n")
      |> or_fail_with("Expected STANDARDS.md to stay as it was")
    }),
    it("says how to add the markers to a STANDARDS.md that is there", fn() {
      // Arrange
      let folder = create_init_folder("standards-kept-text")
      save_nested(folder <> "/STANDARDS.md", "# Ours\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 0,
        output: "Wrote dev/our_standards.gleam and AGENTS.md.\nSTANDARDS.md exists, so init did not change it. Each full run writes the rules between the lines <!-- dream_quality:start --> and <!-- dream_quality:end --> in it, so add them if they are not there.\nEach full run writes the rules for agents into AGENTS.md, between its two markers. Your own text around them stays.\nA full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.\nTo accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE\nFor no baseline, remove the line set_baseline.\n\nNo rule is on yet. Next:\n1. Pick rules from the list of all rules: https://hexdocs.pm/dream_quality/rules.html\n2. Add each one to the file with add_rule. The guide shows how: https://hexdocs.pm/dream_quality/choosing-rules.html\n3. Run the checks: gleam run -m our_standards\nUntil you add a rule, the run says that no rule is on, and stops with exit code 2.",
        errors: "",
      ))
      |> or_fail_with("Expected the lines to add")
    }),
    it("says why when the file is there", fn() {
      // Arrange
      let folder = create_init_folder("exists-text")
      save_nested(folder <> "/dev/our_standards.gleam", "keep")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "dev/our_standards.gleam is there already, and init never changes a file. Change it yourself, or remove it and run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package name with a capital letter", fn() {
      // Arrange
      let folder = "build/test-init-name-capital"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"Shop\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"Shop\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package name with a hyphen", fn() {
      // Arrange
      let folder = "build/test-init-name-hyphen"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"my-shop\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"my-shop\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package name that starts with a digit", fn() {
      // Arrange
      let folder = "build/test-init-name-digit"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"1shop\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"1shop\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package name that starts with _", fn() {
      // Arrange
      let folder = "build/test-init-name-underscore"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"_shop\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"_shop\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses an empty package name", fn() {
      // Arrange
      let folder = "build/test-init-name-empty"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses the name of the folder when gleam.toml has no name", fn() {
      // Arrange
      let folder = "build/test-init-no-name"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "version = \"1.0.0\"\n")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the name of the package, \"test-init-no-name\", is not a Gleam name, so init cannot name the function create_<name>_standards: give gleam.toml a name of lower-case letters, digits and _ that starts with a letter, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("writes nothing when it refuses the name of the package", fn() {
      // Arrange
      let folder = "build/test-init-name-nothing"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"My Shop\"\n")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = [
        is_file(folder <> "/dev/our_standards.gleam"),
        is_file(folder <> "/STANDARDS.md"),
        is_file(folder <> "/AGENTS.md"),
      ]

      // Assert
      written
      |> should
      |> be_equal([Ok(False), Ok(False), Ok(False)])
      |> or_fail_with("Expected no file")
    }),
    it("keeps the digits and the _ of the package name", fn() {
      // Arrange
      let folder = "build/test-init-name-digits"
      create_project_folder(folder)
      save_nested(folder <> "/gleam.toml", "name = \"shop_2\"\n")

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> contain_string(
        "  run_command_line(create_shop_2_standards())\n}\n\n/// The standards of the package, for `main`.\npub fn create_shop_2_standards() -> Standards {\n",
      )
      |> or_fail_with("Expected create_shop_2_standards")
    }),
    it("breaks the call in main as gleam format does", fn() {
      // Arrange
      let folder = "build/test-init-name-long"
      create_project_folder(folder)
      save_nested(
        folder <> "/gleam.toml",
        "name = \"a_shop_with_a_name_long_enough_to_break_the_call\"\n",
      )

      // Act
      let _ = run_init_in_vm(arguments: [], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> contain_string(
        "pub fn main() -> Nil {\n  run_command_line(\n    create_a_shop_with_a_name_long_enough_to_break_the_call_standards(),\n  )\n}\n",
      )
      |> or_fail_with("Expected the call on lines of its own")
    }),
    it("refuses a folder with no gleam.toml", fn() {
      // Arrange
      let folder = "build/test-init-none"
      create_project_folder(folder)

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "this folder has no gleam.toml: run init in the folder of a Gleam package, or make one with gleam new",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a root with no gleam.toml", fn() {
      // Arrange
      let folder = create_init_folder("root-none")

      // Act
      let outcome = run_init_in_vm(arguments: ["--root=src"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "the folder src of --root has no gleam.toml: give the folder of the package that the standards check, relative to this folder",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses an unknown argument", fn() {
      // Arrange
      let folder = create_init_folder("unknown")

      // Act
      let outcome = run_init_in_vm(arguments: ["--force"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "unknown argument of init: --force. init takes --package=NAME and --root=FOLDER",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package with no name", fn() {
      // Arrange
      let folder = create_init_folder("empty-name")

      // Act
      let outcome = run_init_in_vm(arguments: ["--package="], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "unknown argument of init: --package=. init takes --package=NAME and --root=FOLDER",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a root with no folder", fn() {
      // Arrange
      let folder = create_init_folder("empty-root")

      // Act
      let outcome = run_init_in_vm(arguments: ["--root="], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "unknown argument of init: --root=. init takes --package=NAME and --root=FOLDER",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("asks to add the package when there is no manifest", fn() {
      // Arrange
      let folder = create_init_folder("no-manifest")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "this package has no manifest.toml yet: add the rule package with gleam add, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("asks to add a package that is not a dependency", fn() {
      // Arrange
      let folder =
        create_package_folder("not-dependency", source: shop_source())

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=other_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "other_standards is not a dependency of this package: add it with gleam add --dev other_standards, or with gleam add other_standards in a project of its own, then run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest does not parse", fn() {
      // Arrange
      let folder = create_init_folder("bad-manifest")
      save_nested(folder <> "/manifest.toml", "packages = [")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "manifest.toml does not parse: found EOF where value must be. Remove it, and let gleam write it again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest has no packages", fn() {
      // Arrange
      let folder = create_init_folder("no-packages")
      save_nested(folder <> "/manifest.toml", "packages = 1\n")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "manifest.toml has no list of packages: the key packages is Int, not Array. Remove it, and let gleam write it again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest has no key of packages", fn() {
      // Arrange
      let folder = create_init_folder("no-packages-key")
      save_nested(folder <> "/manifest.toml", "other = 1\n")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "manifest.toml has no list of packages: no key packages. Remove it, and let gleam write it again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why the source of a package cannot be read", fn() {
      // Arrange
      let folder = create_init_folder("no-source")
      save_nested(
        folder <> "/manifest.toml",
        create_manifest("shop_standards", source: "local", path: "../nowhere"),
      )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not read ../nowhere/src/shop_standards.gleam: No such file or directory",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says where the source of a package does not parse", fn() {
      // Arrange
      let folder =
        create_package_folder("unparseable", source: "pub fn broken( {\n")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-unparseable-source/src/shop_standards.gleam does not parse at line 1, column 16, so init wrote nothing",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it(
      "finds no package in a package with no function that gives a package",
      fn() {
        // Arrange
        let name = "no-function"
        let folder =
          create_package_folder(
            name,
            source: "import dream_quality.{type Rule}\n\npub fn no_nested_case() -> Rule {\n  todo\n}\n",
          )

        // Act
        let outcome =
          run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "../test-init-"
            <> name
            <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
          errors: "",
        ))
        |> or_fail_with("Expected exit code 2 and the reason")
      },
    ),
    it("finds no package in a private function", fn() {
      // Arrange
      let name = "private"
      let folder =
        create_package_folder(
          name,
          source: "import dream_quality.{type RulePackage}\n\nfn create() -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("finds no package in a function with a parameter", fn() {
      // Arrange
      let name = "params"
      let folder =
        create_package_folder(
          name,
          source: "import dream_quality.{type RulePackage}\n\npub fn create(name: String) -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it(
      "finds no package in a type of the same name that is not of the tool",
      fn() {
        // Arrange
        let name = "own-type"
        let folder =
          create_package_folder(
            name,
            source: "pub type RulePackage {\n  RulePackage\n}\n\npub fn create() -> RulePackage {\n  RulePackage\n}\n",
          )

        // Act
        let outcome =
          run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "../test-init-"
            <> name
            <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
          errors: "",
        ))
        |> or_fail_with("Expected exit code 2 and the reason")
      },
    ),
    it("finds no package in a function with no return type", fn() {
      // Arrange
      let name = "no-return"
      let folder =
        create_package_folder(name, source: "pub fn create() {\n  todo\n}\n")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("finds no package in a type with parameters", fn() {
      // Arrange
      let name = "generic"
      let folder =
        create_package_folder(
          name,
          source: "import dream_quality.{type RulePackage}\n\npub fn create() -> RulePackage(a) {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses to choose between two packages", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "two",
          source: "import dream_quality.{type RulePackage}\n\npub fn create_a() -> RulePackage {\n  todo\n}\n\npub fn create_b() -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-two-source/src/shop_standards.gleam has more than one public function that gives a RulePackage: create_a, create_b. init cannot choose, so it wrote nothing. Write dev/our_standards.gleam yourself, with the one that you want",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot check for gleam.toml", fn() {
      // Arrange
      let folder = create_init_folder("file-folder")

      // Act
      let outcome = run_init_in_vm(arguments: ["--root=gleam.toml"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not read gleam.toml/gleam.toml: Not a directory",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot check for the file", fn() {
      // Arrange
      let folder = create_init_folder("dev-file")
      save_nested(folder <> "/dev", "a file")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not read dev/our_standards.gleam: Not a directory",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot read the manifest", fn() {
      // Arrange
      let folder = create_init_folder("manifest-folder")
      create_directory_if_missing(folder <> "/manifest.toml")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not read manifest.toml: Is a directory",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot write the file", fn() {
      // Arrange
      let folder = create_init_folder("locked")
      create_directory_if_missing(folder <> "/dev")
      set_read_only(folder <> "/dev")

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "could not write dev/our_standards.gleam: Permission denied",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says where the source of a package ends too soon", fn() {
      // Arrange
      let folder = create_package_folder("cut-short", source: "pub fn broken(")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-cut-short-source/src/shop_standards.gleam does not parse at line 1, column 15, so init wrote nothing",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("finds no package through a discarded module", fn() {
      // Arrange
      let name = "discarded"
      let folder =
        create_package_folder(
          name,
          source: "import dream_quality as _tool\n\npub fn create() -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says that a key of the manifest is there two times", fn() {
      // Arrange
      let folder = create_init_folder("twice")
      save_nested(folder <> "/manifest.toml", "packages = []\npackages = []\n")

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "manifest.toml does not parse: the key packages is there two times. Remove it, and let gleam write it again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("writes a root from the root of the file system as it is", fn() {
      // Arrange
      let _ = create_init_folder("absolute-target")
      let folder = create_init_folder("absolute")
      let root =
        "/.." <> get_current_directory() <> "/build/test-init-absolute-target"

      // Act
      let _ = run_init_in_vm(arguments: ["--root=" <> root], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command_line}\nimport dream_quality/standards.{\n  type Standards, create_standards, set_agent_document, set_baseline,\n  set_document, set_root,\n}\n\npub fn main() -> Nil {\n  run_command_line(create_shop_standards())\n}\n\n/// The standards of the package, for `main`.\npub fn create_shop_standards() -> Standards {\n  create_standards()\n  |> set_root(\n    \""
        <> root
        <> "\",\n  )\n  |> set_document(\"STANDARDS.md\")\n  |> set_baseline(\"standards_baseline\")\n  |> set_agent_document(\"AGENTS.md\")\n}\n",
      )
      |> or_fail_with("Expected the root as given, on its own line")
    }),
    it("refuses to change the file of this package", fn() {
      // Arrange
      let folder = "."

      // Act
      let outcome = run_init_in_vm(arguments: [], folder:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "dev/our_standards.gleam is there already, and init never changes a file. Change it yourself, or remove it and run init again",
        errors: "",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it(
      "puts a name of the import on a new line when it passes 80 characters",
      fn() {
        // Arrange
        let root = create_package_folder("fill", source: shop_source())
        let folder = root <> "/app"
        create_package_toml(folder, name: "app")
        save_nested(
          folder <> "/manifest.toml",
          create_manifest(
            "shop_standards",
            source: "local",
            path: "../../test-init-fill-source",
          ),
        )

        // Act
        let _ =
          run_init_in_vm(
            arguments: ["--root=..", "--package=shop_standards"],
            folder:,
          )
        let written = read_text(folder <> "/dev/our_standards.gleam")

        // Assert
        take(split(written, "\n"), 5)
        |> should
        |> be_equal([
          "import dream_quality/command.{run_command_line}",
          "import dream_quality/standards.{",
          "  type Standards, add_package, create_standards, set_agent_document,",
          "  set_baseline, set_document, set_exclude, set_root,",
          "}",
        ])
        |> or_fail_with("Expected the names filled to 80 characters")
      },
    ),
    it("writes a root and a rule package together", fn() {
      // Arrange
      let _ = create_init_folder("both-root")
      let folder = create_package_folder("both", source: shop_source())

      // Act
      let _ =
        run_init_in_vm(
          arguments: [
            "--root=../test-init-both-root",
            "--package=shop_standards",
          ],
          folder:,
        )
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command_line}\nimport dream_quality/standards.{\n  type Standards, add_package, create_standards, set_agent_document,\n  set_baseline, set_document, set_root,\n}\nimport shop_standards\n\npub fn main() -> Nil {\n  run_command_line(create_shop_standards())\n}\n\n/// The standards of the package, for `main`.\npub fn create_shop_standards() -> Standards {\n  create_standards()\n  |> add_package(shop_standards.create_shop_standards())\n  |> set_root(\"../test-init-both-root\")\n  |> set_document(\"STANDARDS.md\")\n  |> set_baseline(\"standards_baseline\")\n  |> set_agent_document(\"AGENTS.md\")\n}\n",
      )
      |> or_fail_with("Expected the root and the package")
    }),
    it("runs the module that init writes", fn() {
      // Arrange
      let script = read_text("test/snippets/commands/run.sh")

      // Act
      let command = trim_end(script)

      // Assert
      command
      |> should
      |> be_equal("gleam run -m our_standards")
      |> or_fail_with("Expected the module of dev/our_standards.gleam")
    }),
    it("is in the help of the command", fn() {
      // Arrange
      let arguments = ["--help"]

      // Act
      let outcome = run_in_vm(arguments:, standards: BlankStandards)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "gleam run -m dream_quality -- init [--package=NAME] [--root=FOLDER]",
      )
      |> or_fail_with("Expected init in the usage")
    }),
    it("says that no rule checks the code with no word init", fn() {
      // Arrange
      let arguments = []

      // Act
      let outcome = run_main_in_vm(arguments:)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "No rule that checks the code is on, so nothing was checked: the four rules of the exceptions only check the nolint comments for other rules. Add a rule to your standards with add_rule, such as add_rule(no_nested_case(max_depth: 1)) from dream_quality/rules/code.",
        errors: "",
      ))
      |> or_fail_with("Expected the run with no rule")
    }),
    it("finds the package through a type under another name", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "alias-type",
          source: "import dream_quality.{type RulePackage as Pack}\n\npub fn create() -> Pack {\n  todo\n}\n",
        )

      // Act
      let _ = run_init_in_vm(arguments: ["--package=shop_standards"], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> contain_string("|> add_package(create())")
      |> or_fail_with("Expected the function to be found")
    }),
    it("finds the package through a module under another name", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "alias-module",
          source: "import dream_quality as tool\n\npub fn create() -> tool.RulePackage {\n  todo\n}\n",
        )

      // Act
      let _ = run_init_in_vm(arguments: ["--package=shop_standards"], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> contain_string("|> add_package(create())")
      |> or_fail_with("Expected the function to be found")
    }),
    it("finds the package through the name of the module", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "qualified",
          source: "import dream_quality\n\npub fn create() -> dream_quality.RulePackage {\n  todo\n}\n",
        )

      // Act
      let _ = run_init_in_vm(arguments: ["--package=shop_standards"], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> contain_string("|> add_package(create())")
      |> or_fail_with("Expected the function to be found")
    }),
    it("reads a package that Gleam downloaded", fn() {
      // Arrange
      let folder = create_init_folder("hex")
      save_nested(
        folder <> "/manifest.toml",
        create_manifest("shop_standards", source: "hex", path: ""),
      )
      save_nested(
        folder <> "/build/packages/shop_standards/src/shop_standards.gleam",
        shop_source(),
      )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(0)
      |> or_fail_with("Expected the package in build/packages")
    }),
    it("says how to change a rule of a package with no rule function", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "no-rules",
          source: "import dream_quality.{type RulePackage}\n\npub fn create() -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let outcome =
        run_init_in_vm(arguments: ["--package=shop_standards"], folder:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "Wrote dev/our_standards.gleam, STANDARDS.md and AGENTS.md.\nEach full run writes the rules into STANDARDS.md, between its two markers. Your own text around them stays.\nEach full run writes the rules for agents into AGENTS.md, between its two markers. Your own text around them stays.\nA full run with no problem outside the baseline writes it into standards_baseline. Commit that folder with your code.\nTo accept the problems that a rule finds now, run: gleam run -m our_standards -- baseline record RULE\nFor no baseline, remove the line set_baseline.\n\nAll rules of shop_standards are on. Next:\n1. Run the checks: gleam run -m our_standards\n2. Change a rule with set_rule, and give it your form of the rule.\n3. Turn a rule off with set_rule and set_severity(Off).\nEach run shows what you changed.",
      )
      |> or_fail_with("Expected the steps with no example")
    }),
    it("breaks long lines as gleam format does", fn() {
      // Arrange
      let name =
        "a_package_with_a_name_long_enough_to_break_the_line_of_its_import"
      let folder =
        create_named_package_folder(
          "long",
          name: name,
          source: "import dream_quality.{type RulePackage}\n\npub fn create_the_standards_of_a_team_with_a_very_long_name_indeed() -> RulePackage {\n  todo\n}\n",
        )

      // Act
      let _ = run_init_in_vm(arguments: ["--package=" <> name], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/long.txt"))
      |> or_fail_with("Expected the text that gleam format gives")
    }),
    it("breaks a long root and its exclude as gleam format does", fn() {
      // Arrange
      let folder = create_long_standards_project()

      // Act
      let _ = run_init_in_vm(arguments: ["--root=.."], folder:)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/long_root.txt"))
      |> or_fail_with("Expected the text that gleam format gives")
    }),
    it("is refused by the module of a package", fn() {
      // Arrange
      let arguments = ["init"]

      // Act
      let outcome = run_in_vm(arguments:, standards: BlankStandards)

      // Assert
      outcome
      |> should
      |> be_equal(Printed(
        exit_code: 2,
        output: "init writes the first standards of a package, and starts with gleam run -m dream_quality -- init. Add --help to see the options",
        errors: "",
      ))
      |> or_fail_with("Expected init to belong to dream_quality")
    }),
  ])
}
