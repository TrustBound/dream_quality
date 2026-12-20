//// The copy of a package that `fix` makes goes away: when the run ends,
//// when the system stops it with TERM, and at the start of a later run
//// when an earlier run could not remove its own. Each test gives the run
//// its own folder for temporary files.

import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{
  NoNeedlessQualification, OneToUnknown, RootedStandards, run_in_vm_with,
}
import fixtures/packages.{
  create_directory_if_missing, create_empty_directory, get_current_directory,
  save_file,
}
import fixtures/projects.{create_fix_package}
import gleam/list.{each, filter, sort}
import gleam/result.{map}
import gleam/string.{compare, starts_with, trim}
import simplifile.{create_symlink, delete, read, read_directory}

const price_source = "pub fn get_price() -> Int {\n  0\n}\n"

const qualified_source =
  "import shop/price\n\npub fn get_a() -> Int {\n  price.get_price()\n}\n"

pub fn tests() -> TestSuite {
  describe("fix and its copy", [
    it("removes its copy when the fixes pass", fn() {
      // Arrange
      let temporary_folder = create_temporary_folder("copies-pass")
      let root =
        create_fix_package(name: "copies-pass", files: [
          #("src/shop/price.gleam", price_source),
          #("src/shop/a.gleam", qualified_source),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary_folder)],
        )

      // Assert
      #(outcome.exit_code, read_directory(temporary_folder))
      |> should
      |> be_equal(#(0, Ok([])))
      |> or_fail_with("Expected the fix, and no copy left")
    }),
    it("removes its copy when the fixes break the build", fn() {
      // Arrange
      let temporary_folder = create_temporary_folder("copies-break")
      let root =
        create_fix_package(name: "copies-break", files: [
          #("src/shop.gleam", "pub fn get_total() -> Int {\n  1\n}\n"),
        ])
      let standards = RootedStandards(rules: [OneToUnknown], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary_folder)],
        )

      // Assert
      #(outcome.exit_code, read_directory(temporary_folder))
      |> should
      |> be_equal(#(2, Ok([])))
      |> or_fail_with("Expected no write, and no copy left")
    }),
    it("removes only the copies whose program no longer runs", fn() {
      // Arrange
      let temporary_folder = create_temporary_folder("copies-stale")
      let gone = get_gone_process()
      let running = get_running_process()
      each(
        [
          "/dream_quality_fix_" <> gone <> "_7/src",
          "/dream_quality_fix_" <> running <> "_7",
          "/dream_quality_fix_" <> gone <> "_x",
          "/dream_quality_fix_" <> gone,
          "/kept",
        ],
        create_temporary_child(temporary_folder, _),
      )
      save_file(
        temporary_folder <> "/dream_quality_fix_" <> gone <> "_7/src/a.gleam",
        "",
      )
      save_file(
        temporary_folder <> "/dream_quality_fix_" <> running <> "_7/a.gleam",
        "",
      )
      save_file(
        temporary_folder <> "/dream_quality_fix_" <> gone <> "_x/a.gleam",
        "",
      )
      save_file(temporary_folder <> "/dream_quality_fix_" <> gone <> "_9", "")
      save_file(
        temporary_folder <> "/dream_quality_fix_" <> gone <> "/a.gleam",
        "",
      )
      save_file(temporary_folder <> "/kept/a.gleam", "kept")
      let assert Ok(Nil) =
        create_symlink(
          to: temporary_folder <> "/kept",
          from: temporary_folder <> "/dream_quality_fix_" <> gone <> "_8",
        )
      let root =
        create_fix_package(name: "copies-stale", files: [
          #("src/shop/price.gleam", price_source),
          #("src/shop/a.gleam", qualified_source),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary_folder)],
        )

      // Assert
      #(
        outcome.exit_code,
        read_directory(temporary_folder) |> result_sort,
        read(temporary_folder <> "/kept/a.gleam"),
      )
      |> should
      |> be_equal(#(
        0,
        Ok(sort(
          [
            "dream_quality_fix_" <> gone,
            "dream_quality_fix_" <> gone <> "_8",
            "dream_quality_fix_" <> gone <> "_9",
            "dream_quality_fix_" <> gone <> "_x",
            "dream_quality_fix_" <> running <> "_7",
            "kept",
          ],
          compare,
        )),
        Ok("kept"),
      ))
      |> or_fail_with("Expected only the stale copy removed")
    }),
    it("removes its copy and exits with 143 when TERM stops it", fn() {
      // Arrange
      let temporary_folder = create_temporary_folder("copies-term")
      let marker = temporary_folder <> "-marker"
      let _ = delete(marker)
      let root =
        create_fix_package(name: "copies-term", files: [
          #("src/shop/price.gleam", price_source),
          #("src/shop/a.gleam", qualified_source),
          #("test/shop_test.gleam", create_waiting_test(marker)),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)
      stop_when_marked(temporary_folder:, marker:, signal: "TERM")

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary_folder)],
        )

      // Assert
      #(
        outcome.exit_code,
        read_directory(temporary_folder) |> map(filter(_, is_copy_name)),
        read(root <> "/src/shop/a.gleam"),
      )
      |> should
      |> be_equal(#(143, Ok([]), Ok(qualified_source)))
      |> or_fail_with("Expected exit 143, no copy left, and no write")
    }),
    it("removes its copy and exits with 131 when QUIT stops it", fn() {
      // Arrange
      let temporary_folder = create_temporary_folder("copies-quit")
      let marker = temporary_folder <> "-marker"
      let _ = delete(marker)
      let root =
        create_fix_package(name: "copies-quit", files: [
          #("src/shop/price.gleam", price_source),
          #("src/shop/a.gleam", qualified_source),
          #("test/shop_test.gleam", create_waiting_test(marker)),
        ])
      let standards = RootedStandards(rules: [NoNeedlessQualification], root:)
      stop_when_marked(temporary_folder:, marker:, signal: "QUIT")

      // Act
      let outcome =
        run_in_vm_with(
          arguments: ["fix", "--allow-uncommitted"],
          standards:,
          environment: [#("TMPDIR", temporary_folder)],
        )

      // Assert
      #(
        outcome.exit_code,
        read_directory(temporary_folder) |> map(filter(_, is_copy_name)),
        read(root <> "/src/shop/a.gleam"),
      )
      |> should
      |> be_equal(#(131, Ok([]), Ok(qualified_source)))
      |> or_fail_with("Expected exit 131, no copy left, and no write")
    }),
    it(
      "fixes, and leaves no copy, when the folder for temporary files is missing",
      fn() {
        // Arrange
        let temporary_folder =
          create_temporary_folder("copies-missing") <> "/missing"
        let root =
          create_fix_package(name: "copies-missing", files: [
            #("src/shop/price.gleam", price_source),
            #("src/shop/a.gleam", qualified_source),
          ])
        let standards = RootedStandards(rules: [NoNeedlessQualification], root:)

        // Act
        let outcome =
          run_in_vm_with(
            arguments: ["fix", "--allow-uncommitted"],
            standards:,
            environment: [#("TMPDIR", temporary_folder)],
          )

        // Assert
        #(
          outcome.exit_code,
          read(root <> "/src/shop/a.gleam"),
          read_directory(temporary_folder) |> map(filter(_, is_copy_name)),
        )
        |> should
        |> be_equal(#(
          0,
          Ok(
            "import shop/price.{get_price}\n\npub fn get_a() -> Int {\n  get_price()\n}\n",
          ),
          Ok([]),
        ))
        |> or_fail_with("Expected the fix, and no copy left")
      },
    ),
  ])
}

