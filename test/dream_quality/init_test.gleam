//// The word init: it writes the first dev/our_standards.gleam of a
//// package, blank or from a rule package, also for a package in another
//// folder. It never changes a file, and each file that it writes compiles:
//// the files in test/snippets/init are what it writes.

import dream_quality/internal/cli/command_line.{CliOutcome, run_with}
import dream_quality/internal/cli/init.{run_init}
import dream_quality/standards.{create_standards}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, get_current_directory,
  save_file,
}
import gleam/list.{drop, find, length, take}
import gleam/string.{drop_end, join, split, starts_with, trim_end}
import simplifile.{read, set_permissions_octal}

pub fn tests() -> TestSuite {
  describe("init", [
    it("writes a blank file that compiles", fn() {
      // Arrange
      let folder = create_init_folder("blank")

      // Act
      let _ = run_init([], folder)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(read_text("test/snippets/init/blank.gleam"))
      |> or_fail_with("Expected the text of test/snippets/init/blank.gleam")
    }),
    it("says what to do after a blank start", fn() {
      // Arrange
      let folder = create_init_folder("blank-text")

      // Act
      let outcome = run_init(get_init_arguments("init_blank"), folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(exit_code: 0, output: read_output("init_blank")))
      |> or_fail_with(
        "Expected the text of test/snippets/output/init_blank.txt",
      )
    }),
    it("writes a file that starts from a rule package", fn() {
      // Arrange
      let folder = create_package_folder("package", source: shop_source())

      // Act
      let _ = run_init(["--package=shop_standards"], folder)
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
      let outcome = run_init(get_init_arguments("init_package"), folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(exit_code: 0, output: read_output("init_package")))
      |> or_fail_with(
        "Expected the text of test/snippets/output/init_package.txt",
      )
    }),
    it("writes the standards of a package in the folder above", fn() {
      // Arrange
      let folder = create_standards_project("root")

      // Act
      let _ = run_init(["--root=.."], folder)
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
      let outcome = run_init(get_init_arguments("init_root"), folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(exit_code: 0, output: read_output("init_root")))
      |> or_fail_with("Expected the text of test/snippets/output/init_root.txt")
    }),
    it("leaves out no folder when this folder is outside the root", fn() {
      // Arrange
      let other = create_init_folder("root-other")
      let folder = create_init_folder("root-outside")
      let _ = other

      // Act
      let _ =
        run_init(
          ["--root=../test-init-root-other", "--package=shop_standards"],
          folder,
        )
      let outcome = run_init(["--root=../test-init-root-other"], folder)
      let written = read_text(folder <> "/dev/our_standards.gleam")
      let _ = outcome

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command}\nimport dream_quality/standards.{create_standards, set_root}\n\npub fn main() -> Nil {\n  create_standards()\n  |> set_root(\"../test-init-root-other\")\n  |> run_command\n}\n",
      )
      |> or_fail_with("Expected set_root, and no set_exclude")
    }),
    it("never changes a file that is there", fn() {
      // Arrange
      let folder = create_init_folder("exists")
      save_nested(folder <> "/dev/our_standards.gleam", "keep")

      // Act
      let _ = run_init([], folder)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal("keep")
      |> or_fail_with("Expected the file to stay as it was")
    }),
    it("says why when the file is there", fn() {
      // Arrange
      let folder = create_init_folder("exists-text")
      save_nested(folder <> "/dev/our_standards.gleam", "keep")

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "dev/our_standards.gleam is there already, and init never changes a file. Change it yourself, or remove it and run init again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a folder with no gleam.toml", fn() {
      // Arrange
      let folder = "build/test-init-none"
      create_empty_directory(folder)

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "this folder has no gleam.toml: run init in the folder of a Gleam package, or make one with gleam new",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a root with no gleam.toml", fn() {
      // Arrange
      let folder = create_init_folder("root-none")

      // Act
      let outcome = run_init(["--root=src"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "the folder src of --root has no gleam.toml: give the folder of the package that the standards check, relative to this folder",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses an unknown argument", fn() {
      // Arrange
      let folder = create_init_folder("unknown")

      // Act
      let outcome = run_init(["--force"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "unknown argument of init: --force. init takes --package=NAME and --root=FOLDER",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a package with no name", fn() {
      // Arrange
      let folder = create_init_folder("empty-name")

      // Act
      let outcome = run_init(["--package="], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "unknown argument of init: --package=. init takes --package=NAME and --root=FOLDER",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("refuses a root with no folder", fn() {
      // Arrange
      let folder = create_init_folder("empty-root")

      // Act
      let outcome = run_init(["--root="], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "unknown argument of init: --root=. init takes --package=NAME and --root=FOLDER",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("asks to add the package when there is no manifest", fn() {
      // Arrange
      let folder = create_init_folder("no-manifest")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "this package has no manifest.toml yet: add the rule package with gleam add, then run init again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("asks to add a package that is not a dependency", fn() {
      // Arrange
      let folder =
        create_package_folder("not-dependency", source: shop_source())

      // Act
      let outcome = run_init(["--package=other_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "other_standards is not a dependency of this package: add it with gleam add --dev other_standards, or with gleam add other_standards in a project of its own, then run init again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest does not parse", fn() {
      // Arrange
      let folder = create_init_folder("bad-manifest")
      save_nested(folder <> "/manifest.toml", "packages = [")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "manifest.toml does not parse: found EOF where value must be. Remove it, and let gleam write it again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest has no packages", fn() {
      // Arrange
      let folder = create_init_folder("no-packages")
      save_nested(folder <> "/manifest.toml", "packages = 1\n")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "manifest.toml has no list of packages: the key packages is Int, not Array. Remove it, and let gleam write it again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why a manifest has no key of packages", fn() {
      // Arrange
      let folder = create_init_folder("no-packages-key")
      save_nested(folder <> "/manifest.toml", "other = 1\n")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "manifest.toml has no list of packages: no key packages. Remove it, and let gleam write it again",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "could not read ../nowhere/src/shop_standards.gleam: No such file or directory",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says where the source of a package does not parse", fn() {
      // Arrange
      let folder =
        create_package_folder("unparseable", source: "pub fn broken( {\n")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-unparseable-source/src/shop_standards.gleam does not parse at line 1, column 16, so init wrote nothing",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it(
      "finds no package in a package with no function that gives a package",
      fn() {
        // Arrange
        let name = "none"
        let folder =
          create_package_folder(
            name,
            source: "import dream_quality.{type Rule}\n\npub fn no_nested_case() -> Rule {\n  todo\n}\n",
          )

        // Act
        let outcome = run_init(["--package=shop_standards"], folder)

        // Assert
        outcome
        |> should
        |> be_equal(CliOutcome(
          exit_code: 2,
          output: "../test-init-"
            <> name
            <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
        let outcome = run_init(["--package=shop_standards"], folder)

        // Assert
        outcome
        |> should
        |> be_equal(CliOutcome(
          exit_code: 2,
          output: "../test-init-"
            <> name
            <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-two-source/src/shop_standards.gleam has more than one public function that gives a RulePackage: create_a, create_b. init cannot choose, so it wrote nothing. Write dev/our_standards.gleam yourself, with the one that you want",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot check for gleam.toml", fn() {
      // Arrange
      let folder = create_init_folder("file-folder") <> "/gleam.toml"

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "could not read " <> folder <> "/gleam.toml: Not a directory",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot check for the file", fn() {
      // Arrange
      let folder = create_init_folder("dev-file")
      save_nested(folder <> "/dev", "a file")

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "could not read "
          <> folder
          <> "/dev/our_standards.gleam: Not a directory",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot read the manifest", fn() {
      // Arrange
      let folder = create_init_folder("manifest-folder")
      create_directory_if_missing(folder <> "/manifest.toml")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "could not read " <> folder <> "/manifest.toml: Is a directory",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says why it cannot write the file", fn() {
      // Arrange
      let folder = create_init_folder("locked")
      create_directory_if_missing(folder <> "/dev")
      set_read_only(folder <> "/dev")

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "could not write "
          <> folder
          <> "/dev/our_standards.gleam: Permission denied",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says where the source of a package ends too soon", fn() {
      // Arrange
      let folder = create_package_folder("cut-short", source: "pub fn broken(")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-cut-short-source/src/shop_standards.gleam does not parse at line 1, column 15, so init wrote nothing",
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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "../test-init-"
          <> name
          <> "-source/src/shop_standards.gleam has no public function without parameters that gives a RulePackage, so init wrote nothing. A rule package has one, such as pub fn create_my_standards() -> RulePackage",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("says that a key of the manifest is there two times", fn() {
      // Arrange
      let folder = create_init_folder("twice")
      save_nested(folder <> "/manifest.toml", "packages = []\npackages = []\n")

      // Act
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "manifest.toml does not parse: the key packages is there two times. Remove it, and let gleam write it again",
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
      let _ = run_init(["--root=" <> root], folder)
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command}\nimport dream_quality/standards.{create_standards, set_root}\n\npub fn main() -> Nil {\n  create_standards()\n  |> set_root(\n    \""
        <> root
        <> "\",\n  )\n  |> run_command\n}\n",
      )
      |> or_fail_with("Expected the root as given, on its own line")
    }),
    it("refuses to change the file of this package", fn() {
      // Arrange
      let folder = "."

      // Act
      let outcome = run_init([], folder)

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "dev/our_standards.gleam is there already, and init never changes a file. Change it yourself, or remove it and run init again",
      ))
      |> or_fail_with("Expected exit code 2 and the reason")
    }),
    it("writes a root and a rule package together", fn() {
      // Arrange
      let _ = create_init_folder("both-root")
      let folder = create_package_folder("both", source: shop_source())

      // Act
      let _ =
        run_init(
          ["--root=../test-init-both-root", "--package=shop_standards"],
          folder,
        )
      let written = read_text(folder <> "/dev/our_standards.gleam")

      // Assert
      written
      |> should
      |> be_equal(
        "import dream_quality/command.{run_command}\nimport dream_quality/standards.{add_package, create_standards, set_root}\nimport shop_standards.{create_shop_standards}\n\npub fn main() -> Nil {\n  create_standards()\n  |> add_package(create_shop_standards())\n  |> set_root(\"../test-init-both-root\")\n  |> run_command\n}\n",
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
      let outcome = run_with(arguments, create_standards())

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "gleam run -m dream_quality -- init [--package=NAME] [--root=FOLDER]",
      )
      |> or_fail_with("Expected init in the usage")
    }),
    it("finds the package through a type under another name", fn() {
      // Arrange
      let folder =
        create_package_folder(
          "alias-type",
          source: "import dream_quality.{type RulePackage as Pack}\n\npub fn create() -> Pack {\n  todo\n}\n",
        )

      // Act
      let _ = run_init(["--package=shop_standards"], folder)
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
      let _ = run_init(["--package=shop_standards"], folder)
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
      let _ = run_init(["--package=shop_standards"], folder)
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
      let outcome = run_init(["--package=shop_standards"], folder)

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
      let outcome = run_init(["--package=shop_standards"], folder)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "Wrote dev/our_standards.gleam.\n\nAll rules of shop_standards are on. Next:\n1. Run the checks: gleam run -m our_standards\n2. Change a rule with set_rule, and give it your form of the rule.\n3. Turn a rule off with set_rule and set_severity(Off).\nEach run shows what you changed.",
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
      let _ = run_init(["--package=" <> name], folder)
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
      let _ = run_init(["--root=.."], folder)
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
      let outcome = run_with(arguments, create_standards())

      // Assert
      outcome
      |> should
      |> be_equal(CliOutcome(
        exit_code: 2,
        output: "init writes the first standards of a package, and starts with gleam run -m dream_quality -- init. Add --help to see the options",
      ))
      |> or_fail_with("Expected init to belong to dream_quality")
    }),
  ])
}

fn create_init_folder(name: String) -> String {
  let folder = "build/test-init-" <> name
  create_empty_directory(folder)
  save_nested(folder <> "/gleam.toml", "name = \"shop\"\n")
  folder
}

fn create_package_folder(name: String, source source: String) -> String {
  create_named_package_folder(name, name: "shop_standards", source: source)
}

fn create_named_package_folder(
  folder_name: String,
  name name: String,
  source source: String,
) -> String {
  let folder = create_init_folder(folder_name)
  let source_folder = "build/test-init-" <> folder_name <> "-source"
  create_empty_directory(source_folder)
  save_nested(source_folder <> "/src/" <> name <> ".gleam", source)
  save_nested(
    folder <> "/manifest.toml",
    create_manifest(
      name,
      source: "local",
      path: "../test-init-" <> folder_name <> "-source",
    ),
  )
  folder
}

fn create_manifest(
  name: String,
  source source: String,
  path path: String,
) -> String {
  "packages = [\n  { name = \""
  <> name
  <> "\", version = \"1.0.0\", build_tools = [\"gleam\"], requirements = [], source = \""
  <> source
  <> "\""
  <> case path {
    "" -> ""
    _ -> ", path = \"" <> path <> "\""
  }
  <> " },\n]\n"
}

fn create_standards_project(name: String) -> String {
  let package = create_init_folder(name)
  let folder = package <> "/standards"
  create_directory_if_missing(folder)
  save_nested(folder <> "/gleam.toml", "name = \"standards\"\n")
  folder
}

fn create_long_standards_project() -> String {
  let package = create_init_folder("long-root")
  let folder =
    package
    <> "/the_standards_of_a_team_in_a_folder_with_a_name_that_goes_on_and_on"
  create_directory_if_missing(folder)
  save_nested(folder <> "/gleam.toml", "name = \"standards\"\n")
  folder
}

fn shop_source() -> String {
  read_text("test/shop_standards.gleam")
}

fn read_text(path: String) -> String {
  let assert Ok(text) = read(path)
  text
}

fn read_output(name: String) -> String {
  read_text("test/snippets/output/" <> name <> ".txt")
  |> drop_end(1)
}

/// The arguments of init in a script of the guides.
fn get_init_arguments(script: String) -> List(String) {
  let lines =
    split(
      read_text("test/snippets/commands/" <> script <> ".sh"),
      "
",
    )
  let assert Ok(line) =
    find(lines, starts_with(_, "gleam run -m dream_quality -- init"))
  drop(split(line, " "), 6)
}

fn save_nested(path: String, content: String) -> Nil {
  let parts = split(path, "/")
  create_directory_if_missing(join(take(parts, length(parts) - 1), "/"))
  save_file(path, content)
}

fn set_read_only(path: String) -> Nil {
  let assert Ok(Nil) = set_permissions_octal(path, 0o555)
  Nil
}
