//// `report <file>`: a saved SARIF log shows the run again, with each
//// reporter, and a log that is not one of this tool stops with the reason.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/commands.{
  ChangedPackageStandards, ExceptedStandards, GuidanceStep, MessageRule,
  NoNestedCase, Printed, RootedStandards, ShopCommitStandards, ShowAllStandards,
  ThreeFixes, WarnLineRule, run_in_vm, run_in_vm_at,
}
import fixtures/git_branches.{run_git}
import fixtures/json_schema.{load_sarif_problems}
import fixtures/packages.{remove_paths}
import fixtures/projects.{create_package_with, start_repository}
import fixtures/sarif_logs.{create_log_at}
import gleam/dynamic/decode.{at, list, string}
import gleam/json.{parse}
import gleam/list.{map}
import gleam/string.{contains, replace}
import simplifile.{delete, read, write}

pub fn tests() -> TestSuite {
  describe("the word report", [
    group("the problems that a pull request shows", [
      it("keeps AllProblems through a saved log", fn() {
        // Arrange
        let root =
          create_package_with("rp-shown-all", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let file = root <> "/run.sarif"
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: ShowAllStandards(root:),
          )
        let _ =
          run_in_vm(
            arguments: ["--save-result=" <> file],
            standards: ShowAllStandards(root:),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file, "--reporter=github"],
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
        |> or_fail_with("Expected the notice of the saved log")
      }),
      it(
        "shows only the new problems of a log with no choice of shown problems",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-shown-none", [
              #(
                "src/shop.gleam",
                "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
              ),
              #("README.md", "# Shop\n"),
            ])
          let file = root <> "/run.sarif"
          let _ =
            run_in_vm(
              arguments: ["baseline", "record", "Lint.NoNestedCase"],
              standards: ShowAllStandards(root:),
            )
          let _ =
            run_in_vm(
              arguments: ["--save-result=" <> file],
              standards: ShowAllStandards(root:),
            )
          let assert Ok(saved) = read(file)
          let assert Ok(Nil) =
            write(file, replace(saved, "\"shownProblems\":\"all\",", ""))

          // Act
          let outcome =
            run_in_vm(
              arguments: ["report", file, "--reporter=github"],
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
          |> be_equal(Ok([[]]))
          |> or_fail_with("Expected no annotation")
        },
      ),
      it("refuses a log with another word for the shown problems", fn() {
        // Arrange
        let root =
          create_package_with("rp-shown-bad", [
            #(
              "src/shop.gleam",
              "//// The prices of the shop.\n\npub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
            ),
            #("README.md", "# Shop\n"),
          ])
        let file = root <> "/run.sarif"
        let _ =
          run_in_vm(
            arguments: ["baseline", "record", "Lint.NoNestedCase"],
            standards: ShowAllStandards(root:),
          )
        let _ =
          run_in_vm(
            arguments: ["--save-result=" <> file],
            standards: ShowAllStandards(root:),
          )
        let assert Ok(saved) = read(file)
        let assert Ok(Nil) =
          write(
            file,
            replace(
              saved,
              "\"shownProblems\":\"all\"",
              "\"shownProblems\":\"every\"",
            ),
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file, "--reporter=github"],
            standards: ShowAllStandards(root:),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
    ]),
    group("the guidance, the suggestion and the part", [
      it("writes the better title of a problem as its suggestion", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-suggestion", [
            #("README.md", "# Shop\n"),
            #(
              "msg.txt",
              "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "scissors"])
        let standards = ShopCommitStandards(step: GuidanceStep, root:)
        let message = root <> "/msg.txt"

        // Act
        let saved =
          run_in_vm(
            arguments: ["message", message, "--reporter=sarif"],
            standards:,
          )

        // Assert
        saved.output
        |> should
        |> contain_string("\"suggestion\":\"fix(cart): keep the total\"")
        |> or_fail_with("Expected the better title in the result properties")
      }),
      it("writes the heading of a problem about a section as its part", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-part", [
            #("README.md", "# Shop\n"),
            #(
              "msg.txt",
              "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "scissors"])
        let standards = ShopCommitStandards(step: GuidanceStep, root:)
        let message = root <> "/msg.txt"

        // Act
        let saved =
          run_in_vm(
            arguments: ["message", message, "--reporter=sarif"],
            standards:,
          )

        // Assert
        saved.output
        |> should
        |> contain_string("\"part\":\"## Why\"")
        |> or_fail_with("Expected the heading in the result properties")
      }),
      it("writes the guidance of each part of a rule", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-parts", [
            #("README.md", "# Shop\n"),
            #(
              "msg.txt",
              "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "scissors"])
        let standards = ShopCommitStandards(step: GuidanceStep, root:)
        let message = root <> "/msg.txt"

        // Act
        let saved =
          run_in_vm(
            arguments: ["message", message, "--reporter=sarif"],
            standards:,
          )

        // Assert
        saved.output
        |> should
        |> contain_string(
          "\"guidance\":\"The reason for the change, which the diff does not show.\"",
        )
        |> or_fail_with(
          "Expected the guidance of the part in the rule properties",
        )
      }),
      it("prints the better title of a saved run again", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-better", [
            #("README.md", "# Shop\n"),
            #(
              "msg.txt",
              "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
            ),
          ])
        start_repository(root)
        run_git(root, ["config", "commit.cleanup", "scissors"])
        let standards = ShopCommitStandards(step: GuidanceStep, root:)
        let message = root <> "/msg.txt"
        let first =
          run_in_vm(
            arguments: ["message", message, "--reporter=agent"],
            standards:,
          )
        let assert True =
          contains(first.output, "  better: fix(cart): keep the total\n")
        let saved =
          run_in_vm(
            arguments: ["message", message, "--reporter=sarif"],
            standards:,
          )
        let file = root <> "-better.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=agent"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(first.output)
        |> or_fail_with("Expected the agent output of the run that saved it")
      }),
      it(
        "gives the same SARIF log again with the suggestion and the part",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-v4-same", [
              #("README.md", "# Shop\n"),
              #(
                "msg.txt",
                "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["config", "commit.cleanup", "scissors"])
          let standards = ShopCommitStandards(step: GuidanceStep, root:)
          let message = root <> "/msg.txt"
          let file = root <> "/run.sarif"
          let saved =
            run_in_vm(
              arguments: ["message", message, "--reporter=sarif"],
              standards:,
            )
          let assert Ok(Nil) = write(file, saved.output)

          // Act
          let outcome =
            run_in_vm(
              arguments: ["report", file, "--reporter=sarif"],
              standards:,
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(saved.output)
          |> or_fail_with("Expected the log of the run that saved it")
        },
      ),
      it(
        "shows the guidance of the agent reporter of the run that saved the log",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-v4-agent", [
              #("README.md", "# Shop\n"),
              #(
                "msg.txt",
                "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["config", "commit.cleanup", "scissors"])
          let standards = ShopCommitStandards(step: GuidanceStep, root:)
          let message = root <> "/msg.txt"
          let file = root <> "/run.sarif"
          let saved =
            run_in_vm(
              arguments: ["message", message, "--reporter=sarif"],
              standards:,
            )
          let assert Ok(Nil) = write(file, saved.output)
          let first =
            run_in_vm(
              arguments: ["message", message, "--reporter=agent"],
              standards:,
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["report", file, "--reporter=agent"],
              standards:,
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(first.output)
          |> or_fail_with("Expected the text for agents of the first run")
        },
      ),
      it(
        "shows the guidance of the terminal of the run that saved the log",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-v4-terminal", [
              #("README.md", "# Shop\n"),
              #(
                "msg.txt",
                "Fix(Cart): Keep the total\n\nThe total was off.\n\n## What\n- round the total one time\n\n## Why\n",
              ),
            ])
          start_repository(root)
          run_git(root, ["config", "commit.cleanup", "scissors"])
          let standards = ShopCommitStandards(step: GuidanceStep, root:)
          let message = root <> "/msg.txt"
          let file = root <> "/run.sarif"
          let saved =
            run_in_vm(
              arguments: ["message", message, "--reporter=sarif"],
              standards:,
            )
          let assert Ok(Nil) = write(file, saved.output)
          let first =
            run_in_vm(
              arguments: ["message", message, "--reporter=terminal"],
              standards:,
            )

          // Act
          let outcome =
            run_in_vm(
              arguments: ["report", file, "--reporter=terminal"],
              standards:,
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(first.output)
          |> or_fail_with("Expected the terminal text of the first run")
        },
      ),
      it("writes the package that gave a rule", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-package", [
            #("src/shop.gleam", nested_source),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let saved =
          run_in_vm(
            arguments: ["--reporter=sarif"],
            standards: ChangedPackageStandards(root:),
          )

        // Assert
        saved.output
        |> should
        |> contain_string("\"package\":\"shop_standards\",\"include\":")
        |> or_fail_with("Expected the package in the rule properties")
      }),
      it("gives the same SARIF log again with the package of a rule", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-package-same", [
            #("src/shop.gleam", nested_source),
            #("README.md", "# Shop\n"),
          ])
        let standards = ChangedPackageStandards(root:)
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(saved.output)
        |> or_fail_with("Expected the log with the package of the rule")
      }),
      it("writes no package for a rule of the team", fn() {
        // Arrange
        let root =
          create_package_with("rp-v4-team", [
            #("src/shop.gleam", nested_source),
            #("README.md", "# Shop\n"),
          ])

        // Act
        let saved =
          run_in_vm(
            arguments: ["--reporter=sarif"],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        saved.output
        |> contains("\"package\"")
        |> should
        |> be_equal(False)
        |> or_fail_with("Expected no package for a rule that the team wrote")
      }),
    ]),
    group("the same run", [
      it(
        "shows the text of the terminal reporter of the run that saved the log",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-terminal", [
              #("src/a b'c/é.gleam", nested_source),
              #("src/clean.gleam", clean_source),
            ])
          let standards =
            RootedStandards(
              rules: [
                NoNestedCase(max_depth: 1),
                WarnLineRule(line: 1),
                MessageRule(message: "a {brace} and %s", why: "it matters"),
              ],
              root:,
            )
          let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
          let file = root <> "/run.sarif"
          let assert Ok(Nil) = write(file, saved.output)
          let shown = run_in_vm(arguments: [], standards:)

          // Act
          let outcome = run_in_vm(arguments: ["report", file], standards:)

          // Assert
          outcome.output
          |> should
          |> be_equal(shown.output)
          |> or_fail_with("Expected the text of the run that saved the log")
        },
      ),
      it("gives the same SARIF log again", fn() {
        // Arrange
        let root =
          create_package_with("rp-sarif", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [
              NoNestedCase(max_depth: 1),
              WarnLineRule(line: 1),
              MessageRule(message: "a {brace} and %s", why: "it matters"),
            ],
            root:,
          )
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(saved.output)
        |> or_fail_with("Expected the text of the run that saved the log")
      }),
      it(
        "shows the text of the agent reporter of the run that saved the log",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-agent", [
              #("src/a b'c/é.gleam", nested_source),
              #("src/clean.gleam", clean_source),
            ])
          let standards =
            RootedStandards(
              rules: [
                NoNestedCase(max_depth: 1),
                WarnLineRule(line: 1),
                MessageRule(message: "a {brace} and %s", why: "it matters"),
              ],
              root:,
            )
          let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
          let file = root <> "/run.sarif"
          let assert Ok(Nil) = write(file, saved.output)
          let shown = run_in_vm(arguments: ["--reporter=agent"], standards:)

          // Act
          let outcome =
            run_in_vm(
              arguments: ["report", file, "--reporter=agent"],
              standards:,
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(shown.output)
          |> or_fail_with("Expected the text of the run that saved the log")
        },
      ),
      it("shows the exceptions that the run listed", fn() {
        // Arrange
        let root =
          create_package_with("rp-exceptions", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          ExceptedStandards(
            rules: [NoNestedCase(max_depth: 1)],
            root:,
            exceptions: [#(NoNestedCase(max_depth: 1), "src/clean.gleam")],
          )
        let saved =
          run_in_vm(arguments: ["--exceptions", "--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)
        let shown =
          run_in_vm(
            arguments: [
              "--exceptions",
            ],
            standards:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with("Expected the text of the run that saved the log")
      }),
      it("shows a run that stopped on a file that does not parse", fn() {
        // Arrange
        let root =
          create_package_with("rp-stopped", [
            #("src/broken.gleam", "pub fn {"),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [
              NoNestedCase(max_depth: 1),
              WarnLineRule(line: 1),
              MessageRule(message: "a {brace} and %s", why: "it matters"),
            ],
            root:,
          )
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)
        let shown = run_in_vm(arguments: [], standards:)

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with("Expected the text of the run that saved the log")
      }),
      it("gives the exit code of the run that saved the log", fn() {
        // Arrange
        let root =
          create_package_with("rp-exit", [#("src/a b'c/é.gleam", nested_source)])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(1)
        |> or_fail_with("Expected exit code 1")
      }),
      it(
        "writes a log that the schema of OASIS accepts with the bags of report",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-schema", [
              #("src/a b'c/é.gleam", nested_source),
            ])
          let standards =
            ExceptedStandards(
              rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
              root:,
              exceptions: [#(WarnLineRule(line: 1), "src/a b'c/é.gleam")],
            )

          // Act
          let saved =
            run_in_vm(
              arguments: ["--exceptions", "--reporter=sarif"],
              standards:,
            )

          // Assert
          load_sarif_problems(saved.output)
          |> should
          |> be_equal([])
          |> or_fail_with("Expected no problem of the schema")
        },
      ),
    ]),
    group("fixes", [
      it("shows the fixes of the run that saved the log, with the agent", fn() {
        // Arrange
        let root = create_package_with("rp-fixes", [#("src/shop.gleam", one)])
        let standards = RootedStandards(rules: [ThreeFixes], root:)
        let file = root <> "/run.sarif"
        let shown = run_in_vm(arguments: ["--reporter=agent"], standards:)
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=agent"], standards:)

        // Assert
        #(contains(shown.output, "fix: Put {0} (safe"), outcome.output)
        |> should
        |> be_equal(#(True, shown.output))
        |> or_fail_with("Expected the three fixes of the run")
      }),
      it("gives back the log of a run with fixes, byte for byte", fn() {
        // Arrange
        let root =
          create_package_with("rp-fixes-sarif", [#("src/shop.gleam", one)])
        let standards = RootedStandards(rules: [ThreeFixes], root:)
        let saved = run_in_vm(arguments: ["--reporter=sarif"], standards:)
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, saved.output)

        // Act
        let outcome =
          run_in_vm(arguments: ["report", file, "--reporter=sarif"], standards:)

        // Assert
        #(
          contains(
            saved.output,
            "\"fixes\":[{\"description\":{\"text\":\"Put {{0}}\"}",
          ),
          load_sarif_problems(saved.output),
          outcome.output,
        )
        |> should
        |> be_equal(#(True, [], saved.output))
        |> or_fail_with(
          "Expected the same log with its fixes, and no problem of the schema",
        )
      }),
      it("refuses a fix that names a file outside the repository", fn() {
        // Arrange
        let changes = [
          #("/src/note.gleam\"", "/../x\""),
          #(
            "\"uri\":\"build/test-cli-rp-fixes-out/src/note.gleam",
            "\"uri\":\"file:///etc/x",
          ),
        ]

        // Act
        let outputs = map(changes, run_changed_fix_log("rp-fixes-out", _))

        // Assert
        outputs
        |> should
        |> be_equal([True, True])
        |> or_fail_with("Expected each log to be refused")
      }),
      it("refuses a fix with a region below 0, no length or no safety", fn() {
        // Arrange
        let changes = [
          #(
            "\"deletedRegion\":{\"byteOffset\":",
            "\"deletedRegion\":{\"byteOffset\":-",
          ),
          #(",\"byteLength\":1}", "}"),
          #("\"safety\":\"safe\"", "\"safety\":\"sure\""),
        ]

        // Act
        let outputs = map(changes, run_changed_fix_log("rp-fixes-bad", _))

        // Assert
        outputs
        |> should
        |> be_equal([True, True, True])
        |> or_fail_with("Expected each log to be refused")
      }),
    ]),
    group("--save-result", [
      it("saves a log that report shows with the text of the run", fn() {
        // Arrange
        let root =
          create_package_with("rp-save", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )
        let file = root <> "/build/out/run.sarif"
        let shown = run_in_vm(arguments: [], standards:)
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with("Expected the text of the run that saved the log")
      }),
      it("prints the text of the reporter when it saves the log", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-print", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )
        let shown = run_in_vm(arguments: [], standards:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--save-result=" <> root <> "/run.sarif"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with("Expected the same text as a run with no --save-result")
      }),
      it(
        "saves the log in the folder of the run when the file has no folder",
        fn() {
          // Arrange
          let root =
            create_package_with("rp-save-here", [
              #("src/a b'c/é.gleam", nested_source),
              #("src/clean.gleam", clean_source),
            ])
          let standards =
            RootedStandards(
              rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
              root: ".",
            )
          let shown = run_in_vm_at(folder: root, arguments: [], standards:)
          let _saved =
            run_in_vm_at(
              folder: root,
              arguments: ["--save-result=run.sarif"],
              standards:,
            )

          // Act
          let outcome =
            run_in_vm_at(
              folder: root,
              arguments: ["report", "run.sarif"],
              standards:,
            )

          // Assert
          outcome.output
          |> should
          |> be_equal(shown.output)
          |> or_fail_with("Expected the log in the folder of the run")
        },
      ),
      it("shows a saved run again after its files are gone", fn() {
        // Arrange
        let root =
          create_package_with("rp-gone", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )
        let file = root <> "/run.sarif"
        let shown = run_in_vm(arguments: [], standards:)
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)
        let assert Ok(Nil) = delete(root <> "/src")

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(shown.output)
        |> or_fail_with(
          "Expected the text of the saved run, with no source file",
        )
      }),
      it("gives exit code 2 for a saved run that stopped", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-stopped", [
            #("src/broken.gleam", "pub fn {"),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )
        let file = root <> "/run.sarif"
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
      it("refuses --save-result with fix", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-fix", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--save-result=" <> root <> "/run.sarif"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "--save-result goes only with a full run, check or message",
        )
        |> or_fail_with("Expected the reason")
      }),
      it("asks for the file of --save-result when it has no =", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-bare", [
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--save-result"], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("--save-result needs a file after =")
        |> or_fail_with("Expected: --save-result needs a file after =")
      }),
      it("refuses --tree without the word message", fn() {
        // Arrange
        let root =
          create_package_with("rp-tree-alone", [
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["--tree=abc1234"], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("--tree goes only with the word message")
        |> or_fail_with("Expected: --tree goes only with the word message")
      }),
      it("refuses a flag in the place of the file", fn() {
        // Arrange
        let root =
          create_package_with("rp-flag-file", [
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome = run_in_vm(arguments: ["report", "--quiet"], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("report takes the file of a saved result")
        |> or_fail_with("Expected: report takes the file of a saved result")
      }),
      it("refuses an empty name of a reporter", fn() {
        // Arrange
        let root =
          create_package_with("rp-empty-reporter", [
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", root <> "/run.sarif", "--reporter="],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("report takes the file of a saved result")
        |> or_fail_with("Expected: report takes the file of a saved result")
      }),
      it("asks for the file of --save-result", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-empty", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )

        // Act
        let outcome = run_in_vm(arguments: ["--save-result="], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("--save-result needs a file after =")
        |> or_fail_with("Expected the reason")
      }),
      it("stops when it cannot write the log", fn() {
        // Arrange
        let root =
          create_package_with("rp-save-blocked", [
            #("src/a b'c/é.gleam", nested_source),
            #("src/clean.gleam", clean_source),
          ])
        let standards =
          RootedStandards(
            rules: [NoNestedCase(max_depth: 1), WarnLineRule(line: 1)],
            root:,
          )
        let assert Ok(Nil) = write(root <> "/taken", "a file")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["--save-result=" <> root <> "/taken/run.sarif"],
            standards:,
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2")
      }),
    ]),
    group("a log that it cannot show", [
      it("refuses a log with a path that leaves the repository", fn() {
        // Arrange
        let root =
          create_package_with("rp-leave", [#("src/nest.gleam", nested_source)])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
        let file = root <> "/run.sarif"
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)
        let assert Ok(text) = read(file)
        let assert Ok(Nil) =
          write(
            file,
            replace(
              text,
              "\"uri\":\"" <> root <> "/src/nest.gleam",
              "\"uri\":\"../../etc/passwd",
            ),
          )

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "report cannot show "
            <> file
            <> ": the file is not a SARIF log that dream_quality wrote: a part of it has another shape",
          errors: "",
        ))
        |> or_fail_with("Expected the log to be refused")
      }),
      it("refuses a log with an absolute path", fn() {
        // Arrange
        let root =
          create_package_with("rp-absolute", [
            #("src/nest.gleam", nested_source),
          ])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
        let file = root <> "/run.sarif"
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)
        let assert Ok(text) = read(file)
        let assert Ok(Nil) =
          write(
            file,
            replace(
              text,
              "\"uri\":\"" <> root <> "/src/nest.gleam",
              "\"uri\":\"file:///etc/passwd",
            ),
          )

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "report cannot show "
            <> file
            <> ": the file is not a SARIF log that dream_quality wrote: a part of it has another shape",
          errors: "",
        ))
        |> or_fail_with("Expected the log to be refused")
      }),
      it("refuses a log with a package folder that leaves the repository", fn() {
        // Arrange
        let root =
          create_package_with("rp-folder", [#("src/nest.gleam", nested_source)])
        let standards =
          RootedStandards(rules: [NoNestedCase(max_depth: 1)], root:)
        let file = root <> "/run.sarif"
        let _saved =
          run_in_vm(arguments: ["--save-result=" <> file], standards:)
        let assert Ok(text) = read(file)
        let assert Ok(Nil) =
          write(
            file,
            replace(text, "\"packageFolder\":\"\"", "\"packageFolder\":\"../\""),
          )

        // Act
        let outcome = run_in_vm(arguments: ["report", file], standards:)

        // Assert
        outcome
        |> should
        |> be_equal(Printed(
          exit_code: 2,
          output: "report cannot show "
            <> file
            <> ": the file is not a SARIF log that dream_quality wrote: a part of it has another shape",
          errors: "",
        ))
        |> or_fail_with("Expected the log to be refused")
      }),
      it("says that a log of another tool is not of dream_quality", fn() {
        // Arrange
        let root =
          create_package_with("rp-other-name", [
            #("src/clean.gleam", clean_source),
          ])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, create_log_at("src/a.gleam"))

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("the file is a SARIF log of t, not of dream_quality")
        |> or_fail_with(
          "Expected: the file is a SARIF log of t, not of dream_quality",
        )
      }),
      it("stops with exit code 2 for a log of the bags of version 3", fn() {
        // Arrange
        let root =
          create_package_with("rp-version-three", [
            #("src/clean.gleam", clean_source),
          ])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) =
          write(
            file,
            "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"dream_quality\",\"rules\":[]}},\"invocations\":[{\"toolExecutionNotifications\":[]}],\"properties\":{\"schemaVersion\":3}}]}",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.exit_code
        |> should
        |> be_equal(2)
        |> or_fail_with("Expected exit code 2 for a log of an older version")
      }),
      it("refuses a log with bags of another version", fn() {
        // Arrange
        let root =
          create_package_with("rp-version", [#("src/clean.gleam", clean_source)])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) =
          write(
            file,
            "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"dream_quality\",\"rules\":[]}},\"invocations\":[{\"toolExecutionNotifications\":[]}],\"properties\":{\"schemaVersion\":1}}]}",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string(
          "the file has the bags of version 1, and this dream_quality reads version 4",
        )
        |> or_fail_with(
          "Expected: the file has the bags of version 1, and this dream_quality reads version 4",
        )
      }),
      it("refuses a file that is not JSON", fn() {
        // Arrange
        let root =
          create_package_with("rp-text", [#("src/clean.gleam", clean_source)])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "not json")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("the file is not JSON")
        |> or_fail_with("Expected: the file is not JSON")
      }),
      it("refuses an empty file", fn() {
        // Arrange
        let root =
          create_package_with("rp-empty", [#("src/clean.gleam", clean_source)])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("the file is not JSON")
        |> or_fail_with("Expected: the file is not JSON")
      }),
      it("refuses a log with two runs", fn() {
        // Arrange
        let root =
          create_package_with("rp-two-runs", [
            #("src/clean.gleam", clean_source),
          ])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) =
          write(
            file,
            "{\"version\":\"2.1.0\",\"runs\":[{\"tool\":{\"driver\":{\"name\":\"dream_quality\"}}},{\"tool\":{\"driver\":{\"name\":\"dream_quality\"}}}]}",
          )

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("a part of it has another shape")
        |> or_fail_with("Expected: a part of it has another shape")
      }),
      it("says that it cannot read a missing file", fn() {
        // Arrange
        let root =
          create_package_with("rp-missing", [#("src/clean.gleam", clean_source)])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "x")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", root <> "/missing.sarif"],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("report cannot read")
        |> or_fail_with("Expected: report cannot read")
      }),
      it("says that it knows no reporter of that name", fn() {
        // Arrange
        let root =
          create_package_with("rp-reporter", [
            #("src/clean.gleam", clean_source),
          ])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "x")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file, "--reporter=nothing"],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("report knows no reporter nothing")
        |> or_fail_with("Expected: report knows no reporter nothing")
      }),
      it("asks for the file when it has none", fn() {
        // Arrange
        let root =
          create_package_with("rp-no-file", [#("src/clean.gleam", clean_source)])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "x")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report"],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("report takes the file of a saved result")
        |> or_fail_with("Expected: report takes the file of a saved result")
      }),
      it("refuses a second file", fn() {
        // Arrange
        let root =
          create_package_with("rp-two-files", [
            #("src/clean.gleam", clean_source),
          ])
        let file = root <> "/run.sarif"
        let assert Ok(Nil) = write(file, "x")

        // Act
        let outcome =
          run_in_vm(
            arguments: ["report", file, file],
            standards: RootedStandards(
              rules: [NoNestedCase(max_depth: 1)],
              root:,
            ),
          )

        // Assert
        outcome.output
        |> should
        |> contain_string("report takes the file of a saved result")
        |> or_fail_with("Expected: report takes the file of a saved result")
      }),
    ]),
  ])
}

const nested_source =
  "pub fn get(a: Int) -> String {\n  case a {\n    1 -> case a {\n      _ -> \"😀{}\"\n    }\n    _ -> \"e\\u{0301}\"\n  }\n}\n"

const clean_source = "pub fn get_one() -> Int {\n  1\n}\n"

const one = "pub fn get_total() -> Int {\n  1\n}\n"

/// Saves a run of `Fix.ThreeFixes`, changes the text of the log, and says
/// whether `report` refuses it. The change must be in the log, or the
/// test would prove nothing.
fn run_changed_fix_log(name: String, change: #(String, String)) -> Bool {
  let root = create_package_with(name, [#("src/shop.gleam", one)])
  let standards = RootedStandards(rules: [ThreeFixes], root:)
  let file = root <> "/run.sarif"
  let _saved = run_in_vm(arguments: ["--save-result=" <> file], standards:)
  let assert Ok(text) = read(file)
  let assert True = contains(text, change.0)
  let assert Ok(Nil) = write(file, replace(text, change.0, change.1))
  let outcome = run_in_vm(arguments: ["report", file], standards:)
  // The next case of the same test makes the package again, with the same
  // path, because the path is part of the text that it changes.
  remove_paths([root])
  outcome
  == Printed(
    exit_code: 2,
    output: "report cannot show "
      <> file
      <> ": the file is not a SARIF log that dream_quality wrote: a part of it has another shape",
    errors: "",
  )
}