/// An empty folder for the temporary files of one run, by its absolute
/// path, as TMPDIR names one.
fn create_temporary_folder(name: String) -> String {
  let temporary_folder =
    get_current_directory() <> "/build/test-fix/" <> name <> "-temp"
  create_directory_if_missing("build/test-fix")
  create_empty_directory(temporary_folder)
  temporary_folder
}

fn create_temporary_child(temporary_folder: String, child: String) -> Nil {
  create_directory_if_missing(temporary_folder <> child)
}

fn result_sort(
  entries: Result(List(String), error),
) -> Result(List(String), error) {
  map(entries, sort(_, compare))
}

fn is_copy_name(name: String) -> Bool {
  starts_with(name, "dream_quality_fix_")
}

/// The number of a process that has ended: a shell that printed its own.
fn get_gone_process() -> String {
  let assert #(0, output) = run_program("sh", ["-c", "echo $$"], ".")
  trim(output)
}

/// The number of a process that runs: this test run, the parent of the
/// shell.
fn get_running_process() -> String {
  let assert #(0, output) = run_program("sh", ["-c", "echo $PPID"], ".")
  trim(output)
}

/// The test module of a package: its main writes `marker`, then waits, so
/// the run of `fix` is in its tests when TERM comes.
fn create_waiting_test(marker: String) -> String {
  "pub fn main() -> Nil {\n  write_file(\""
  <> marker
  <> "\", \"ran\")\n  sleep(20_000)\n}\n\n@external(erlang, \"file\", \"write_file\")\nfn write_file(path: String, text: String) -> Nil\n\n@external(erlang, \"timer\", \"sleep\")\nfn sleep(milliseconds: Int) -> Nil\n"
}

/// Starts a shell in the background that waits for `marker`, then sends
/// `signal` to the process that named the copy in `temporary_folder`.
fn stop_when_marked(
  temporary_folder temporary_folder: String,
  marker marker: String,
  signal signal: String,
) -> Nil {
  let script =
    "( i=0; while [ $i -lt 1200 ]; do if [ -f \"$2\" ]; then for d in \"$1\"/dream_quality_fix_*_*; do p=${d##*/dream_quality_fix_}; kill -\"$3\" \"${p%%_*}\"; done; exit 0; fi; sleep 0.1; i=$((i+1)); done ) >/dev/null 2>&1 &"
  let assert #(0, _) =
    run_program(
      "sh",
      ["-c", script, "sh", temporary_folder, marker, signal],
      ".",
    )
  Nil
}

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
