//// The files of the standards that a full run writes from the rules:
//// `STANDARDS.md` and `AGENTS.md`, between their markers.

import dream_quality/command.{run_standards}
import dream_quality/standards.{AtEachCommit, InPullRequest}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  AgentStandards, DocumentedStandards, GuidedStandards, PlainDocumentedStandards,
  SettingStandards, UnstoppedStandards, run_in_vm,
}
import fixtures/git_branches.{start_branch}
import fixtures/init_folders.{
  read_output, read_text, set_read_only, set_windows_line_ends,
}
import fixtures/packages.{save_file}
import fixtures/projects.{create_package_with, start_repository}
import gleam/list.{filter}
import gleam/option.{None, Some}
import gleam/string.{contains, repeat, split, split_once, starts_with}
import simplifile.{is_file, write}
import snippets/rules/documented_standards.{get_documented_standards}

pub fn tests() -> TestSuite {
  describe("the files of the standards", [
    group("writing", [
      it("makes STANDARDS.md with the markers when it is not there", fn() {
        // Arrange
        let root =
          create_package_with("doc-new", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))
        let written = read_text(root <> "/STANDARDS.md")

        // Assert
        written
        |> should
        |> be_equal(read_text("test/snippets/output/standards.md"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/standards.md",
        )
      }),

      it("makes AGENTS.md with a line for each rule that the tool checks", fn() {
        // Arrange
        let root =
          create_package_with("doc-agents", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))
        let written = read_text(root <> "/AGENTS.md")

        // Assert
        written
        |> should
        |> be_equal(read_text("test/snippets/output/agents.md"))
        |> or_fail_with("Expected the text of test/snippets/output/agents.md")
      }),

      it("keeps the text of the team around the markers, byte for byte", fn() {
        // Arrange
        let root =
          create_package_with("doc-keep", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "# Shop\r\nWe like small functions: Ünïcode ✓\r\n\n<!-- dream_quality:start -->\nold text\n<!-- dream_quality:end -->\n\n## Who to ask\r\nAda\n",
            ),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))
        let written = read_text(root <> "/STANDARDS.md")

        // Assert
        written
        |> should
        |> be_equal(
          "# Shop\r\nWe like small functions: Ünïcode ✓\r\n\n<!-- dream_quality:start -->\n\n## Exceptions\n\n### Exceptions.NoReason\n\nA nolint comment gives its reason after --.\n\n**Why?** A reviewer can only check an exception that says why the rule does not hold here.\n\n*A problem fails the check*\n\n### Exceptions.UnknownRule\n\nA nolint comment names a rule of the run.\n\n**Why?** A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays.\n\n*A problem fails the check*\n\n### Exceptions.Repeated\n\nA nolint comment does not repeat another for the same rule and line.\n\n**Why?** Two reasons for one exception leave a reviewer to guess which one is true.\n\n*A problem fails the check*\n\n### Exceptions.Unused\n\nA nolint comment covers a problem of its rule.\n\n**Why?** When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n\n*A problem fails the check*\n\n## Lint\n\n### Lint.NoNestedCase\n\nCases are nested at most `max_depth` levels deep.\n\n**Why?** Each level adds a condition that the reader must remember. A function gives that condition a name.\n\n❌ **Bad**\n\n```gleam\n// src/shop/cart.gleam\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n```\n\n✅ **Good**\n\n````gleam\n// src/shop/cart.gleam\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n\npub fn get_fence() -> String {\n  \"\n```gleam\n\"\n}\n````\n\n*A problem fails the check · `max_depth` is `1`*\n\nMore: <https://example.com/shop/nested-case>\n\n## Functions\n\n### Functions.FewParameters\n\nA function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.\n\n*A problem is a warning · `max_unlabelled` is `2` · not in `test/**`*\n\n### Functions.FewParametersInTests\n\nA function has at most `max_unlabelled` parameters without a label: the others have labels, or are in a record.\n\n*A problem fails the check · `max_unlabelled` is `4` · only in `test/**`*\n\n## Rules that are off\n\nThis repository does not ask for these: `Lint.NoPanic`.\n\n<!-- dream_quality:end -->\n\n## Who to ask\r\nAda\n",
        )
        |> or_fail_with("Expected the new part between the old text")
      }),

      it("says which files it wrote", fn() {
        // Arrange
        let root =
          create_package_with("doc-say", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(read_output("document_run"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/document_run.txt",
        )
      }),

      it("says that the files are up to date at the next run", fn() {
        // Arrange
        let root =
          create_package_with("doc-again", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Off: Lint.NoPanic\nNo problems. STANDARDS.md is up to date. AGENTS.md is up to date.",
        )
        |> or_fail_with("Expected both files to be up to date")
      }),

      it(
        "says that the files are up to date when only their line ends differ",
        fn() {
          // Arrange
          let root =
            create_package_with("doc-crlf", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #(
                "test/shop_test.gleam",
                "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
              ),
            ])
          let _ =
            run_in_vm(arguments: [], standards: DocumentedStandards(root:))
          set_windows_line_ends(root <> "/STANDARDS.md")
          set_windows_line_ends(root <> "/AGENTS.md")

          // Act
          let outcome =
            run_in_vm(arguments: [], standards: DocumentedStandards(root:))

          // Assert
          outcome.output
          |> should
          |> be_equal(
            "Off: Lint.NoPanic\nNo problems. STANDARDS.md is up to date. AGENTS.md is up to date.",
          )
          |> or_fail_with("Expected both files to be up to date")
        },
      ),
      it(
        "keeps the line ends of a file whose only difference is its line ends",
        fn() {
          // Arrange
          let root =
            create_package_with("doc-crlf-kept", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #(
                "test/shop_test.gleam",
                "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
              ),
            ])
          let _ =
            run_in_vm(arguments: [], standards: DocumentedStandards(root:))
          set_windows_line_ends(root <> "/STANDARDS.md")
          set_windows_line_ends(root <> "/AGENTS.md")

          let before = read_text(root <> "/AGENTS.md")

          // Act
          let _ =
            run_in_vm(arguments: [], standards: DocumentedStandards(root:))

          // Assert
          read_text(root <> "/AGENTS.md")
          |> should
          |> be_equal(before)
          |> or_fail_with("Expected the file to keep its line ends")
        },
      ),
      it("writes a file again when a rule changes", fn() {
        // Arrange
        let root =
          create_package_with("doc-change", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "<!-- dream_quality:start -->\nold\n<!-- dream_quality:end -->\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "Off: Lint.NoPanic\nNo problems. STANDARDS.md was updated. AGENTS.md was written.",
        )
        |> or_fail_with(
          "Expected the changed file to be updated, and the new file to be written",
        )
      }),
      it(
        "writes a group of one rule, an empty setting, and no list of rules that are off",
        fn() {
          // Arrange
          let root =
            create_package_with("doc-plain", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #(
                "test/shop_test.gleam",
                "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
              ),
            ])

          // Act
          let _ =
            run_in_vm(arguments: [], standards: PlainDocumentedStandards(root:))
          let written = read_text(root <> "/STANDARDS.md")

          // Assert
          written
          |> should
          |> be_equal(
            "<!-- dream_quality:start -->\n\n## Exceptions\n\n### Exceptions.NoReason\n\nA nolint comment gives its reason after --.\n\n**Why?** A reviewer can only check an exception that says why the rule does not hold here.\n\n*A problem fails the check*\n\n### Exceptions.UnknownRule\n\nA nolint comment names a rule of the run.\n\n**Why?** A comment with a misspelled rule name covers nothing, and the problem that it was meant for stays.\n\n*A problem fails the check*\n\n### Exceptions.Repeated\n\nA nolint comment does not repeat another for the same rule and line.\n\n**Why?** Two reasons for one exception leave a reviewer to guess which one is true.\n\n*A problem fails the check*\n\n### Exceptions.Unused\n\nA nolint comment covers a problem of its rule.\n\n**Why?** When the code changes and the problem goes away, a comment that stays would hide the next problem on that line.\n\n*A problem fails the check*\n\n## Imports\n\n### Imports.AllowedDependencies\n\nA package uses only the packages on the list of the team.\n\n*A problem fails the check · `allowed` is empty*\n\n## Errors\n\n### Errors.Discard\n\nA case directly on a call names the reason of each Error.\n\n*A problem fails the check*\n\n<!-- dream_quality:end -->\n",
          )
          |> or_fail_with("Expected the plain document")
        },
      ),
      it(
        "writes an empty setting as empty in the section for agents, with no second list when no reader checks a rule",
        fn() {
          // Arrange
          let root =
            create_package_with("doc-plain-short", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #(
                "test/shop_test.gleam",
                "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
              ),
            ])

          // Act
          let _ =
            run_in_vm(arguments: [], standards: PlainDocumentedStandards(root:))
          let written = read_text(root <> "/AGENTS.md")

          // Assert
          written
          |> should
          |> be_equal(
            "<!-- dream_quality:agents:start doc-plain-short -->\n\nFollow these rules in each change to the package `doc-plain-short`. `gleam run -m our_standards` checks the first list.\n\n- `Exceptions.NoReason`: A nolint comment gives its reason after --.\n- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.\n- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.\n- `Exceptions.Unused`: A nolint comment covers a problem of its rule.\n- `Imports.AllowedDependencies`: A package uses only the packages on the list of the team. `allowed` is empty.\n- `Errors.Discard`: A case directly on a call names the reason of each Error.\n\n<!-- dream_quality:agents:end doc-plain-short -->\n",
          )
          |> or_fail_with("Expected the plain section for agents")
        },
      ),
    ]),
    group("the guidance of the team", [
      it(
        "writes the guidance after the why in STANDARDS.md, then an item for each part, with its line breaks",
        fn() {
          // Arrange
          let root = create_package_with("guided-doc", shop_files)

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: GuidedStandards(
                root:,
                guidance: Some("Name what each branch decides.\nKeep it short."),
                parts: guided_parts,
              ),
            )

          // Assert
          read_text(root <> "/STANDARDS.md")
          |> should
          |> contain_string(
            "**Why?** A reader finds each part.\n\nName what each branch decides.\nKeep it short.\n\n- `## Why`: The first case.\n  It decides the door.\n- `## What`: The second case.\n\n",
          )
          |> or_fail_with("Expected the guidance and the parts after the why")
        },
      ),
      it(
        "writes the guidance and each part as items below the line of the rule in AGENTS.md",
        fn() {
          // Arrange
          let root = create_package_with("guided-agents", shop_files)

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: GuidedStandards(
                root:,
                guidance: Some("Name what each branch decides.\nKeep it short."),
                parts: guided_parts,
              ),
            )

          // Assert
          read_text(root <> "/AGENTS.md")
          |> should
          |> be_equal(create_setting_file(
            package: "guided-agents",
            lines: "- `Git.CommitSections`: The text of a commit has each heading of the list. `headings` is `## Why; ## What`. `free_types` is empty. `free_type_case` is `exact`.\n  - Name what each branch decides.\n    Keep it short.\n  - `## Why`: The first case.\n    It decides the door.\n  - `## What`: The second case.",
          ))
          |> or_fail_with("Expected the guidance and the parts as items")
        },
      ),
      it(
        "writes only the guidance of the parts when the rule has no guidance of its own",
        fn() {
          // Arrange
          let root = create_package_with("guided-parts", shop_files)

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: GuidedStandards(root:, guidance: None, parts: [
                #("## Why", "The first case."),
              ]),
            )

          // Assert
          #(
            read_text(root <> "/AGENTS.md"),
            contains(
              read_text(root <> "/STANDARDS.md"),
              "**Why?** A reader finds each part.\n\n- `## Why`: The first case.\n\n",
            ),
          )
          |> should
          |> be_equal(#(
            create_setting_file(
              package: "guided-parts",
              lines: "- `Git.CommitSections`: The text of a commit has each heading of the list. `headings` is `## Why; ## What`. `free_types` is empty. `free_type_case` is `exact`.\n  - `## Why`: The first case.",
            ),
            True,
          ))
          |> or_fail_with("Expected only the item of the part")
        },
      ),
      it("writes no item and no paragraph when the rule has no guidance", fn() {
        // Arrange
        let root = create_package_with("guided-none", shop_files)

        // Act
        let _ =
          run_in_vm(
            arguments: [],
            standards: GuidedStandards(root:, guidance: None, parts: []),
          )

        // Assert
        #(
          read_text(root <> "/AGENTS.md"),
          contains(
            read_text(root <> "/STANDARDS.md"),
            "**Why?** A reader finds each part.\n\n*A problem fails the check",
          ),
        )
        |> should
        |> be_equal(#(
          create_setting_file(
            package: "guided-none",
            lines: "- `Git.CommitSections`: The text of a commit has each heading of the list. `headings` is `## Why; ## What`. `free_types` is empty. `free_type_case` is `exact`.",
          ),
          True,
        ))
        |> or_fail_with("Expected the rule with no guidance")
      }),
      it("writes both files again when the guidance changes", fn() {
        // Arrange
        let root = create_package_with("guided-change", shop_files)
        let _ =
          run_in_vm(
            arguments: [],
            standards: GuidedStandards(
              root:,
              guidance: Some("Name each branch."),
              parts: [],
            ),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: [],
            standards: GuidedStandards(
              root:,
              guidance: Some("Name what each branch decides."),
              parts: [],
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "\nNo problems. STANDARDS.md was updated. AGENTS.md was updated.",
        )
        |> or_fail_with("Expected both files to be updated")
      }),
    ]),
    group("refusing", [
      it("stops with exit code 2 for a file with no markers", fn() {
        // Arrange
        let root =
          create_package_with("doc-none", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #("STANDARDS.md", "# Ours\n"),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "STANDARDS.md: this file does not have both markers, so the run did not change it: add the line <!-- dream_quality:start --> and, after it, the line <!-- dream_quality:end --> where the text of the rules goes\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        ))
        |> or_fail_with("Expected the two lines to add")
      }),

      it("does not change a file with no markers", fn() {
        // Arrange
        let root =
          create_package_with("doc-none-kept", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #("STANDARDS.md", "# Ours\n"),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))
        let written = read_text(root <> "/STANDARDS.md")

        // Assert
        written
        |> should
        |> be_equal("# Ours\n")
        |> or_fail_with("Expected the file of the team as it was")
      }),

      it("stops for a file with two start markers", fn() {
        // Arrange
        let root =
          create_package_with("doc-two", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "<!-- dream_quality:start -->\n<!-- dream_quality:start -->\n<!-- dream_quality:end -->\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: this file has more than one start marker or end marker, so the run did not change it: keep one <!-- dream_quality:start --> and one <!-- dream_quality:end -->\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the markers to be named")
      }),

      it("stops for a file with the end marker first", fn() {
        // Arrange
        let root =
          create_package_with("doc-order", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "<!-- dream_quality:end -->\n<!-- dream_quality:start -->\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: this file has <!-- dream_quality:end --> before <!-- dream_quality:start -->, so the run did not change it: put the start marker first\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the order to be named")
      }),

      it("stops when it cannot write the file", fn() {
        // Arrange
        let root =
          create_package_with("doc-locked", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "<!-- dream_quality:start -->\nold\n<!-- dream_quality:end -->\n",
            ),
          ])
        set_read_only(root <> "/STANDARDS.md")

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: the run cannot write this file: Permission denied\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the error of the file")
      }),
      it("stops for a file with a start marker and no end marker", fn() {
        // Arrange
        let root =
          create_package_with("doc-no-end", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #("STANDARDS.md", "<!-- dream_quality:start -->\nold\n"),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: this file does not have both markers, so the run did not change it: add the line <!-- dream_quality:start --> and, after it, the line <!-- dream_quality:end --> where the text of the rules goes\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the two lines to add")
      }),
      it("stops for a file with two end markers", fn() {
        // Arrange
        let root =
          create_package_with("doc-two-ends", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #(
              "STANDARDS.md",
              "<!-- dream_quality:start -->\n<!-- dream_quality:end -->\n<!-- dream_quality:end -->\n",
            ),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: this file has more than one start marker or end marker, so the run did not change it: keep one <!-- dream_quality:start --> and one <!-- dream_quality:end -->\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the markers to be named")
      }),
      it("stops when STANDARDS.md is a folder", fn() {
        // Arrange
        let root =
          create_package_with("doc-folder", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #("STANDARDS.md/notes.txt", "a note\n"),
          ])

        // Act
        let outcome =
          run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "STANDARDS.md: the run cannot write this file: Is a directory\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems. AGENTS.md was written.",
        )
        |> or_fail_with("Expected the error of the file")
      }),
    ]),
    group("runs that write nothing", [
      it("writes nothing with --only", fn() {
        // Arrange
        let root =
          create_package_with("doc-only", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["--only=Lint.NoNestedCase"],
            standards: DocumentedStandards(root:),
          )

        // Assert
        is_file(root <> "/STANDARDS.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no STANDARDS.md")
      }),

      it("writes nothing when a file does not parse", fn() {
        // Arrange
        let root =
          create_package_with("doc-broken", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
            #("src/broken.gleam", "pub fn {"),
          ])

        // Act
        let _ = run_in_vm(arguments: [], standards: DocumentedStandards(root:))

        // Assert
        is_file(root <> "/STANDARDS.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no STANDARDS.md")
      }),

      it("writes nothing with run_standards", fn() {
        // Arrange
        let root =
          create_package_with("doc-api", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ = run_standards(get_documented_standards(root))

        // Assert
        is_file(root <> "/STANDARDS.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no STANDARDS.md")
      }),

      it("writes nothing with fix", fn() {
        // Arrange
        let root =
          create_package_with("doc-fix", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "pub fn get_total_test() -> Nil {\n  Nil\n}\n",
            ),
          ])

        // Act
        let _ =
          run_in_vm(
            arguments: ["fix", "--allow-uncommitted"],
            standards: DocumentedStandards(root:),
          )

        // Assert
        is_file(root <> "/STANDARDS.md")
        |> should
        |> be_equal(Ok(False))
        |> or_fail_with("Expected no STANDARDS.md")
      }),
    ]),
    group("the section for agents", [
      it("names the gleam.toml that it cannot parse for the name", fn() {
        // Arrange
        let root = create_package_with("agents-toml-broken", shop_files)
        let assert Ok(Nil) =
          write(to: root <> "/gleam.toml", contents: "name = \n")

        // Act
        let outcome =
          run_in_vm(
            arguments: [],
            standards: AgentStandards(
              root:,
              path: "AGENTS.md",
              moment: AtEachCommit,
            ),
          )

        // Assert
        #(
          outcome.exit_code,
          string.contains(
            outcome.output,
            "/" <> root <> "/gleam.toml: found   where value must be\n",
          ),
        )
        |> should
        |> be_equal(#(2, True))
        |> or_fail_with("Expected the gleam.toml that does not parse")
      }),
      it(
        "writes the rules of the tool, then the checks of a reader with their steps, and no rule that is off",
        fn() {
          // Arrange
          let root = create_package_with("agents-read", shop_files)

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root:,
                path: "AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let written = read_text(root <> "/AGENTS.md")

          // Assert
          written
          |> should
          |> be_equal(
            "<!-- dream_quality:agents:start agents-read -->\n\n"
            <> create_section(
              package: "agents-read",
              command: "gleam run -m our_standards",
              end: "",
            )
            <> "\n\n<!-- dream_quality:agents:end agents-read -->\n",
          )
          |> or_fail_with("Expected the section of agents-read")
        },
      ),

      it(
        "says to tick the boxes in place of the rules of the boxes, when the checklist is in the pull request",
        fn() {
          // Arrange
          let root = create_package_with("agents-boxes", shop_files)

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root:,
                path: "AGENTS.md",
                moment: InPullRequest,
              ),
            )
          let written = read_text(root <> "/AGENTS.md")

          // Assert
          written
          |> should
          |> be_equal(
            "<!-- dream_quality:agents:start agents-boxes -->\n\n"
            <> create_section(
              package: "agents-boxes",
              command: "gleam run -m our_standards",
              end: "\n\nThe pull request has a box for each check of the second list. Tick each box after you do its check.",
            )
            <> "\n\n<!-- dream_quality:agents:end agents-boxes -->\n",
          )
          |> or_fail_with("Expected one line for the boxes, and no box rule")
        },
      ),

      it(
        "quotes a folder with a space or a quote in the command, so that a shell runs it as it is",
        fn() {
          // Arrange
          let repository =
            create_package_with("agents-quoted", [
              #("two dir/gleam.toml", "name = \"two\"\n"),
              #(
                "two dir/src/two.gleam",
                "pub fn get_total() -> Int {\n  1\n}\n",
              ),
              #("it's/gleam.toml", "name = \"its\"\n"),
              #("it's/src/its.gleam", "pub fn get_count() -> Int {\n  2\n}\n"),
              #(
                "AGENTS.md",
                "<!-- dream_quality:agents:start two -->\n<!-- dream_quality:agents:end two -->\n<!-- dream_quality:agents:start its -->\n<!-- dream_quality:agents:end its -->\n",
              ),
            ])

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root: repository <> "/two dir",
                path: "../AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root: repository <> "/it's",
                path: "../AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let commands =
            read_text(repository <> "/AGENTS.md")
            |> split("\n")
            |> filter(starts_with(_, "Follow these rules"))

          // Assert
          commands
          |> should
          |> be_equal([
            "Follow these rules in each change to the package `two`. `cd 'two dir' && gleam run -m our_standards` checks the first list.",
            "Follow these rules in each change to the package `its`. `cd 'it'\\''s' && gleam run -m our_standards` checks the first list.",
          ])
          |> or_fail_with("Expected each folder in single quotes")
        },
      ),
      it(
        "changes only the section of its package in a file that two packages share, byte for byte",
        fn() {
          // Arrange
          let repository =
            create_package_with("agents-two", [
              #("shop/gleam.toml", "name = \"shop\"\n"),
              #("shop/src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #("store/gleam.toml", "name = \"store\"\n"),
              #(
                "store/src/store.gleam",
                "pub fn get_count() -> Int {\n  2\n}\n",
              ),
              #("AGENTS.md", shared_before),
            ])

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root: repository <> "/shop",
                path: "../AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let after_shop = read_text(repository <> "/AGENTS.md")
          let _ =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root: repository <> "/store",
                path: "../AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let after_store = read_text(repository <> "/AGENTS.md")

          // Assert
          #(after_shop, after_store)
          |> should
          |> be_equal(#(
            "# Team\r\nÜnïcode ✓\n<!-- dream_quality:agents:start shop -->\n\n"
              <> shop_section
              <> "\n\n<!-- dream_quality:agents:end shop -->\nBetween\r\n<!-- dream_quality:agents:start store -->\nold store\n<!-- dream_quality:agents:end store -->\nEnd\n",
            "# Team\r\nÜnïcode ✓\n<!-- dream_quality:agents:start shop -->\n\n"
              <> shop_section
              <> "\n\n<!-- dream_quality:agents:end shop -->\nBetween\r\n<!-- dream_quality:agents:start store -->\n\n"
              <> create_section(
              package: "store",
              command: "cd store && gleam run -m our_standards",
              end: "",
            )
              <> "\n\n<!-- dream_quality:agents:end store -->\nEnd\n",
          ))
          |> or_fail_with("Expected each run to change only its own section")
        },
      ),

      it(
        "stops with the two lines of its package for a file with only the markers of another package",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-other", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #("AGENTS.md", other_markers),
            ])

          // Act
          let outcome =
            run_in_vm(
              arguments: [],
              standards: AgentStandards(
                root:,
                path: "AGENTS.md",
                moment: AtEachCommit,
              ),
            )
          let kept = read_text(root <> "/AGENTS.md")

          // Assert
          #(outcome.exit_code, outcome.output, kept)
          |> should
          |> be_equal(#(
            2,
            "AGENTS.md: this file does not have both markers, so the run did not change it: add the line <!-- dream_quality:agents:start agents-other --> and, after it, the line <!-- dream_quality:agents:end agents-other --> where the text of the rules goes\n\nOff: Lint.NoPanic\nThe run stopped with 1 diagnostic, so it is not complete. In the part that it checked: no problems.",
            other_markers,
          ))
          |> or_fail_with(
            "Expected the two lines of agents-other, and the file as it was",
          )
        },
      ),

      it(
        "writes a setting of 120 characters on the line of its rule, and a longer one below it",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-long", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            ])
          let words = [repeat("a", 58), repeat("b", 60)]
          let first_words = [repeat("c", 59), repeat("d", 60)]

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: SettingStandards(root:, words:, first_words:, levels: [
                ["gleam_stdlib"],
              ]),
            )

          // Assert
          read_text(root <> "/AGENTS.md")
          |> should
          |> be_equal(create_setting_file(
            package: "agents-long",
            lines: "- `Naming.BannedWords`: No name has a banned word. `words` is `"
              <> repeat("a", 58)
              <> "; "
              <> repeat("b", 60)
              <> "`.\n- `Naming.BannedFirstWords`: No function name starts with a banned word.\n  - `words`:\n    - `"
              <> repeat("c", 59)
              <> "`\n    - `"
              <> repeat("d", 60)
              <> "`\n- `Imports.DependencyLevels`: Each package under `[dependencies]` is at a lower level than the package. `levels` is `gleam_stdlib`.",
          ))
          |> or_fail_with("Expected 120 characters on the line, and 121 below")
        },
      ),
      it("numbers the texts of an ordered setting below its rule", fn() {
        // Arrange
        let root =
          create_package_with("agents-levels", [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          ])
        let levels = [[repeat("e", 60)], [repeat("f", 30), repeat("g", 30)]]

        // Act
        let _ =
          run_in_vm(
            arguments: [],
            standards: SettingStandards(
              root:,
              words: ["ctx"],
              first_words: ["do"],
              levels:,
            ),
          )

        // Assert
        read_text(root <> "/AGENTS.md")
        |> should
        |> be_equal(create_setting_file(
          package: "agents-levels",
          lines: "- `Naming.BannedWords`: No name has a banned word. `words` is `ctx`.\n- `Naming.BannedFirstWords`: No function name starts with a banned word. `words` is `do`.\n- `Imports.DependencyLevels`: Each package under `[dependencies]` is at a lower level than the package.\n  - `levels`, in order:\n    1. `"
            <> repeat("e", 60)
            <> "`\n    2. `"
            <> repeat("f", 30)
            <> ", "
            <> repeat("g", 30)
            <> "`",
        ))
        |> or_fail_with("Expected the levels as a numbered list")
      }),
      it(
        "keeps a text with a backtick or a line end as one code span on its line",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-marks", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            ])
          let first_words = ["c\nd", "e``f", "", repeat("h", 120)]

          // Act
          let _ =
            run_in_vm(
              arguments: [],
              standards: SettingStandards(
                root:,
                words: ["a`b"],
                first_words:,
                levels: [["gleam_stdlib"]],
              ),
            )

          // Assert
          read_text(root <> "/AGENTS.md")
          |> should
          |> be_equal(create_setting_file(
            package: "agents-marks",
            lines: "- `Naming.BannedWords`: No name has a banned word. `words` is `` a`b ``.\n- `Naming.BannedFirstWords`: No function name starts with a banned word.\n  - `words`:\n    - `c\\nd`\n    - ``` e``f ```\n    - empty\n    - `"
              <> repeat("h", 120)
              <> "`\n- `Imports.DependencyLevels`: Each package under `[dependencies]` is at a lower level than the package. `levels` is `gleam_stdlib`.",
          ))
          |> or_fail_with("Expected each text as one code span on its line")
        },
      ),
      it(
        "ends the text of a rule with a full stop when it has no mark, and keeps a question or an exclamation mark",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-stops", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            ])

          // Act
          let _ = run_in_vm(arguments: [], standards: UnstoppedStandards(root:))

          // Assert
          read_text(root <> "/AGENTS.md")
          |> should
          |> be_equal(
            "<!-- dream_quality:agents:start agents-stops -->\n\nFollow these rules in each change to the package `agents-stops`. `gleam run -m our_standards` checks the first list.\n\n- `Exceptions.NoReason`: A nolint comment gives its reason after --.\n- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.\n- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.\n- `Exceptions.Unused`: A nolint comment covers a problem of its rule.\n\nNo tool checks these rules. Do each check before you commit.\n- `Docs.NamesAreTrue`: Names say what values hold. Only in `src/**`.\n  1. Read each name that you changed.\n  - Good: Each name passes.\n  - If not: Rename it.\n- `Docs.AskWhy`: Does each name say why?\n  1. Read each name that you changed.\n  - Good: Each name passes.\n  - If not: Rename it.\n- `Docs.Loud`: Each name is short!\n  1. Read each name that you changed.\n  - Good: Each name passes.\n  - If not: Rename it.\n\nThe pull request has a box for each check of the second list. Tick each box after you do its check.\n\n<!-- dream_quality:agents:end agents-stops -->\n",
          )
          |> or_fail_with("Expected one full stop after the text with no mark")
        },
      ),
      it(
        "fails a strict check when the section of its package is out of date",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-strict", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #(
                "AGENTS.md",
                "<!-- dream_quality:agents:start agents-strict -->\nold\n<!-- dream_quality:agents:end agents-strict -->\n",
              ),
            ])
          start_repository(root)
          start_branch(root, "feature")
          save_file(
            root <> "/gleam.toml",
            "name = \"agents-strict\"\nversion = \"1.0.0\"\n",
          )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: AgentStandards(
                root:,
                path: "AGENTS.md",
                moment: AtEachCommit,
              ),
            )

          // Assert
          #(outcome.exit_code, outcome.output)
          |> should
          |> be_equal(#(
            1,
            "Off: Lint.NoPanic\nThis branch changes the rules, so each problem must have its line, each line its problem, and each file of the standards the text of the rules.\nNo problems, but the check fails. AGENTS.md is out of date. A full run writes it.",
          ))
          |> or_fail_with("Expected the old section to fail the strict check")
        },
      ),
      it(
        "tells in check that the section of its package is out of date, and changes nothing",
        fn() {
          // Arrange
          let root =
            create_package_with("agents-check", [
              #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
              #("AGENTS.md", old_section),
            ])
          start_repository(root)
          start_branch(root, "feature")

          // Act
          let outcome =
            run_in_vm(
              arguments: ["check"],
              standards: AgentStandards(
                root:,
                path: "AGENTS.md",
                moment: AtEachCommit,
              ),
            )

          // Assert
          #(outcome.exit_code, outcome.output, read_text(root <> "/AGENTS.md"))
          |> should
          |> be_equal(#(
            0,
            "Off: Lint.NoPanic\nNo problems. AGENTS.md is out of date. A full run writes it.",
            old_section,
          ))
          |> or_fail_with("Expected the section to be told, and kept")
        },
      ),
    ]),
  ])
}

