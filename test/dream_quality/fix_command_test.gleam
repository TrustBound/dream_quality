//// The command `fix`: it makes the fixes in a copy, proves them, and
//// writes them only when each proof passes. Each test builds a small
//// package with no dependency, so the command can build it.

import dream_quality/rules/modules.{
  Imports, PrivateFunctions, PublicFunctions, Types,
}
import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  BothOneToTwo, BothOverlap, EditPathRule, ExceptedStandards, FirstOneToTwo,
  InitStandards, LineRule, MissingFile, NoModulePrefixOff,
  NoNeedlessQualification, NoNew, NoNote, NoTextError, OldToNew, OneToOne,
  OneToTwo, OneToUnknown, OneToUnused, OrderInFile, OutsideFile, PeelOne,
  PriceOneToTwo, RateToFactor, RootedStandards, RulesStandards, TouchedOneToTwo,
  TwiceOneUnsafe, UnsafeOneToTwo, run_in_vm, run_in_vm_at, run_in_vm_with,
}
import fixtures/packages.{
  get_current_directory, save_file, set_full_permissions, set_no_permissions,
}
import fixtures/projects.{
  commit_package, create_fix_package, create_git_linked_package,
  create_linked_package, create_named_link_package, create_outside_package,
  mask_copy_folder, save_acting_program, save_failing_program,
}
import gleam/list.{map}
import gleam/string.{contains, starts_with}
import simplifile.{
  append, create_directory_all, create_symlink, read, set_permissions_octal,
  write,
}

