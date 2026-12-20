//// The tests of a run of the command with a rule that reads the types of
//// the public API: the compiler is asked only when such a rule is on, a
//// package that does not compile stops the run, and a rule that sees no
//// public module says so.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  type Printed, type TestRule, BlankStandards, BuiltStandards, NoNestedCase,
  NoTextError, NoTextErrorIn, run_in_vm_at, run_in_vm_at_with,
}
import fixtures/packages.{create_directory_if_missing, save_file}
import fixtures/projects.{
  create_package_toml, create_program_folder, create_project_folder,
}
import gleam/string.{contains, ends_with, split, starts_with}
import simplifile.{is_file, set_permissions_octal}

pub fn tests() -> TestSuite {
  describe("a run with a rule that reads types", [
    it("reports a problem at its path in the package", fn() {
      // Arrange
      let root = create_shop("found", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, text_error_message))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with("Expected exit code 1 and the problem")
    }),
    it(
      "checks a package with a warning and a test module that does not compile",
      fn() {
        // Arrange
        let root =
          create_shop(
            "test-broken",
            "pub fn charge() -> Result(Int, String) {\n  let unused = 1\n  Ok(1)\n}\n",
          )
        create_directory_if_missing(root <> "/test")
        save_file(
          root <> "/test/shop_test.gleam",
          "pub fn main() -> Int {\n  \"text\"\n}\n",
        )

        // Act
        let printed = run_rules(root, [NoTextError], arguments: [])

        // Assert
        #(printed.exit_code, contains(printed.output, text_error_message))
        |> should
        |> be_equal(#(1, True))
        |> or_fail_with("Expected the problem of the source")
      },
    ),
    it("leaves no manifest.toml in a package that had none", fn() {
      // Arrange
      let root = create_shop("manifest", text_error_source)

      // Act
      let _printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      is_file(root <> "/manifest.toml")
      |> should
      |> be_equal(Ok(False))
      |> or_fail_with("Expected no new file that Git sees")
    }),
    it(
      "stops with exit code 2 when the code does not compile, and still runs the other rules",
      fn() {
        // Arrange
        let root = create_shop("broken", broken_source)

        // Act
        let printed =
          run_rules(
            root,
            [NoTextError, NoNestedCase(max_depth: 1)],
            arguments: [],
          )

        // Assert
        #(
          printed.exit_code,
          contains(
            printed.output,
            "gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error: Type mismatch at src/shop.gleam:",
          ),
          contains(printed.output, "[Lint.NoNestedCase]"),
        )
        |> should
        |> be_equal(#(2, True, True))
        |> or_fail_with("Expected the error of Gleam and the nested case")
      },
    ),
    it("does not ask the compiler when no rule that reads types is on", fn() {
      // Arrange
      let root = create_shop("untyped", broken_source)

      // Act
      let printed = run_rules(root, [NoNestedCase(max_depth: 1)], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, "gleam export"))
      |> should
      |> be_equal(#(1, False))
      |> or_fail_with("Expected the broken code to pass the export by")
    }),
    it("does not ask the compiler when --only leaves the rule out", fn() {
      // Arrange
      let root = create_shop("only", broken_source)

      // Act
      let printed =
        run_rules(root, [NoTextError, NoNestedCase(max_depth: 1)], arguments: [
          "--only=Lint.NoNestedCase",
        ])

      // Assert
      #(printed.exit_code, contains(printed.output, "gleam export"))
      |> should
      |> be_equal(#(1, False))
      |> or_fail_with("Expected --only to turn the rule off")
    }),
    it("says that a rule that covers only tests checked nothing", fn() {
      // Arrange
      let root = create_shop("tests-only", text_error_source)
      create_directory_if_missing(root <> "/test")
      save_file(root <> "/test/shop_test.gleam", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextErrorIn(include: ["test/**"])], [])

      // Assert
      #(
        printed.exit_code,
        contains(
          printed.output,
          "Api.NoTextError reads the types of the public API, and covers no public module under src, so it checked nothing: change its include or exclude",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the rule that saw nothing to stop the run")
    }),
    it("stops with the text of Gleam when a dependency cannot be found", fn() {
      // Arrange
      let root = create_shop("missing-dependency", text_error_source)
      save_file(
        root <> "/gleam.toml",
        "name = \"shop\"\n\n[dependencies]\nno_such_package_of_the_tests = { path = \"../no-such-folder\" }\n",
      )

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(
        printed.exit_code,
        contains(
          printed.output,
          "gleam export package-interface stopped with exit code 1, so the rules that read types did not run: error:",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the error of Gleam")
    }),
    it("works in a folder whose path has a space", fn() {
      // Arrange
      let root = create_shop("with space", text_error_source)

      // Act
      let printed = run_rules(root, [NoTextError], arguments: [])

      // Assert
      #(printed.exit_code, contains(printed.output, text_error_message))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with("Expected the run to work in a folder with a space")
    }),
    it("names a target of gleam.toml that is not a text", fn() {
      // Arrange
      let root = create_shop("target-number", text_error_source)
      save_file(root <> "/gleam.toml", "name = \"shop\"\ntarget = 1\n")

      // Act
      let printed = run_with_gleam(root, "exit 0")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(2, "the target in ./gleam.toml is Int where String must be"))
      |> or_fail_with("Expected the target that is not a text")
    }),
    it("names a gleam.toml that does not parse", fn() {
      // Arrange
      let root = create_shop("toml-broken", text_error_source)
      save_file(root <> "/gleam.toml", "name = \"shop\"\ntarget = \n")

      // Act
      let printed = run_with_gleam(root, "exit 0")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the rules that read types cannot parse ./gleam.toml: found   where value must be",
      ))
      |> or_fail_with("Expected the parse error")
    }),
    it("names a gleam.toml that cannot be read", fn() {
      // Arrange
      let root = create_shop("toml-locked", text_error_source)
      let assert Ok(Nil) = set_permissions_octal(root <> "/gleam.toml", 0o000)

      // Act
      let printed = run_with_gleam(root, "exit 0")

      // Assert
      let assert Ok(Nil) = set_permissions_octal(root <> "/gleam.toml", 0o644)
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the rules that read types cannot read ./gleam.toml: Permission denied",
      ))
      |> or_fail_with("Expected the read error")
    }),
    it("says that the manifest of the compiler is left", fn() {
      // Arrange
      let root = create_shop("manifest-left", text_error_source)

      // Act
      let printed =
        run_with_gleam(
          root,
          "printf x > manifest.toml; /bin/chmod 555 .; exit 1",
        )

      // Assert
      let assert Ok(Nil) = set_permissions_octal(root, 0o755)
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the compiler wrote ./manifest.toml, and the rules that read types cannot delete it: Permission denied: delete it",
      ))
      |> or_fail_with("Expected the manifest that is left")
    }),
    it("says that the command gleam is missing", fn() {
      // Arrange
      let root = create_shop("missing", text_error_source)

      // Act
      let printed = run_with_path(root, create_program_folder(root))

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the rules that read types need the command gleam, and it is not on the PATH",
      ))
      |> or_fail_with("Expected the message about gleam")
    }),
    it("gives the whole output of gleam when it has no error line", fn() {
      // Arrange
      let root = create_shop("plain-output", text_error_source)

      // Act
      let printed = run_with_gleam(root, "echo 'the cache is locked'; exit 3")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "gleam export package-interface stopped with exit code 3, so the rules that read types did not run: the cache is locked",
      ))
      |> or_fail_with("Expected the output of gleam")
    }),
    it("says that a file of the types ends too early", fn() {
      // Arrange
      let root = create_shop("end", text_error_source)

      // Act
      let printed = run_with_gleam(root, "printf '{' > \"$4\"")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the types from this version of Gleam have a form that this version of dream_quality cannot read (the file ends too early): use a version of Gleam that it supports",
      ))
      |> or_fail_with("Expected the end of the file")
    }),
    it("says which byte of a file of the types it cannot read", fn() {
      // Arrange
      let root = create_shop("byte", text_error_source)

      // Act
      let printed = run_with_gleam(root, "printf 'x' > \"$4\"")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the types from this version of Gleam have a form that this version of dream_quality cannot read (an unexpected byte 0x78): use a version of Gleam that it supports",
      ))
      |> or_fail_with("Expected the byte")
    }),
    it("says which text of a file of the types it cannot read", fn() {
      // Arrange
      let root = create_shop("sequence", text_error_source)

      // Act
      let printed = run_with_gleam(root, "printf '\"\\\\uZZZZ\"' > \"$4\"")

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the types from this version of Gleam have a form that this version of dream_quality cannot read (an unexpected text \\uZZZZ): use a version of Gleam that it supports",
      ))
      |> or_fail_with("Expected the text")
    }),
    it("names the part of a file of the types with an unknown kind", fn() {
      // Arrange
      let root = create_shop("kind", text_error_source)

      // Act
      let printed =
        run_with_gleam(
          root,
          "printf '{\"name\":\"shop\",\"modules\":{\"shop\":{\"functions\":{\"charge\":{\"parameters\":[],\"return\":{\"kind\":\"alien\"}}},\"types\":{},\"type-aliases\":{},\"constants\":{}}}}' > \"$4\"",
        )

      // Assert
      #(printed.exit_code, get_first_line(printed))
      |> should
      |> be_equal(#(
        2,
        "the types from this version of Gleam have a form that this version of dream_quality cannot read (an unknown part at modules.shop.functions.charge.return (expected a kind of type: named, fn, tuple or variable)): use a version of Gleam that it supports",
      ))
      |> or_fail_with("Expected the part with the unknown kind")
    }),
    it("says when gleam writes no file of the types", fn() {
      // Arrange
      let root = create_shop("no-file", text_error_source)

      // Act
      let printed = run_with_gleam(root, "exit 0")

      // Assert
      let line = get_first_line(printed)
      #(
        printed.exit_code,
        starts_with(
          line,
          "the rules that read types cannot read ./build/dream_quality_types_",
        ),
        ends_with(line, ".json: No such file or directory"),
      )
      |> should
      |> be_equal(#(2, True, True))
      |> or_fail_with("Expected the missing file")
    }),
  ])
}