const old_section =
  "<!-- dream_quality:agents:start agents-check -->\nold\n<!-- dream_quality:agents:end agents-check -->\n"

/// The guidance of two parts. The first has two lines.
const guided_parts = [
  #("## Why", "The first case.\nIt decides the door."),
  #("## What", "The second case."),
]

const shop_files = [
  #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
]

const shared_before =
  "# Team\r\nÜnïcode ✓\n<!-- dream_quality:agents:start shop -->\nold shop\n<!-- dream_quality:agents:end shop -->\nBetween\r\n<!-- dream_quality:agents:start store -->\nold store\n<!-- dream_quality:agents:end store -->\nEnd\n"

const other_markers =
  "# Ours\n<!-- dream_quality:agents:start store -->\n<!-- dream_quality:agents:end store -->\n"

const shop_section =
  "Follow these rules in each change to the package `shop`. `cd shop && gleam run -m our_standards` checks the first list.

- `Exceptions.NoReason`: A nolint comment gives its reason after --.
- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.
- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.
- `Exceptions.Unused`: A nolint comment covers a problem of its rule.
- `Lint.NoNestedCase`: Cases are nested at most `max_depth` levels deep. `max_depth` is `1`.

No tool checks these rules. Do each check before you commit.
- `Docs.CommentsAreTrue`: Comments say what the code does. Only in `src/**`.
  1. Open each function that you changed, and read its comment next to its body.
  2. For each thing that the comment states, find the line that does it.
  - Good: Each statement has a line that does it.
  - If not: Correct the comment. If the code is wrong, correct the code."

/// The section of the standards `AgentStandards` for a package, with the
/// command that checks it, and `end` after the second list.
fn create_section(
  package package: String,
  command command: String,
  end end: String,
) -> String {
  "Follow these rules in each change to the package `"
  <> package
  <> "`. `"
  <> command
  <> "` checks the first list."
  <> drop_first_line(shop_section)
  <> end
}

fn create_setting_file(package package: String, lines lines: String) -> String {
  "<!-- dream_quality:agents:start "
  <> package
  <> " -->\n\nFollow these rules in each change to the package `"
  <> package
  <> "`. `gleam run -m our_standards` checks the first list.\n\n- `Exceptions.NoReason`: A nolint comment gives its reason after --.\n- `Exceptions.UnknownRule`: A nolint comment names a rule of the run.\n- `Exceptions.Repeated`: A nolint comment does not repeat another for the same rule and line.\n- `Exceptions.Unused`: A nolint comment covers a problem of its rule.\n"
  <> lines
  <> "\n\n<!-- dream_quality:agents:end "
  <> package
  <> " -->\n"
}

fn drop_first_line(text: String) -> String {
  case split_once(text, "\n") {
    Ok(#(_first, rest)) -> "\n" <> rest
    Error(Nil) -> ""
  }
}