pub fn tests() -> TestSuite {
  describe("fix", [
    it("says that there is no fix to make when no rule has one", fn() {
      // Arrange
      let root =
        create_fix_package(name: "none", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected no fix")
    }),
    it("makes no fix in a file with an exception of the standards", fn() {
      // Arrange
      let root =
        create_fix_package(name: "excepted", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        ExceptedStandards(rules: [NoNeedlessQualification], root:, exceptions: [
          #(NoNeedlessQualification, "src/shop.gleam"),
        ])

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected the covered problem to have no fix")
    }),
    it("fixes the other files of a package with an exception", fn() {
      // Arrange
      let root =
        create_fix_package(name: "excepted-other", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #(
            "src/shop/tax.gleam",
            "import shop/price\n\npub fn get_tax() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        ExceptedStandards(rules: [NoNeedlessQualification], root:, exceptions: [
          #(NoNeedlessQualification, "src/shop.gleam"),
        ])
      let _outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Act
      let sources = #(
        read(root <> "/src/shop.gleam"),
        read(root <> "/src/shop/tax.gleam"),
      )

      // Assert
      sources
      |> should
      |> be_equal(#(
        Ok(
          "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
        ),
        Ok(
          "import shop/price.{get_price}\n\npub fn get_tax() -> Int {\n  get_price()\n}\n",
        ),
      ))
      |> or_fail_with("Expected only the file without the exception to change")
    }),
    it("writes the name without its module, and adds it to the import", fn() {
      // Arrange
      let root =
        create_fix_package(name: "import", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("build/packages/note.txt", "The downloaded packages."),
        ])
      commit_package(root)
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _ = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected get_price in the import, with no module name")
    }),
    it("lists each fix and what the copy proved", fn() {
      // Arrange
      let root =
        create_fix_package(name: "listed", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      commit_package(root)
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      Ok(outcome.output <> "\n")
      |> should
      |> be_equal(read("test/snippets/output/fix.txt"))
      |> or_fail_with("Expected the fix and the proof of the docs")
    }),
    it("fixes a file where a crash names its place in the source", fn() {
      // Arrange
      let root =
        create_fix_package(name: "crash-place", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n\npub fn get_first(totals: List(Int)) -> Int {\n  let assert [first, ..] = totals as \"no total\"\n  first\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _ = run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n\npub fn get_first(totals: List(Int)) -> Int {\n  let assert [first, ..] = totals as \"no total\"\n  first\n}\n",
      ))
      |> or_fail_with("Expected the fix, with the places of the crash moved")
    }),
    it("moves each part with its comments, then fixes the moved names", fn() {
      // Arrange
      let root =
        create_fix_package(name: "order", files: [
          #(
            "src/shop.gleam",
            "//// The shop.\n\nimport shop/price\n\n/// Doubles.\nfn double(value: Int) -> Int {\n  value * 2\n}\n\n// The total.\n/// Gives the total.\npub fn get_total() -> Int {\n  double(price.get_price())\n}\n\npub type Cart {\n  Cart(total: Int)\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards =
        RootedStandards(
          rules: [
            OrderInFile(order: [
              Imports,
              Types,
              PublicFunctions,
              PrivateFunctions,
            ]),
            NoNeedlessQualification,
          ],
          root:,
        )

      // Act
      let _ = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "//// The shop.\n\nimport shop/price.{get_price}\n\npub type Cart {\n  Cart(total: Int)\n}\n\n// The total.\n/// Gives the total.\npub fn get_total() -> Int {\n  double(get_price())\n}\n\n/// Doubles.\nfn double(value: Int) -> Int {\n  value * 2\n}\n",
      ))
      |> or_fail_with("Expected the parts in order, each with its comments")
    }),
    it(
      "writes nothing with --show, and exits with 0 when each fix passes",
      fn() {
        // Arrange
        let source =
          "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n"
        let root =
          create_fix_package(name: "show", files: [
            #("src/shop.gleam", source),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          ])
        let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

        // Act
        let outcome = run_in_vm(arguments: ["fix", "--show"], standards:)

        // Assert
        #(outcome.exit_code, read(root <> "/src/shop.gleam"))
        |> should
        |> be_equal(#(0, Ok(source)))
        |> or_fail_with("Expected exit code 0, and the file as it was")
      },
    ),
    it("says what --show would fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "show-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--show", "--unsafe"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "The fixes of 1 problem in 1 file pass each proof, and fix --show wrote nothing.",
      )
      |> or_fail_with("Expected the --show heading")
    }),
    it("fixes only the files of the paths", fn() {
      // Arrange
      let other =
        "import shop/price\n\npub fn get_other() -> Int {\n  price.get_price()\n}\n"
      let root =
        create_fix_package(name: "paths", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/other.gleam", other),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _ = run_in_vm(arguments: ["fix", "src/shop.gleam"], standards:)

      // Assert
      read(root <> "/src/shop/other.gleam")
      |> should
      |> be_equal(Ok(other))
      |> or_fail_with("Expected the file outside the paths as it was")
    }),
    it("fixes a package that the root names by its absolute path", fn() {
      // Arrange
      let root =
        create_fix_package(name: "absolute", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      let standards =
        RootedStandards(
          rules: [NoNeedlessQualification],
          root: get_current_directory() <> "/" <> root,
        )

      // Act
      let _ = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected the fix at the absolute root")
    }),
    it("checks the folder of the command when the root is that folder", fn() {
      // Arrange
      let standards = RootedStandards(rules: [NoNew], root: ".")

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "fix wrote nothing: the check could not read or parse these files:\n"
        <> get_current_directory()
        <> "/fixtures/bad.gleam:1:1: could not parse",
      )
      |> or_fail_with(
        "Expected the check of this folder, which stops at its broken fixtures",
      )
    }),
    it("refuses a file with changes that are not committed", fn() {
      // Arrange
      let root =
        create_fix_package(name: "uncommitted", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)
      save_file(
        root <> "/src/shop.gleam",
        "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
      )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: these files have changes that are not committed: src/shop.gleam. Commit them, or add --allow-uncommitted",
      )
      |> or_fail_with("Expected the uncommitted file to stop the write")
    }),
    it("refuses a file that Git ignores", fn() {
      // Arrange
      let root =
        create_fix_package(name: "ignored", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #(".gitignore", "src/shop.gleam\n"),
        ])
      commit_package(root)
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "these files have changes that are not committed: src/shop.gleam",
      )
      |> or_fail_with("Expected the file that Git ignores to stop the write")
    }),
    it("refuses a package outside Git", fn() {
      // Arrange
      let root =
        create_outside_package(files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome = run_in_vm(arguments: ["fix"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: Git cannot say if the files have changes that are not committed. Add --allow-uncommitted to write anyway",
      )
      |> or_fail_with("Expected a package outside Git to stop the write")
    }),
    it("writes outside Git with --allow-uncommitted", fn() {
      // Arrange
      let root =
        create_outside_package(files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _ = run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok(
        "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
      ))
      |> or_fail_with("Expected the fix outside Git")
    }),
    it("fixes a committed package with the file that init writes", fn() {
      // Arrange
      let root =
        create_fix_package(name: "init-file", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      commit_package(root)

      // Act
      let outcome =
        run_in_vm_at(
          folder: root,
          arguments: ["fix"],
          standards: InitStandards(rules: [NoNeedlessQualification]),
        )

      // Assert
      #(outcome.exit_code, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(
        0,
        Ok(
          "import shop/price.{get_price}\n\npub fn get_total() -> Int {\n  get_price()\n}\n",
        ),
      ))
      |> or_fail_with("Expected the fix written with the file of init")
    }),
    it("holds a file that is not formatted", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unformatted", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n    price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        0,
        "No fix was made.\n\nNot fixed:\n  src/shop.gleam  the file is not formatted, so run gleam format first",
      ))
      |> or_fail_with(
        "Expected the file that is not formatted to be held, and no proof",
      )
    }),
    it("makes the first of two fixes at one place, and drops the other", fn() {
      // Arrange
      let root =
        create_fix_package(name: "overlap", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [TwiceOneUnsafe], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(outcome.exit_code, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(0, Ok("pub fn get_total() -> Int {\n  2\n}\n")))
      |> or_fail_with("Expected the first fix, and no hold")
    }),
    it("holds a file where the same two fixes meet again", fn() {
      // Arrange
      let root =
        create_fix_package(name: "overlap-again", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1111\n}\n"),
        ])
      let standards = RootedStandards(rules: [PeelOne], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        contains(
          outcome.output,
          "  src/shop.gleam  two fixes change the same place, so fix it by hand",
        ),
        read(root <> "/src/shop.gleam"),
      )
      |> should
      |> be_equal(#(True, Ok("pub fn get_total() -> Int {\n  111\n}\n")))
      |> or_fail_with("Expected one round of fixes, then the hold")
    }),
    it("fixes a package with a relative path dependency", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "relative-link",
          shop_links: "[dependencies]\nmoney = { path = \"../money\" }\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency written with no spaces", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "no-space-link",
          shop_links: "[dependencies]\nmoney = {path=\"../money\"}\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency in single quotes", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "quoted-link",
          shop_links: "[dependencies]\nmoney = { path = '../money' }\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency under a dotted key", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "dotted-link",
          shop_links: "[dependencies]\nmoney.path = \"../money\"\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency under a quoted key", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "quoted-key-link",
          shop_links: "[dependencies]\n\"money\" = { path = \"../money\" }\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency written with many spaces", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "spaced-link",
          shop_links: "[dependencies]\nmoney   =   {   path   =   \"../money\"   }\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a Git dependency that names a folder", fn() {
      // Arrange
      let root =
        create_git_linked_package(name: "git-link", files: [
          #(
            "src/shop.gleam",
            "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a Git dependency")
    }),
    it(
      "fixes a package with a path dependency whose name starts with path",
      fn() {
        // Arrange
        let root =
          create_named_link_package(name: "pathway-link", dependency: "pathway")
        let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("Fixed 1 problem in 1 file:")
        |> or_fail_with(
          "Expected the fix in the package with a path dependency",
        )
      },
    ),
    it("fixes a package with a path dependency whose name ends with path", fn() {
      // Arrange
      let root =
        create_named_link_package(name: "cashpath-link", dependency: "cashpath")
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with an absolute path dependency", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "absolute-link",
          shop_links: "[dependencies]\nmoney = { path = \""
            <> get_current_directory()
            <> "/build/test-fix/absolute-link/money\" }\n",
          money_links: "",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency for development", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "dev-link",
          shop_links: "[dev-dependencies]\nmoney = { path = \"../money\" }\n",
          money_links: "",
          files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #(
              "test/shop_test.gleam",
              "import money\n\npub fn main() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it("fixes a package with a path dependency that has its own", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "nested-link",
          shop_links: "[dependencies.money]\npath = \"../money\"\n",
          money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix in the package with a path dependency")
    }),
    it(
      "fixes a package with a dependency table in single quotes and no spaces",
      fn() {
        // Arrange
        let root =
          create_linked_package(
            name: "tight-table-link",
            shop_links: "[dependencies.money]\npath='../money'\n",
            money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
            files: [
              #(
                "src/shop.gleam",
                "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
              ),
            ],
          )
        let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

        // Assert
        outcome.output
        |> should
        |> contain_string("Fixed 1 problem in 1 file:")
        |> or_fail_with(
          "Expected the fix in the package with a path dependency",
        )
      },
    ),
    it("keeps the gleam.toml of a package with path dependencies", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "keep-toml",
          shop_links: "[dependencies]\nmoney = { path = \"../money\" }\n",
          money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let assert Ok(before) = read(root <> "/gleam.toml")
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)
      let assert Ok(after) = read(root <> "/gleam.toml")

      // Assert
      after
      |> should
      |> be_equal(before)
      |> or_fail_with("Expected the gleam.toml of the package to stay the same")
    }),
    it("keeps the manifest.toml of a package with path dependencies", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "keep-manifest",
          shop_links: "[dependencies]\nmoney = { path = \"../money\" }\n",
          money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let assert Ok(before) = read(root <> "/manifest.toml")
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let _outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)
      let assert Ok(after) = read(root <> "/manifest.toml")

      // Assert
      after
      |> should
      |> be_equal(before)
      |> or_fail_with(
        "Expected the manifest.toml of the package to stay the same",
      )
    }),
    it("names the manifest.toml of the package when it does not parse", fn() {
      // Arrange
      let root =
        create_linked_package(
          name: "broken-manifest",
          shop_links: "[dependencies]\nmoney = { path = \"../money\" }\n",
          money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
          files: [
            #(
              "src/shop.gleam",
              "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
            ),
          ],
        )
      let assert Ok(Nil) = append(root <> "/manifest.toml", "[broken\n")
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: could not parse "
          <> get_current_directory()
          <> "/"
          <> root
          <> "/manifest.toml: found \n where = must be",
      ))
      |> or_fail_with(
        "Expected the manifest.toml of the package, not a build of the copy",
      )
    }),
    it(
      "names the manifest.toml of the package when its packages are not a list",
      fn() {
        // Arrange
        let root =
          create_linked_package(
            name: "text-packages",
            shop_links: "[dependencies]\nmoney = { path = \"../money\" }\n",
            money_links: "[dependencies]\ncoin = { path = \"../coin\" }\n",
            files: [
              #(
                "src/shop.gleam",
                "import money\n\npub fn get_total() -> Int {\n  money.get_amount()\n}\n",
              ),
            ],
          )
        let assert Ok(Nil) =
          write(
            to: root <> "/manifest.toml",
            contents: "packages = \"none\"

[requirements]
money = { path = \"../money\" }
",
          )
        let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(
          2,
          "fix wrote nothing: the value of packages in "
            <> get_current_directory()
            <> "/"
            <> root
            <> "/manifest.toml is String where Array must be",
        ))
        |> or_fail_with("Expected the packages that are not a list")
      },
    ),
    it("fixes a file while a rule that reads types is on", fn() {
      // Arrange
      let root =
        create_fix_package(name: "typed", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn charge() -> Result(Int, String) {\n  Ok(price.get_price())\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [NoNeedlessQualification, NoTextError], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.output, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(
        "Fixed 1 problem in 1 file:\n  src/shop.gleam:4  Imports.NoNeedlessQualification  Import get_price\n\nIn a copy, the tool proved: the code compiles with no new warning, the formatter changes nothing more, no rule has more problems in a file, the comments are the same, and a last run finds no other fix that it can make.\nThe compiled code and the public interface are the same.\nThe tool ran no tests: the package has no test module that gleam test runs.",
        Ok(
          "import shop/price.{get_price}\n\npub fn charge() -> Result(Int, String) {\n  Ok(get_price())\n}\n",
        ),
      ))
      |> or_fail_with("Expected the fix, with the problem of the types left")
    }),
    it("holds a file with a function for the JavaScript target", fn() {
      // Arrange
      let root =
        create_fix_package(name: "js-twin", files: [
          #(
            "src/shop.gleam",
            "@target(javascript)\npub fn give_amount() -> Int {\n  1\n}\n\n@target(erlang)\npub fn give_amount() -> Int {\n  5\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        0,
        "No fix was made.\n\nNot fixed:\n  src/shop.gleam  the Erlang build leaves out some of its code, so the tool cannot prove a fix there",
      ))
      |> or_fail_with(
        "Expected the file with JavaScript code to be held, and no proof",
      )
    }),
    it("holds a file with a constant for the JavaScript target", fn() {
      // Arrange
      let root =
        create_fix_package(name: "js-constant", files: [
          #(
            "src/shop.gleam",
            "@target(javascript)\npub const amount = 1\n\n@target(erlang)\npub const amount = 5\n",
          ),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop.gleam  the Erlang build leaves out some of its code, so the tool cannot prove a fix there",
      )
      |> or_fail_with("Expected the file with a JavaScript constant to be held")
    }),
    it("holds a file with a Gleam body of an Erlang external", fn() {
      // Arrange
      let root =
        create_fix_package(name: "erlang-body", files: [
          #(
            "src/shop.gleam",
            "@external(erlang, \"erlang\", \"abs\")\npub fn give_amount(value: Int) -> Int {\n  value + 1\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop.gleam  the Erlang build leaves out some of its code, so the tool cannot prove a fix there",
      )
      |> or_fail_with("Expected the file with an unused Gleam body to be held")
    }),
    it("holds an unsafe fix in a file with JavaScript code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "js-unsafe", files: [
          #(
            "src/shop.gleam",
            "@target(javascript)\npub fn give_amount() -> Int {\n  1\n}\n\n@target(erlang)\npub fn give_amount() -> Int {\n  5\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop.gleam  the Erlang build leaves out some of its code, so the tool cannot prove a fix there",
      )
      |> or_fail_with("Expected the unsafe fix of JavaScript code to be held")
    }),
    it("fixes a file with an Erlang external that has no Gleam body", fn() {
      // Arrange
      let root =
        create_fix_package(name: "erlang-no-body", files: [
          #(
            "src/shop.gleam",
            "@external(erlang, \"erlang\", \"abs\")\npub fn give_amount(value: Int) -> Int\n\npub fn get_total() -> Int {\n  1\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix beside an external with no body")
    }),
    it("fixes a file with a Gleam body of a JavaScript external", fn() {
      // Arrange
      let root =
        create_fix_package(name: "javascript-body", files: [
          #(
            "src/shop.gleam",
            "@external(javascript, \"./shop.mjs\", \"give\")\npub fn give_amount(value: Int) -> Int {\n  value + 1\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix of a body that the Erlang build uses")
    }),
    it("fixes a file with a function for the Erlang target", fn() {
      // Arrange
      let root =
        create_fix_package(name: "erlang-twin", files: [
          #(
            "src/shop.gleam",
            "@target(erlang)\npub fn give_amount() -> Int {\n  1\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the fix of code for the Erlang target")
    }),
    it("writes nothing in a package for the JavaScript target", fn() {
      // Arrange
      let root =
        create_fix_package(name: "js-package", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "gleam.toml",
            "name = \"shop\"\nversion = \"1.0.0\"\ntarget = \"javascript\"\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the target of the package is javascript, and fix proves its fixes only on the Erlang build",
      )
      |> or_fail_with("Expected the JavaScript package to stop the run")
    }),
    it("writes an edit to the file that the edit names", fn() {
      // Arrange
      let root =
        create_fix_package(name: "other-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [PriceOneToTwo], root:)

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(price) = read(root <> "/src/shop/price.gleam")

      // Assert
      price
      |> should
      |> be_equal("pub fn get_price() -> Int {\n  2\n}\n")
      |> or_fail_with("Expected the edit in the file that it names")
    }),
    it("keeps the file of the problem when the edit names another file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "other-file-keep", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [PriceOneToTwo], root:)

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(shop) = read(root <> "/src/shop.gleam")

      // Assert
      shop
      |> should
      |> be_equal("pub fn get_total() -> Int {\n  0\n}\n")
      |> or_fail_with("Expected the file of the problem to stay the same")
    }),
    it("writes the edits of one fix to two files", fn() {
      // Arrange
      let root =
        create_fix_package(name: "two-files", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [BothOneToTwo], root:)

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(shop) = read(root <> "/src/shop.gleam")
      let assert Ok(price) = read(root <> "/src/shop/price.gleam")

      // Assert
      #(shop, price)
      |> should
      |> be_equal(#(
        "pub fn get_total() -> Int {\n  2\n}\n",
        "pub fn get_price() -> Int {\n  2\n}\n",
      ))
      |> or_fail_with("Expected the edits in both files")
    }),
    it("writes no edit of a fix whose edits overlap in another file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "two-files-overlap", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [BothOverlap], root:)

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(shop) = read(root <> "/src/shop.gleam")

      // Assert
      shop
      |> should
      |> be_equal("pub fn get_total() -> Int {\n  1\n}\n")
      |> or_fail_with("Expected no edit of the fix in the file of the problem")
    }),
    it("holds the file of a fix whose edits overlap in another file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "two-files-held", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [BothOverlap], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop.gleam  two fixes change the same place, so fix it by hand",
      )
      |> or_fail_with("Expected the fix with overlapping edits to be held")
    }),
    it(
      "writes nothing when an edit names a module that the package does not have",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "missing-file", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
            #("README.md", "1"),
          ])
        let standards = RootedStandards(rules: [MissingFile], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: a fix of Fix.MissingFile names src/shop/missing.gleam, which is not a file of the package",
        )
        |> or_fail_with("Expected the path of the edit to stop the run")
      },
    ),
    it("writes nothing when an edit names a path outside the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "outside-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("README.md", "1"),
        ])
      let standards = RootedStandards(rules: [OutsideFile], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: a fix of Fix.OutsideFile names src/../../outside.gleam, which is not a file of the package",
      )
      |> or_fail_with("Expected the path of the edit to stop the run")
    }),
    it(
      "writes nothing when an edit names an absolute path, the build or the Git folder",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "refused-paths", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
            #("README.md", "1\n"),
          ])
        let absolute = get_current_directory() <> "/" <> root <> "/README.md"
        let paths = [absolute, "build/README.md", ".git/HEAD", "./README.md"]

        // Act
        let outputs = map(paths, run_edit_path(root, _))

        // Assert
        #(outputs, read(root <> "/README.md"))
        |> should
        |> be_equal(#(map(paths, format_refused_path), Ok("1\n")))
        |> or_fail_with("Expected each path to stop the run, and no write")
      },
    ),
    it(
      "writes nothing when an edit names a folder or a path through a file",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "refused-kinds", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
            #("README.md", "1\n"),
          ])
        let paths = ["src", "README.md/inner.md"]

        // Act
        let outputs = map(paths, run_edit_path(root, _))

        // Assert
        #(outputs, read(root <> "/README.md"))
        |> should
        |> be_equal(#(map(paths, format_refused_path), Ok("1\n")))
        |> or_fail_with("Expected each path to stop the run, and no write")
      },
    ),
    it("names the folder that it cannot look in on the path of an edit", fn() {
      // Arrange
      let root =
        create_fix_package(name: "refused-locked", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("docs/a.md", "1\n"),
        ])
      let assert Ok(Nil) = set_permissions_octal(root <> "/docs", 0o000)

      // Act
      let output = run_edit_path(root, "docs/a.md")
      let assert Ok(Nil) = set_permissions_octal(root <> "/docs", 0o755)

      // Assert
      output
      |> should
      |> contain_string(
        get_current_directory()
        <> "/"
        <> root
        <> "/docs: could not read: Permission denied",
      )
      |> or_fail_with(
        "Expected the closed folder and the cause, not a refused path",
      )
    }),
    it(
      "names a folder that the check skips and that it cannot look in on the path of an edit",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "refused-skipped", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
            #("deps/a.md", "1\n"),
          ])
        let assert Ok(Nil) = set_permissions_octal(root <> "/deps", 0o000)

        // Act
        let output = run_edit_path(root, "deps/a.md")
        let assert Ok(Nil) = set_permissions_octal(root <> "/deps", 0o755)

        // Assert
        output
        |> should
        |> be_equal(
          "fix wrote nothing: could not read "
          <> get_current_directory()
          <> "/"
          <> root
          <> "/deps/a.md: Permission denied",
        )
        |> or_fail_with("Expected the path and the cause, not a refused path")
      },
    ),
    it("holds a fix when a file that it edits is not formatted", fn() {
      // Arrange
      let root =
        create_fix_package(name: "other-unformatted", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int { 1 }\n"),
        ])
      let standards = RootedStandards(rules: [PriceOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop/price.gleam  the file is not formatted, so run gleam format first",
      )
      |> or_fail_with("Expected the file that is not formatted to be held")
    }),
    it("holds a fix when a file that it edits has JavaScript code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "other-javascript", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #(
            "src/shop/price.gleam",
            "@target(javascript)\npub fn get_price() -> Int {\n  1\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [PriceOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "  src/shop/price.gleam  the Erlang build leaves out some of its code, so the tool cannot prove a fix there",
      )
      |> or_fail_with("Expected the file with JavaScript code to be held")
    }),
    it(
      "writes nothing when a fix changes a comment of a file that it edits",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "other-comment", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #(
              "src/shop/price.gleam",
              "// Costs 1.\npub fn get_price() -> Int {\n  0\n}\n",
            ),
          ])
        let standards = RootedStandards(rules: [PriceOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: the fixes change the comments of src/shop/price.gleam",
        )
        |> or_fail_with("Expected the changed comment to stop the write")
      },
    ),
    it(
      "refuses a fix that edits a file with changes that are not committed",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "other-uncommitted", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
            #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  0\n}\n"),
          ])
        commit_package(root)
        save_file(
          root <> "/src/shop/price.gleam",
          "pub fn get_price() -> Int {\n  1\n}\n",
        )
        let standards = RootedStandards(rules: [PriceOneToTwo], root:)

        // Act
        let outcome = run_in_vm(arguments: ["fix", "--unsafe"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: these files have changes that are not committed: src/shop/price.gleam. Commit them, or add --allow-uncommitted",
        )
        |> or_fail_with(
          "Expected the uncommitted file of the edit to stop the run",
        )
      },
    ),
    it("writes nothing when a file changes after the copy", fn() {
      // Arrange
      let root =
        create_fix_package(name: "touched", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [TouchedOneToTwo(package: "touched")], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: these files changed after the tool copied them: src/shop.gleam. Run fix again",
      )
      |> or_fail_with("Expected the change after the copy to stop the write")
    }),
    it("keeps a change that was made after the copy", fn() {
      // Arrange
      let root =
        create_fix_package(name: "touched-kept", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(
          rules: [TouchedOneToTwo(package: "touched-kept")],
          root:,
        )

      // Act
      let _outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(shop) = read(root <> "/src/shop.gleam")

      // Assert
      shop
      |> should
      |> be_equal("pub fn get_total() -> Int {\n  7\n}\n")
      |> or_fail_with("Expected the change after the copy to stay")
    }),
    it(
      "refuses a file that is not committed before it builds the package",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "early-git", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1 + \"\"\n}\n"),
          ])
        commit_package(root)
        save_file(
          root <> "/src/shop.gleam",
          "pub fn get_total() -> Int {\n  1 + \"a\"\n}\n",
        )
        let standards = RootedStandards(rules: [OneToTwo], root:)

        // Act
        let outcome = run_in_vm(arguments: ["fix"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: these files have changes that are not committed: src/shop.gleam. Commit them, or add --allow-uncommitted",
        )
        |> or_fail_with("Expected the uncommitted file to stop the run first")
      },
    ),
    it("makes one fix when the fixes of two files change the same file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "shared-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  0\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [PriceOneToTwo, UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with("Expected the second fix of the file to wait")
    }),
    it("says that the package does not build before any fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "broken", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1 + \"\"\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "fix wrote nothing: the package does not build before any fix:",
      )
      |> or_fail_with("Expected the broken package to stop the run")
    }),
    it("writes nothing when the fixes break the build", fn() {
      // Arrange
      let root =
        create_fix_package(name: "breaks", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToUnknown], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "fix wrote nothing: the package does not build after the fixes:",
      )
      |> or_fail_with("Expected the broken build to stop the write")
    }),
    it("writes nothing when the fixes add a warning", fn() {
      // Arrange
      let root =
        create_fix_package(name: "warns", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToUnused], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes add warnings: 0 before, 1 after",
      )
      |> or_fail_with("Expected the new warning to stop the write")
    }),
    it("writes nothing when a safe fix changes the compiled code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "code", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes change the compiled code of shop",
      )
      |> or_fail_with("Expected the new code to stop the write")
    }),
    it(
      "writes nothing when a safe fix changes a label of a public function",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "label", files: [
            #(
              "src/shop.gleam",
              "pub fn get_total(rate rate: Int) -> Int {\n  rate * 2\n}\n",
            ),
          ])
        let standards = RootedStandards(rules: [RateToFactor], root:)

        // Act
        let outcome =
          run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

        // Assert
        outcome.output
        |> should
        |> be_equal("fix wrote nothing: the fixes change the public interface")
        |> or_fail_with("Expected the new label to stop the write")
      },
    ),
    it("writes nothing when the tests fail after the fixes", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok("pub fn get_total() -> Int {\n  1\n}\n"))
      |> or_fail_with("Expected the source that the tests need")
    }),
    it("says that the tests fail, with the end of their output", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"the total grew\"\n  }\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        starts_with(
          outcome.output,
          "fix wrote nothing: the tests fail with these fixes:\n  src/shop.gleam:2  Fix.UnsafeOneToTwo  ",
        ),
        contains(
          outcome.output,
          "\n    The tests pass without these fixes and fail with them, and the files of these fixes are as they were.",
        ),
        contains(
          outcome.output,
          "\n    The output of gleam test with the fixes:\n",
        ),
        contains(outcome.output, "the total grew"),
        contains(outcome.output, "fault of its rule, not of your code"),
        outcome.exit_code,
      )
      |> should
      |> be_equal(#(True, True, True, True, False, 2))
      |> or_fail_with(
        "Expected the fixes, both causes, the output of the test, and no blame",
      )
    }),
    it("stops at the first try when the tests fail without any fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail-always", files: [
          #("src/shop/a.gleam", "pub fn get_a() -> Int {\n  1\n}\n"),
          #("src/shop/b.gleam", "pub fn get_b() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "pub fn main() -> Nil {\n  panic as \"the shop is closed\"\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        outcome.exit_code,
        starts_with(
          outcome.output,
          "fix wrote nothing: the tests fail with these fixes:\n  src/shop/a.gleam:2  Fix.UnsafeOneToTwo  ",
        ),
        contains(outcome.output, "\n  src/shop/b.gleam:2  Fix.UnsafeOneToTwo  "),
        contains(
          outcome.output,
          "\n    The tests fail without the fixes too, so the tool cannot prove a fix with them. Make the tests pass, then run fix again.\n    The output of gleam test without the fixes:\n",
        ),
        contains(outcome.output, "the shop is closed"),
        contains(outcome.output, "sets"),
        contains(outcome.output, "group"),
        read(root <> "/src/shop/a.gleam"),
      )
      |> should
      |> be_equal(#(
        2,
        True,
        True,
        True,
        True,
        False,
        False,
        Ok("pub fn get_a() -> Int {\n  1\n}\n"),
      ))
      |> or_fail_with(
        "Expected one try, both fixes, the failure without fixes, and no write",
      )
    }),
    it("prints the output of the tests with no terminal codes", fn() {
      // Arrange
      let root =
        create_fix_package(name: "tests-fail-colors", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #(
            "test/shop_test.gleam",
            "import shop.{get_total}\n\npub fn main() -> Nil {\n  case get_total() < 2 {\n    True -> Nil\n    False -> panic as \"\\u{1b}[1;31mred\\u{1b}[0m then\\u{1b}[2K gone\"\n  }\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        contains(outcome.output, "red then gone"),
        contains(outcome.output, "\u{1b}"),
      )
      |> should
      |> be_equal(#(True, False))
      |> or_fail_with("Expected the message of the test with no escape codes")
    }),
    it("says that it ran no tests when the package has no test module", fn() {
      // Arrange
      let root =
        create_fix_package(name: "no-tests", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "The tool ran no tests: the package has no test module that gleam test runs.",
      )
      |> or_fail_with("Expected the note that no test ran")
    }),
    it("makes an unsafe fix with --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unsafe", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      read(root <> "/src/shop.gleam")
      |> should
      |> be_equal(Ok("pub fn get_total() -> Int {\n  2\n}\n"))
      |> or_fail_with("Expected the unsafe fix")
    }),
    it("says that an unsafe fix can change the code", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unsafe-output", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "Some fixes are unsafe, so the compiled code and the public interface can be different.",
      )
      |> or_fail_with("Expected the warning about unsafe fixes")
    }),
    it("leaves an unsafe fix without --unsafe", fn() {
      // Arrange
      let root =
        create_fix_package(name: "safe-only", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal("No fix to make.")
      |> or_fail_with("Expected no safe fix")
    }),
    it("makes only the fixes of the rule of --rule", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule", files: [
          #(
            "src/shop.gleam",
            "import shop/price\n\npub fn get_total() -> Int {\n  price.get_price()\n}\n",
          ),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [OneToTwo, NoNeedlessQualification], root:)

      // Act
      let _ =
        run_in_vm(
          arguments: [
            "fix", "--rule=Imports.NoNeedlessQualification",
            "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      read(root <> "/src/shop/price.gleam")
      |> should
      |> be_equal(Ok("pub fn get_price() -> Int {\n  1\n}\n"))
      |> or_fail_with("Expected no fix of the other rule")
    }),
    it("refuses --rule with a name that no rule has", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule-unknown", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--rule=Fix.Nope", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "fix --rule names an unknown rule: Fix.Nope. The rules of the standards are ",
        ),
        contains(outcome.output, "Fix.OneToTwo"),
        read(root <> "/src/shop.gleam"),
      )
      |> should
      |> be_equal(#(2, True, True, Ok("pub fn get_total() -> Int {\n  1\n}\n")))
      |> or_fail_with("Expected the unknown name refused, with the rules")
    }),
    it("refuses --rule with the name of a rule in other capitals", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule-capitals", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--rule=fix.onetotwo", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "fix --rule names an unknown rule: fix.onetotwo. The standards have Fix.OneToTwo, and a rule name tells capitals apart",
        ),
        read(root <> "/src/shop.gleam"),
      )
      |> should
      |> be_equal(#(2, True, Ok("pub fn get_total() -> Int {\n  1\n}\n")))
      |> or_fail_with("Expected the name in other capitals refused")
    }),
    it("refuses --rule with a rule that is off", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule-off", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(
          rules: [OneToTwo, NoModulePrefixOff(include: [], exclude: [])],
          root:,
        )

      // Act
      let outcome =
        run_in_vm(
          arguments: [
            "fix", "--rule=Naming.NoModulePrefix", "--allow-uncommitted",
          ],
          standards:,
        )

      // Assert
      #(
        outcome.exit_code,
        contains(
          outcome.output,
          "fix --rule names Naming.NoModulePrefix, which is off in the standards: turn it on with set_severity to fix its problems",
        ),
      )
      |> should
      |> be_equal(#(2, True))
      |> or_fail_with("Expected the rule that is off refused")
    }),
    it("stops --rule when no problem of its rule has a fix", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rule-no-fix", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
        ])
      let standards =
        RootedStandards(rules: [OneToTwo, LineRule(line: 1)], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--rule=Test.Line", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(outcome.exit_code, outcome.output, read(root <> "/src/shop.gleam"))
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: Test.Line found 2 problems, and none has a fix. Fix them by hand",
        Ok("pub fn get_total() -> Int {\n  1\n}\n"),
      ))
      |> or_fail_with("Expected the rule with no fix named, and no write")
    }),
    it(
      "says there is no fix to make when the rule of --rule finds nothing",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "rule-nothing", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  3\n}\n"),
          ])
        let standards = RootedStandards(rules: [OneToTwo], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--rule=Fix.OneToTwo", "--allow-uncommitted"],
            standards:,
          )

        // Assert
        #(outcome.exit_code, outcome.output)
        |> should
        |> be_equal(#(0, "No fix to make."))
        |> or_fail_with("Expected no fix to make, with exit code 0")
      },
    ),
    it("writes nothing when a fix keeps its problem", fn() {
      // Arrange
      let root =
        create_fix_package(name: "kept", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToOne], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: a fix of Fix.OneToOne in src/shop.gleam did not remove its problem",
      )
      |> or_fail_with("Expected the kept problem to stop the write")
    }),
    it("writes nothing when a fix gives another rule a problem", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rose", files: [
          #("src/shop.gleam", "pub fn get_old() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OldToNew, NoNew], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: after the fixes, src/shop.gleam has more problems of Fix.NoNew",
      )
      |> or_fail_with("Expected the new problem to stop the write")
    }),
    it("writes nothing when a fix removes a comment", fn() {
      // Arrange
      let root =
        create_fix_package(name: "comment", files: [
          #("src/shop.gleam", "// note\npub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [NoNote], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the fixes change the comments of src/shop.gleam",
      )
      |> or_fail_with("Expected the lost comment to stop the write")
    }),
    it("stops after 20 rounds that each find a fix, and names the rule", fn() {
      // Arrange
      let root =
        create_fix_package(name: "rounds", files: [
          #(
            "src/shop.gleam",
            "pub fn get_ones() -> List(Int) {\n  [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]\n}\n",
          ),
        ])
      let standards = RootedStandards(rules: [FirstOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--allow-uncommitted"], standards:)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: after 20 rounds, a run still finds a fix. The last two rounds made fixes of Fix.FirstOneToTwo",
      )
      |> or_fail_with(
        "Expected the rounds to stop, with the rule of the last rounds",
      )
    }),
    it("writes nothing when it cannot copy the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "locked", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("notes.txt", "locked"),
        ])
      set_no_permissions(root <> "/notes.txt")
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      set_full_permissions(root <> "/notes.txt")

      // Assert
      outcome.output
      |> should
      |> contain_string("fix wrote nothing: could not copy")
      |> or_fail_with("Expected the locked folder to stop the copy")
    }),
    it("says that it could not write a file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "read-only", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let assert Ok(Nil) = set_permissions_octal(root <> "/src", 0o555)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      set_full_permissions(root <> "/src")

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not write "
        <> get_current_directory()
        <> "/"
        <> root
        <> "/src/shop.gleam.fix: Permission denied",
      )
      |> or_fail_with(
        "Expected the read-only folder to stop the write, with its file and cause",
      )
    }),
    it("names the cause when it cannot see the downloaded packages", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-build", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let assert Ok(Nil) = create_directory_all(root <> "/build/packages")
      let assert Ok(Nil) = set_permissions_octal(root <> "/build", 0o600)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      set_full_permissions(root <> "/build")

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not read "
        <> get_current_directory()
        <> "/"
        <> root
        <> "/build/packages: Permission denied",
      )
      |> or_fail_with("Expected the closed build folder to stop the copy")
    }),
    it("names the cause when it cannot copy a file", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("notes.bin", "closed"),
        ])
      let assert Ok(Nil) = set_permissions_octal(root <> "/notes.bin", 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(root <> "/notes.bin", 0o644)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not copy "
        <> get_current_directory()
        <> "/"
        <> root
        <> "/notes.bin: Permission denied",
      )
      |> or_fail_with(
        "Expected the closed file to stop the copy with its cause",
      )
    }),
    it(
      "stops with the failure of its check when it cannot list the package",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "unlisted-root", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          ])
        let assert Ok(Nil) = set_permissions_octal(root, 0o300)
        let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )
        let assert Ok(Nil) = set_permissions_octal(root, 0o755)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: the check could not read or parse these files:\n"
          <> get_current_directory()
          <> "/"
          <> root
          <> ": could not read: Permission denied",
        )
        |> or_fail_with("Expected the failure of the check, not No fix to make")
      },
    ),
    it("gives exit code 2 when its check cannot list the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "unlisted-root-exit", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let assert Ok(Nil) = set_permissions_octal(root, 0o300)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(root, 0o755)

      // Assert
      outcome.exit_code
      |> should
      |> be_equal(2)
      |> or_fail_with("Expected the exit code of a check that could not read")
    }),
    it(
      "stops with the failure of its check when one file of src is closed",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "one-closed-source", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #("src/tax.gleam", "pub fn get_tax() -> Int {\n  1\n}\n"),
          ])
        let closed = root <> "/src/tax.gleam"
        let assert Ok(Nil) = set_permissions_octal(closed, 0o000)
        let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
          )
        let assert Ok(Nil) = set_permissions_octal(closed, 0o644)

        // Assert
        outcome.output
        |> should
        |> be_equal(
          "fix wrote nothing: the check could not read or parse these files:\n"
          <> get_current_directory()
          <> "/"
          <> closed
          <> ": could not read: Permission denied",
        )
        |> or_fail_with("Expected the closed file, and no fix of the others")
      },
    ),
    it("names the cause when it cannot make the folder of the copy", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-temporary", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let temporary = get_current_directory() <> "/" <> root <> "/build/tmp"
      let assert Ok(Nil) = create_directory_all(temporary)
      let assert Ok(Nil) = set_permissions_octal(temporary, 0o555)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary)],
        )
      let assert Ok(Nil) = set_permissions_octal(temporary, 0o755)

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal("fix wrote nothing: could not copy <copy>: Permission denied")
      |> or_fail_with("Expected the closed folder for copies to stop the fix")
    }),
    it("names the cause when it cannot copy the downloaded packages", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-download", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let packages = root <> "/build/packages"
      let assert Ok(Nil) = create_directory_all(packages)
      save_file(packages <> "/packages.toml", "[packages]\n")
      let assert Ok(Nil) =
        set_permissions_octal(packages <> "/packages.toml", 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) =
        set_permissions_octal(packages <> "/packages.toml", 0o644)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not copy "
        <> get_current_directory()
        <> "/"
        <> packages
        <> "/packages.toml: Permission denied",
      )
      |> or_fail_with("Expected the closed download to stop the copy")
    }),
    it("names the cause when it cannot copy a file in a folder", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-nested-file", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("priv/data/notes.bin", "closed"),
        ])
      let notes = root <> "/priv/data/notes.bin"
      let assert Ok(Nil) = set_permissions_octal(notes, 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(notes, 0o644)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not copy "
        <> get_current_directory()
        <> "/"
        <> notes
        <> ": Permission denied",
      )
      |> or_fail_with("Expected the closed file in a folder to stop the copy")
    }),
    it("names a closed file directly in a folder of the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-depth-one", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("priv/notes.bin", "closed"),
        ])
      let closed = root <> "/priv/notes.bin"
      let assert Ok(Nil) = set_permissions_octal(closed, 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(closed, 0o755)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not copy "
        <> get_current_directory()
        <> "/"
        <> closed
        <> ": Permission denied",
      )
      |> or_fail_with("Expected the closed file at depth 1 to stop the copy")
    }),
    it("names a closed file three folders down", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-depth-three", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("priv/a/b/c/notes.bin", "closed"),
        ])
      let closed = root <> "/priv/a/b/c/notes.bin"
      let assert Ok(Nil) = set_permissions_octal(closed, 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(closed, 0o755)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: could not copy "
        <> get_current_directory()
        <> "/"
        <> closed
        <> ": Permission denied",
      )
      |> or_fail_with("Expected the closed file at depth 3 to stop the copy")
    }),
    it("stops at a closed folder inside a folder of the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "closed-inner-folder", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("priv/open/locked/notes.bin", "closed"),
        ])
      let closed = root <> "/priv/open/locked"
      let assert Ok(Nil) = set_permissions_octal(closed, 0o000)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )
      let assert Ok(Nil) = set_permissions_octal(closed, 0o755)

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the check could not read or parse these files:\n"
        <> get_current_directory()
        <> "/"
        <> closed
        <> ": could not read: Permission denied",
      )
      |> or_fail_with("Expected the closed folder to stop the copy")
    }),
    it("stops at a broken link inside a folder of the package", fn() {
      // Arrange
      let root =
        create_fix_package(name: "broken-link", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("priv/notes.txt", "kept"),
        ])
      let link = root <> "/priv/gone.txt"
      let assert Ok(Nil) = create_symlink(to: "no-such-file.txt", from: link)
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the check could not read or parse these files:\n"
        <> get_current_directory()
        <> "/"
        <> link
        <> ": could not read: No such file or directory",
      )
      |> or_fail_with("Expected the broken link to stop the fix")
    }),
    it("fixes a package with an empty folder", fn() {
      // Arrange
      let root =
        create_fix_package(name: "empty-folder", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let assert Ok(Nil) = create_directory_all(root <> "/priv/empty")
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> contain_string("Fixed 1 problem in 1 file:")
      |> or_fail_with(
        "Expected the empty folder to copy, and the fix to be made",
      )
    }),
    it("refuses a target that is not a text", fn() {
      // Arrange
      let root =
        create_fix_package(name: "number-target", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      save_file(
        root <> "/gleam.toml",
        "name = \"shop\"\nversion = \"1.0.0\"\ntarget = 1\n",
      )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: the value of target in "
        <> get_current_directory()
        <> "/"
        <> root
        <> "/gleam.toml is Int where String must be",
      )
      |> or_fail_with("Expected a number as the target to stop the run")
    }),
    it("refuses a package with no name", fn() {
      // Arrange
      let root =
        create_fix_package(name: "no-name", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      save_file(root <> "/gleam.toml", "version = \"1.0.0\"\n")
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      outcome.output
      |> should
      |> be_equal(
        "fix wrote nothing: "
        <> get_current_directory()
        <> "/"
        <> root
        <> "/gleam.toml has no value at name",
      )
      |> or_fail_with("Expected a package with no name to stop the run")
    }),
    it("names the file when the export writes nothing", fn() {
      // Arrange
      let root =
        create_fix_package(name: "silent-export", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let environment =
        save_failing_program(
          "build/test-fix/silent-export-bin",
          program: "gleam",
          failing: "export package-interface",
          exit_code: 0,
          output: "",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: could not read <copy>/build/fix_interface_before.json: No such file or directory",
      )
      |> or_fail_with("Expected the missing export file to stop the run")
    }),
    it("names the file whose text the edits of a fix do not fit", fn() {
      // Arrange
      let root =
        create_fix_package(name: "edits-unfit", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("src/shop/price.gleam", "pub fn get_price() -> Int {\n  1\n}\n"),
          #("README.md", ""),
        ])
      let standards =
        RootedStandards(rules: [EditPathRule(path: "README.md")], root:)

      // Act
      let outcome =
        run_in_vm(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
        )

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: the edits of the fixes do not fit the text of README.md: correct the fix of the rule",
      ))
      |> or_fail_with(
        "Expected the file that the edits do not fit, not a crash",
      )
    }),
    it(
      "names the words of format --check that end with 1 for no unformatted file",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "check-other-one", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          ])
        let environment =
          save_failing_program(
            "build/test-fix/check-other-one-bin",
            program: "gleam",
            failing: "format --check",
            exit_code: 1,
            output: "the formatter stopped",
          )
        let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
            environment:,
          )

        // Assert
        mask_copy_folder(outcome.output)
        |> should
        |> be_equal(
          "fix wrote nothing: gleam format --check src/shop.gleam in <copy> ended with the exit code 1: the formatter stopped",
        )
        |> or_fail_with(
          "Expected the words of the formatter, not a file that is formatted",
        )
      },
    ),
    it("names the cause when it cannot look for the test module", fn() {
      // Arrange
      let root =
        create_fix_package(name: "test-module-loop", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("test/shop_test.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
        ])
      let environment =
        save_acting_program(
          "build/test-fix/test-module-loop-bin",
          program: "gleam",
          acting: "build",
          script: "if [ -e \"$here/seen\" ]; then rm -rf test && ln -s test test; else : > \"$here/seen\"; fi",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: could not read <copy>/test/shop_test.gleam: Too many levels of symbolic links",
      )
      |> or_fail_with("Expected the cause, not a package with no tests")
    }),
    it("names the cause when it cannot clear the build of the copy", fn() {
      // Arrange
      let root =
        create_fix_package(name: "build-loop", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("test/shop_test.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
        ])
      let environment =
        save_acting_program(
          "build/test-fix/build-loop-bin",
          program: "gleam",
          acting: "export",
          script: "if [ ! -e \"$here/seen\" ]; then : > \"$here/seen\"; rm -rf build/dev/erlang && ln -s erlang build/dev/erlang; fi",
        )
      let standards = RootedStandards(rules: [OneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: could not write <copy>/build/dev/erlang/shop: Too many levels of symbolic links",
      )
      |> or_fail_with("Expected the cause, not a build that is clear")
    }),
    it("writes nothing when a file of the package is gone during the run", fn() {
      // Arrange
      let root =
        create_fix_package(name: "file-gone", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("test/shop_test.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
        ])
      let full = get_current_directory() <> "/" <> root
      let environment =
        save_acting_program(
          "build/test-fix/file-gone-bin",
          program: "gleam",
          acting: "test",
          script: "rm " <> full <> "/src/shop.gleam",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: these files changed after the tool copied them: src/shop.gleam. Run fix again",
      )
      |> or_fail_with("Expected the gone file to count as changed")
    }),
    it("names the files that it cannot remove after a write fails", fn() {
      // Arrange
      let root =
        create_fix_package(name: "beside-left", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
          #("test/shop_test.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
        ])
      let full = get_current_directory() <> "/" <> root
      let environment =
        save_acting_program(
          "build/test-fix/beside-left-bin",
          program: "gleam",
          acting: "test",
          script: "mkdir -p "
            <> full
            <> "/src/shop.gleam.fix/inner/deep && chmod 555 "
            <> full
            <> "/src/shop.gleam.fix/inner",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )
      let assert Ok(Nil) =
        set_permissions_octal(full <> "/src/shop.gleam.fix/inner", 0o755)

      // Assert
      #(outcome.exit_code, outcome.output)
      |> should
      |> be_equal(#(
        2,
        "fix wrote nothing: could not write "
          <> full
          <> "/src/shop.gleam.fix: Is a directory\nand could not write "
          <> full
          <> "/src/shop.gleam.fix: File exists: delete these files",
      ))
      |> or_fail_with("Expected both causes and the files that are left")
    }),
    it(
      "names the cause when it cannot read a file of the package after the run",
      fn() {
        // Arrange
        let root =
          create_fix_package(name: "file-locked", files: [
            #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
            #("test/shop_test.gleam", "pub fn main() -> Nil {\n  Nil\n}\n"),
          ])
        let full = get_current_directory() <> "/" <> root
        let environment =
          save_acting_program(
            "build/test-fix/file-locked-bin",
            program: "gleam",
            acting: "test",
            script: "chmod 000 " <> full <> "/src/shop.gleam",
          )
        let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["fix", "--unsafe", "--allow-uncommitted"],
            standards:,
            environment:,
          )
        let assert Ok(Nil) =
          set_permissions_octal(full <> "/src/shop.gleam", 0o644)

        // Assert
        mask_copy_folder(outcome.output)
        |> should
        |> be_equal(mask_copy_folder(
          "fix wrote nothing: could not read "
          <> full
          <> "/src/shop.gleam: Permission denied",
        ))
        |> or_fail_with("Expected the cause, not a file that did not change")
      },
    ),
    it("stops when the check of the format fails", fn() {
      // Arrange
      let root =
        create_fix_package(name: "broken-check", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let environment =
        save_failing_program(
          "build/test-fix/broken-check-bin",
          program: "gleam",
          failing: "format --check",
          exit_code: 2,
          output: "the formatter broke",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: gleam format --check src/shop.gleam in <copy> ended with the exit code 2: the formatter broke",
      )
      |> or_fail_with("Expected the failed check to stop the run")
    }),
    it("stops when the format after the fixes fails", fn() {
      // Arrange
      let root =
        create_fix_package(name: "broken-format", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let environment =
        save_failing_program(
          "build/test-fix/broken-format-bin",
          program: "gleam",
          failing: "format src",
          exit_code: 1,
          output: "the formatter broke",
        )
      let standards = RootedStandards(rules: [UnsafeOneToTwo], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--unsafe", "--allow-uncommitted"],
          standards:,
          environment:,
        )

      // Assert
      mask_copy_folder(outcome.output)
      |> should
      |> be_equal(
        "fix wrote nothing: gleam format src/shop.gleam in <copy> ended with the exit code 1: the formatter broke",
      )
      |> or_fail_with("Expected the failed format to stop the run")
    }),
    it("refuses --unsafe without the word fix", fn() {
      // Arrange
      let standards = RulesStandards(rules: [NoNew])

      // Act
      let outcome = run_in_vm(arguments: ["--unsafe"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--unsafe, --show, --allow-uncommitted, --rule, --choose and --recorded go only with the word fix",
      )
      |> or_fail_with("Expected --unsafe alone to be refused")
    }),
    it("refuses --rule with no equals sign", fn() {
      // Arrange
      let standards = RulesStandards(rules: [NoNew])

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--rule", "Modules.PartOrder"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--rule needs a rule name after =, such as --rule=Modules.PartOrder",
      )
      |> or_fail_with("Expected --rule with a space to be refused")
    }),
    it("refuses --rule with an empty name", fn() {
      // Arrange
      let standards = RulesStandards(rules: [NoNew])

      // Act
      let outcome = run_in_vm(arguments: ["fix", "--rule="], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string(
        "--rule needs a rule name after =, such as --rule=Modules.PartOrder",
      )
      |> or_fail_with("Expected an empty rule name to be refused")
    }),
    it("refuses --only with the word fix", fn() {
      // Arrange
      let standards = RulesStandards(rules: [NoNew])

      // Act
      let outcome =
        run_in_vm(arguments: ["fix", "--only=Modules.PartOrder"], standards:)

      // Assert
      outcome.output
      |> should
      |> contain_string("fix takes --rule=<name> in place of --only")
      |> or_fail_with("Expected --only to be refused with fix")
    }),
  ])
}

fn run_edit_path(root: String, path: String) -> String {
  run_in_vm(
    arguments: ["fix", "--unsafe", "--allow-uncommitted"],
    standards: RootedStandards(rules: [EditPathRule(path)], root:),
  ).output
}

fn format_refused_path(path: String) -> String {
  "fix wrote nothing: a fix of Fix.EditPath names "
  <> path
  <> ", which is not a file of the package"
}