const text_error_source =
  "pub fn charge() -> Result(Int, String) {\n  Ok(1)\n}\n"

const broken_source =
  "pub fn charge() -> Int {\n  case 1 {\n    _ -> case 2 {\n      _ -> \"text\"\n    }\n  }\n}\n"

const text_error_message =
  "src/shop.gleam:1:1: [Api.NoTextError] charge returns a Result with a String error: give the error a type with one constructor for each case"

/// A package under build/ with one module, `src/shop.gleam`, and no
/// `manifest.toml`.
fn create_shop(folder: String, source: String) -> String {
  let root = "build/test-types-" <> folder
  create_project_folder(root)
  create_package_toml(root, name: "shop")
  create_directory_if_missing(root <> "/src")
  save_file(root <> "/src/shop.gleam", source)
  root
}

fn run_rules(
  root: String,
  rules: List(TestRule),
  arguments arguments: List(String),
) -> Printed {
  run_in_vm_at(
    folder: root,
    arguments:,
    standards: BuiltStandards(base: BlankStandards, rules:, reporters: []),
  )
}

/// Runs the rule with a `gleam` of the test first on the `PATH`: a shell
/// script that does what `script` says, with the file of `--out` in `$4`.
fn run_with_gleam(root: String, script: String) -> Printed {
  let folder = create_program_folder(root)
  save_file(folder <> "/gleam", "#!/bin/sh\nmkdir -p build\n" <> script <> "\n")
  let assert Ok(Nil) = set_permissions_octal(folder <> "/gleam", 0o755)
  run_with_path(root, folder)
}

fn run_with_path(root: String, path: String) -> Printed {
  run_in_vm_at_with(
    folder: root,
    arguments: [],
    standards: BuiltStandards(
      base: BlankStandards,
      rules: [NoTextError],
      reporters: [],
    ),
    environment: [#("PATH", path)],
  )
}

/// The first line of the output, which holds the diagnostic.
fn get_first_line(printed: Printed) -> String {
  case split(printed.output, "\n") {
    [first, ..] -> first
    [] -> ""
  }
}
