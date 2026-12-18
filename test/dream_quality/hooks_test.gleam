//// The Git hooks of `hook install`, in copies of a repository with a
//// recorded problem. Each test runs the Git steps of one case, and checks
//// one thing that Git or the tool printed. The cases are those of the
//// study of the hooks: a commit, other hooks, merges, a push, a broken
//// private folder, and the places of a repository.

import dream_test/matchers.{be_equal, contain_string, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{after_all, before_all, describe, group, it}
import fixtures/init_folders.{read_output}
import fixtures/projects.{
  create_hook_template, create_hooked_repository, delete_hook_repositories,
  run_steps,
}
import gleam/string.{contains}

pub fn tests() -> TestSuite {
  describe("the Git hooks", [
    before_all(create_hook_template),
    after_all(delete_hook_repositories),
    group("a commit", [
      it("stops a commit that stages a secret file", fn() {
        // Arrange
        let root = create_hooked_repository("x1")
        let _arranged =
          run_steps(
            root,
            "ask_secret_rules
git checkout -qb feature
printf 'KEY=1\\n' > .env
git add .env",
          )
        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "out=$(git commit -qm 'fix: the settings' 2>&1); code=$?
case \"$out\" in *'.env is in Git, and **/.env names files that are never in Git'*) named=named ;; *) named=unnamed ;; esac
echo \"exit $code $named\"",
          )
        // Assert
        output
        |> should
        |> contain_string("exit 1 named")
        |> or_fail_with("Expected exit 1 and the problem of .env")
      }),
      it("puts the smaller baseline in the commit of a repair", fn() {
        // Arrange
        let root = create_hooked_repository("s1")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src
git commit -qm fix",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
      it("says which file of the standards it updated", fn() {
        // Arrange
        let root = create_hooked_repository("s1b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "git commit -qm fix")

        // Assert
        output
        |> should
        |> contain_string(read_output("hook_commit_repair"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_commit_repair.txt",
        )
      }),
      it("stops a commit with a new problem", fn() {
        // Arrange
        let root = create_hooked_repository("s2")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("stops a commit with a new problem of a rule that reads types", fn() {
        // Arrange
        let root = create_hooked_repository("s2t")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
perl -pi -e 's/^(import dream_quality\\/rules\\/code.*)$/$1\\nimport dream_quality\\/rules\\/api.{no_text_error}/; s/^  \\|> set_baseline/  |> add_rule(no_text_error())\\n  |> set_baseline/' dev/our_standards.gleam
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A && git commit --no-verify -qm 'feat: the types'
printf 'pub fn charge() -> Result(Int, String) {\\n  Ok(1)\\n}\\n' >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string(
          "src/shop/page.gleam:4:1: [Api.NoTextError] charge returns a Result with a String error",
        )
        |> or_fail_with("Expected the problem of Api.NoTextError")
      }),
      it("shows the report of the staged files when it stops a commit", fn() {
        // Arrange
        let root = create_hooked_repository("s2b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "git commit -qm bad")

        // Assert
        output
        |> should
        |> contain_string(read_output("hook_commit_stops"))
        |> or_fail_with(
          "Expected the text of test/snippets/output/hook_commit_stops.txt",
        )
      }),
      it("lets a commit with --no-verify pass", fn() {
        // Arrange
        let root = create_hooked_repository("s2c")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad --no-verify; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("passes a staged repair while a new problem is only on disk", fn() {
        // Arrange
        let root = create_hooked_repository("s3")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src
bad extra >> src/shop/page.gleam",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm part; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("keeps on disk the change that is not staged", fn() {
        // Arrange
        let root = create_hooked_repository("s3b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src
bad extra >> src/shop/page.gleam
git commit -qm part > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "echo \"on disk $(grep -c 'pub fn extra' src/shop/page.gleam)\"",
          )

        // Assert
        output
        |> should
        |> contain_string("on disk 1")
        |> or_fail_with("Expected: on disk 1")
      }),
      it(
        "stops when the staged file has the problem and the disk has the repair",
        fn() {
          // Arrange
          let root = create_hooked_repository("s4")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src
good show > src/shop/page.gleam",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm part; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "keeps the own text of STANDARDS.md on disk, and out of the commit",
        fn() {
          // Arrange
          let root = create_hooked_repository("s5")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src
sed 's/More of our/Much more of our/' STANDARDS.md > text.tmp && mv text.tmp STANDARDS.md
git commit -qm part > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "echo \"on disk $(grep -c 'Much more' STANDARDS.md), in the commit $(git show HEAD:STANDARDS.md | grep -c 'Much more')\"",
            )

          // Assert
          output
          |> should
          |> contain_string("on disk 1, in the commit 0")
          |> or_fail_with("Expected: on disk 1, in the commit 0")
        },
      ),
      it("puts the baseline in a commit with -a", fn() {
        // Arrange
        let root = create_hooked_repository("s6")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam all",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
      it(
        "puts the baseline in a commit of one path while another file is staged",
        fn() {
          // Arrange
          let root = create_hooked_repository("s7")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
good other > src/shop/other.gleam
git add src/shop/other.gleam
git commit -qm only src/shop/cart.gleam",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git show --name-only --format= HEAD")

          // Assert
          output
          |> should
          |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
          |> or_fail_with(
            "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
          )
        },
      ),
      it("keeps the other file staged after a commit of one path", fn() {
        // Arrange
        let root = create_hooked_repository("s7b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
good other > src/shop/other.gleam
git add src/shop/other.gleam
git commit -qm only src/shop/cart.gleam > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git diff --cached --name-only")

        // Assert
        output
        |> should
        |> contain_string("src/shop/other.gleam")
        |> or_fail_with("Expected: src/shop/other.gleam")
      }),
      it("gives the normal index the baseline after a commit of one path", fn() {
        // Arrange
        let root = create_hooked_repository("s7c")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qm only src/shop/cart.gleam > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "echo \"changes [$(git status --short -- standards_baseline)]\"",
          )

        // Assert
        output
        |> should
        |> contain_string("changes []")
        |> or_fail_with("Expected: changes []")
      }),
      it(
        "keeps the staged own text of STANDARDS.md staged after a commit of one path",
        fn() {
          // Arrange
          let root = create_hooked_repository("s25")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
sed 's/More of our/Much more of our/' STANDARDS.md > text.tmp && mv text.tmp STANDARDS.md
git add STANDARDS.md
git commit -qm only src/shop/cart.gleam > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git diff --cached --name-only")

          // Assert
          output
          |> should
          |> contain_string("STANDARDS.md")
          |> or_fail_with("Expected: STANDARDS.md")
        },
      ),
      it("puts the baseline in an amended commit with a repair", fn() {
        // Arrange
        let root = create_hooked_repository("s8")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git commit -qam w > /dev/null 2>&1
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add -A
git commit -q --amend --no-edit",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
      it("amends only the message", fn() {
        // Arrange
        let root = create_hooked_repository("s28")
        let _arranged = run_steps(root, "git checkout -qb feature")

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -q --amend -m other; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("lets the commit pass when the staged standards do not compile", fn() {
        // Arrange
        let root = create_hooked_repository("s9")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
echo 'pub fn x( {' >> dev/our_standards.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm broken; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("warns when the staged standards do not compile", fn() {
        // Arrange
        let root = create_hooked_repository("s9b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
echo 'pub fn x( {' >> dev/our_standards.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "git commit -qm broken")

        // Assert
        output
        |> should
        |> contain_string("the private copy of the staged files does not build")
        |> or_fail_with(
          "Expected: the private copy of the staged files does not build",
        )
      }),
      it(
        "names the private copy when the files on disk build and the staged files do not",
        fn() {
          // Arrange
          let root = create_hooked_repository("s34")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good help > src/shop/help.gleam
printf 'import shop/help\\n\\npub fn more(x) {\\n  help.help(x)\\n}\\n' > src/shop/more.gleam
git add src/shop/more.gleam",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm 'fix: more' 2>&1")

          // Assert
          output
          |> should
          |> contain_string(
            "the private copy of the staged files does not build, so the code or the copy is wrong. Gleam says: error: Unknown module",
          )
          |> or_fail_with(
            "Expected the hook to name the private copy and the first error",
          )
        },
      ),
      it(
        "checks the staged standards when the standards on disk do not compile",
        fn() {
          // Arrange
          let root = create_hooked_repository("s10")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src
echo 'pub fn x( {' >> dev/our_standards.gleam
git commit -qm fix > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git show --name-only --format= HEAD")

          // Assert
          output
          |> should
          |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
          |> or_fail_with(
            "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
          )
        },
      ),
      it("uses the staged rules, and not the rules on disk", fn() {
        // Arrange
        let root = create_hooked_repository("s11")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src
sed 's/max_depth: 1/max_depth: 2/' dev/our_standards.gleam > rules.tmp && mv rules.tmp dev/our_standards.gleam",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("stops a commit with a problem under the file that init writes", fn() {
        // Arrange
        let root = create_hooked_repository("init-file")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
cat > dev/our_standards.gleam <<'END'
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  add_rule, create_standards, set_agent_document, set_document,
}

pub fn main() -> Nil {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> set_document(\"STANDARDS.md\")
  |> set_agent_document(\"AGENTS.md\")
  |> run_command_line
}
END
bad extra >> src/shop/page.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad 2>&1; echo \"exit $?\"")

        // Assert
        #(contains(output, "exit 1"), contains(output, "src/shop/page.gleam:"))
        |> should
        |> be_equal(#(True, True))
        |> or_fail_with(
          "Expected the commit stopped, with the problem of the staged file",
        )
      }),
      it("passes the first commit of a repository", fn() {
        // Arrange
        let root = create_hooked_repository("s22")
        let _arranged =
          run_steps(
            root,
            "copy $room/tree/build ../test-hook-s22-build
rm -rf .git
start_empty_repository main
gleam run --no-print-progress -m our_standards -- hook install > /dev/null
seed_seat \"$PWD/.git\" %2F '' ../test-hook-s22-build
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm first; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "sees no change of the rules in a local dependency with a full path",
        fn() {
          // Arrange
          let root = create_hooked_repository("s30")
          let _arranged =
            run_steps(
              root,
              "local_dependencies || exit 1
mkdir -p ../test-hook-s30-tiny/src
printf 'name = \"tiny\"\\nversion = \"1.0.0\"\\n\\n[dependencies]\\ngleam_stdlib = \">= 1.0.0 and < 2.0.0\"\\n' > ../test-hook-s30-tiny/gleam.toml
printf 'pub fn one() {\\n  1\\n}\\n' > ../test-hook-s30-tiny/src/tiny.gleam
printf 'tiny = { path = \"%s\" }\\n' \"$(cd ../test-hook-s30-tiny && pwd)\" >> gleam.toml
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A
git commit --no-verify -qm 'fix: tiny'
git checkout -qb feature
good w >> src/shop/page.gleam
git add src
git commit -qm 'fix: the page' > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "[ -e $room/said ] && echo skipped || echo \"checked $(grep -c 'changes the rules' $room/report.txt)\"",
            )

          // Assert
          output
          |> should
          |> contain_string("checked 0")
          |> or_fail_with("Expected: checked 0")
        },
      ),
      it("stops a commit in a package with a relative path dependency", fn() {
        // Arrange
        let root = create_hooked_repository("s31")
        let _arranged =
          run_steps(
            root,
            "local_dependencies || exit 1
mkdir -p ../test-hook-s31-tiny/src
printf 'name = \"tiny\"\\nversion = \"1.0.0\"\\n\\n[dependencies]\\ngleam_stdlib = \">= 1.0.0 and < 2.0.0\"\\n' > ../test-hook-s31-tiny/gleam.toml
printf 'pub fn one() {\\n  1\\n}\\n' > ../test-hook-s31-tiny/src/tiny.gleam
printf 'tiny = { path = \"../test-hook-s31-tiny\" }\\n' >> gleam.toml
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A
git commit --no-verify -qm 'fix: tiny'
git checkout -qb feature
bad extra >> src/shop/page.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm bad; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it(
        "stops a commit in a package with a path dependency in a table of its own",
        fn() {
          // Arrange
          let root = create_hooked_repository("s32")
          let _arranged =
            run_steps(
              root,
              "local_dependencies || exit 1
mkdir -p ../test-hook-s32-tiny/src
printf 'name = \"tiny\"\\nversion = \"1.0.0\"\\n\\n[dependencies]\\ngleam_stdlib = \">= 1.0.0 and < 2.0.0\"\\n' > ../test-hook-s32-tiny/gleam.toml
printf 'pub fn one() {\\n  1\\n}\\n' > ../test-hook-s32-tiny/src/tiny.gleam
printf \"\\n[dev-dependencies.tiny]\\npath='../test-hook-s32-tiny'\\n\" >> gleam.toml
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A
git commit --no-verify -qm 'fix: tiny'
git checkout -qb feature
bad extra >> src/shop/page.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm bad; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "stops a commit in a package in a folder with a relative path dependency",
        fn() {
          // Arrange
          let root = create_hooked_repository("s33")
          let _arranged =
            run_steps(
              root,
              "mkdir -p ../test-hook-s33-tiny/src
printf 'name = \"tiny\"\\nversion = \"1.0.0\"\\n\\n[dependencies]\\ngleam_stdlib = \">= 1.0.0 and < 2.0.0\"\\n' > ../test-hook-s33-tiny/gleam.toml
printf 'pub fn one() {\\n  1\\n}\\n' > ../test-hook-s33-tiny/src/tiny.gleam
add_package two
(cd two && local_dependencies) || exit 1
printf 'tiny = { path = \"../../test-hook-s33-tiny\" }\\n' >> two/gleam.toml
(cd two && gleam run --no-print-progress -m our_standards > /dev/null 2>&1)
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A
git commit --no-verify -qm 'fix: tiny'
git checkout -qb feature
bad extra >> two/src/shop/page.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm bad; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "lets a commit pass when the staged standards have a wrong setting",
        fn() {
          // Arrange
          let root = create_hooked_repository("s35")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
sed 's/max_depth: 1/max_depth: -1/' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm loose 2>&1; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it(
        "says that a commit with a wrong setting in the staged standards is not checked",
        fn() {
          // Arrange
          let root = create_hooked_repository("s36")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
sed 's/max_depth: 1/max_depth: -1/' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm loose 2>&1; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string(
            "the tool could not check the staged files, so this commit is not checked. The tool says: Lint.NoNestedCase: max_depth is -1, the least it can be is 1",
          )
          |> or_fail_with(
            "Expected: the tool could not check the staged files, so this commit is not checked. The tool says: Lint.NoNestedCase: max_depth is -1, the least it can be is 1",
          )
        },
      ),
      it(
        "lets a commit pass when the staged standards name a path that is missing",
        fn() {
          // Arrange
          let root = create_hooked_repository("s37")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
sed 's/set_paths(\\[/set_paths([\"notes\", /' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm loose 2>&1; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it(
        "says that a commit whose staged standards name a missing path is not checked",
        fn() {
          // Arrange
          let root = create_hooked_repository("s38")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
sed 's/set_paths(\\[/set_paths([\"notes\", /' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm loose 2>&1; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string(
            "the tool could not check the staged files, so this commit is not checked. The tool says: notes: no such file or folder",
          )
          |> or_fail_with(
            "Expected: the tool could not check the staged files, so this commit is not checked. The tool says: notes: no such file or folder",
          )
        },
      ),
      it("says in one line that the command gleam is missing", fn() {
        // Arrange
        let root = create_hooked_repository("s23b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "PATH=/usr/bin:/bin git commit -qm fix 2>&1 | grep -c dream_quality",
          )

        // Assert
        output
        |> should
        |> contain_string("1")
        |> or_fail_with("Expected: 1")
      }),
      it("lets the commit pass when the command gleam is missing", fn() {
        // Arrange
        let root = create_hooked_repository("s23")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "PATH=/usr/bin:/bin git commit -qm fix")

        // Assert
        output
        |> should
        |> contain_string("the command gleam is missing")
        |> or_fail_with("Expected: the command gleam is missing")
      }),
      it("puts the baseline in the commit beside files with odd names", fn() {
        // Arrange
        let root = create_hooked_repository("s24")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
mkdir -p 'notes/a b'
printf 'text\\n' > \"notes/a b/it's \\\"q\\\" ü.md\"
git add -A
git commit -qm odd",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
    ]),
    group("other hooks", [
      it("sees the content that a hook before it stages", fn() {
        // Arrange
        let root = create_hooked_repository("s20")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
printf '#!/bin/sh\\nprintf \"pub fn added(x) {\\\\n  case x {\\\\n    1 ->\\\\n      case x {\\\\n        2 -> 1\\\\n        _ -> 2\\\\n      }\\\\n    _ -> 3\\\\n  }\\\\n}\\\\n\" >> src/shop/page.gleam\\ngit add src\\n' > .git/hooks/other
chmod +x .git/hooks/other
{ echo '#!/bin/sh'; echo '.git/hooks/other || exit 1'; tail -1 .git/hooks/pre-commit; } > hook.tmp && mv hook.tmp .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm w; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("runs as the last of two hooks", fn() {
        // Arrange
        let root = create_hooked_repository("s19")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
printf '#!/bin/sh\\necho mine ran\\n' > .git/hooks/other
chmod +x .git/hooks/other
{ echo '#!/bin/sh'; echo '.git/hooks/other || exit 1'; tail -1 .git/hooks/pre-commit; } > hook.tmp && mv hook.tmp .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
    ]),
    group("merges", [
      it("keeps main exact after a merge with no conflict", fn() {
        // Arrange
        let root = create_hooked_repository("m12")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1
git checkout -q main
git merge -q --no-ff --no-edit feature",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "gleam run --no-print-progress -m our_standards -- check > /dev/null 2>&1; echo \"check $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("check 0")
        |> or_fail_with("Expected: check 0")
      }),
      it("passes a merge with a conflict at its commit", fn() {
        // Arrange
        let root = create_hooked_repository("m14")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1
git checkout -q main
{ bad load | sed 's/3/4/'; good save; } > src/shop/cart.gleam
git commit -qam edit > /dev/null 2>&1
git merge -q feature > /dev/null 2>&1
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -q --no-edit; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("keeps main exact after a merge with a conflict", fn() {
        // Arrange
        let root = create_hooked_repository("m14b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1
git checkout -q main
{ bad load | sed 's/3/4/'; good save; } > src/shop/cart.gleam
git commit -qam edit > /dev/null 2>&1
git merge -q feature > /dev/null 2>&1
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git add -A
git commit -q --no-edit > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "gleam run --no-print-progress -m our_standards -- check > /dev/null 2>&1; echo \"check $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("check 0")
        |> or_fail_with("Expected: check 0")
      }),
      it("passes a rebase that stops for a conflict and goes on", fn() {
        // Arrange
        let root = create_hooked_repository("m15")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good a >> src/shop/page.gleam
git commit -qam a > /dev/null 2>&1
git checkout -q main
good b >> src/shop/page.gleam
git commit -qam b > /dev/null 2>&1
git checkout -q feature
git rebase -q main > /dev/null 2>&1
good show > src/shop/page.gleam
good a >> src/shop/page.gleam
good b >> src/shop/page.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git rebase --continue > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("keeps main exact after a cherry-pick", fn() {
        // Arrange
        let root = create_hooked_repository("m17")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1
git checkout -q main
git cherry-pick feature > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "gleam run --no-print-progress -m our_standards -- check > /dev/null 2>&1; echo \"check $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("check 0")
        |> or_fail_with("Expected: check 0")
      }),
      it("keeps main exact after a squash merge", fn() {
        // Arrange
        let root = create_hooked_repository("m18")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1
git checkout -q main
git merge -q --squash feature > /dev/null 2>&1
git commit -qm squash > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "gleam run --no-print-progress -m our_standards -- check > /dev/null 2>&1; echo \"check $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("check 0")
        |> or_fail_with("Expected: check 0")
      }),
      it(
        "tells a problem of main that nobody recorded, and passes the commit",
        fn() {
          // Arrange
          let root = create_hooked_repository("m49")
          let _arranged =
            run_steps(
              root,
              "bad pay >> src/shop/cart.gleam
git commit -qam unrecorded --no-verify
git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm w; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it("names the count of problems of main that nobody recorded", fn() {
        // Arrange
        let root = create_hooked_repository("m49b")
        let _arranged =
          run_steps(
            root,
            "bad pay >> src/shop/cart.gleam
git commit -qam unrecorded --no-verify
git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "git commit -qm w")

        // Assert
        output
        |> should
        |> contain_string(
          "Before this branch: 1 problem of Lint.NoNestedCase with no line in the baseline",
        )
        |> or_fail_with(
          "Expected: Before this branch: 1 problem of Lint.NoNestedCase with no line in the baseline",
        )
      }),
      it(
        "stops only for the new problem in a merge of a main with a problem that nobody recorded",
        fn() {
          // Arrange
          let root = create_hooked_repository("m50")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good w >> src/shop/page.gleam
git commit -qam w > /dev/null 2>&1
git checkout -q main
bad pay >> src/shop/cart.gleam
git commit -qam unrecorded --no-verify
git checkout -q feature
git merge -q --no-commit main > /dev/null 2>&1
bad extra >> src/shop/page.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -q --no-edit; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it("passes a merge of a main with a problem that nobody recorded", fn() {
        // Arrange
        let root = create_hooked_repository("m50b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git commit -qam w > /dev/null 2>&1
git checkout -q main
bad pay >> src/shop/cart.gleam
git commit -qam unrecorded --no-verify
git checkout -q feature
git merge -q --no-commit main > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -q --no-edit; echo \"exit $?\"")

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "keeps main exact after two branches repair neighbouring problems",
        fn() {
          // Arrange
          let root = create_hooked_repository("m48")
          let _arranged =
            run_steps(
              root,
              "bad pay >> src/shop/cart.gleam
gleam run --no-print-progress -m our_standards -- baseline record Lint.NoNestedCase > /dev/null 2>&1
git add -A
git commit -qm two --no-verify
git checkout -qb first
{ good load; good save; bad pay; } > src/shop/cart.gleam
git commit -qam load > /dev/null 2>&1
git checkout -q main
git checkout -qb second
{ bad load; good save; good pay; } > src/shop/cart.gleam
git commit -qam pay > /dev/null 2>&1
git checkout -q main
git merge -q --no-ff --no-edit first > /dev/null 2>&1
git merge -q --no-ff --no-edit second > /dev/null 2>&1
{ good load; good save; good pay; } > src/shop/cart.gleam
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A
git commit -q --no-edit > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "gleam run --no-print-progress -m our_standards -- check > /dev/null 2>&1; echo \"check $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("check 0")
          |> or_fail_with("Expected: check 0")
        },
      ),
    ]),
    group("a push", [
      it(
        "passes a merge that brings a rule which code of the branch breaks",
        fn() {
          // Arrange
          let root = create_hooked_repository("p56")
          let _arranged =
            run_steps(
              root,
              "create_remote ../test-hook-p56-remote
git checkout -qb feature
printf 'pub fn stop() {\\n  panic\\n}\\n' >> src/shop/page.gleam
git commit -qam 'fix: the stop' > /dev/null 2>&1
git checkout -q main
sed -e 's/rules\\/code.{no_nested_case}/rules\\/code.{no_nested_case, no_panic}/' -e 's/  |> add_rule(no_nested_case(max_depth: 1))/  |> add_rule(no_nested_case(max_depth: 1)) |> add_rule(no_panic())/' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A && git commit --no-verify -qm 'fix: the rule of panics' > /dev/null
git checkout -q feature",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git merge -q --no-edit main > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it(
        "says that CI will fail for a push after a merge that brings a rule which code of the branch breaks",
        fn() {
          // Arrange
          let root = create_hooked_repository("p56b")
          let _arranged =
            run_steps(
              root,
              "create_remote ../test-hook-p56b-remote
git checkout -qb feature
printf 'pub fn stop() {\\n  panic\\n}\\n' >> src/shop/page.gleam
git commit -qam 'fix: the stop' > /dev/null 2>&1
git checkout -q main
sed -e 's/rules\\/code.{no_nested_case}/rules\\/code.{no_nested_case, no_panic}/' -e 's/  |> add_rule(no_nested_case(max_depth: 1))/  |> add_rule(no_nested_case(max_depth: 1)) |> add_rule(no_panic())/' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
gleam run --no-print-progress -m our_standards > /dev/null 2>&1
git add -A && git commit --no-verify -qm 'fix: the rule of panics' > /dev/null
git checkout -q feature
git merge -q --no-edit main > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git push -q ../test-hook-p56b-remote feature 2>&1")

          // Assert
          output
          |> should
          |> contain_string("CI will fail for feature")
          |> or_fail_with("Expected: CI will fail for feature")
        },
      ),
      it("says that CI will fail for a push with a problem", fn() {
        // Arrange
        let root = create_hooked_repository("p51")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-p51-remote
git checkout -qb feature
bad extra >> src/shop/page.gleam
git commit -qam bad --no-verify",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git push -q ../test-hook-p51-remote feature 2>&1")

        // Assert
        output
        |> should
        |> contain_string("CI will fail for feature")
        |> or_fail_with("Expected: CI will fail for feature")
      }),
      it("does not stop a push that CI will fail", fn() {
        // Arrange
        let root = create_hooked_repository("p51b")
        let assert #(0, _) =
          run_steps(
            root,
            "create_remote ../test-hook-p51b-remote
git checkout -qb feature
bad extra >> src/shop/page.gleam
git commit -qam bad --no-verify",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git push -q ../test-hook-p51b-remote feature 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "judges the pushed branch and not the branch that Git checked out",
        fn() {
          // Arrange
          let root = create_hooked_repository("p52")
          let _arranged =
            run_steps(
              root,
              "create_remote ../test-hook-p52-remote
git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git push -q ../test-hook-p52-remote main 2>&1 | grep -c 'CI will fail'",
            )

          // Assert
          output
          |> should
          |> contain_string("0")
          |> or_fail_with("Expected: 0")
        },
      ),
      it("judges each branch of a push of two branches", fn() {
        // Arrange
        let root = create_hooked_repository("p53")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-p53-remote
git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git push -q ../test-hook-p53-remote main feature 2>&1",
          )

        // Assert
        output
        |> should
        |> contain_string("CI will fail for feature.")
        |> or_fail_with("Expected: CI will fail for feature.")
      }),
      it("says nothing for the push of a tag", fn() {
        // Arrange
        let root = create_hooked_repository("p54")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-p54-remote
git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'
git tag v1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git push -q ../test-hook-p54-remote v1 2>&1 | grep -c dream_quality",
          )

        // Assert
        output
        |> should
        |> contain_string("0")
        |> or_fail_with("Expected: 0")
      }),
      it("judges a push to another name with that name", fn() {
        // Arrange
        let root = create_hooked_repository("p55")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-p55-remote
ask_branch_rule
git checkout -qb feature/page
good w >> src/shop/page.gleam
git commit -qam 'fix: the page' > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git push -q ../test-hook-p55-remote HEAD:WIP-page 2>&1",
          )

        // Assert
        output
        |> should
        |> contain_string("CI will fail for WIP-page.")
        |> or_fail_with("Expected: CI will fail for WIP-page.")
      }),
      it("builds again and tells when a push has a broken private build", fn() {
        // Arrange
        let root = create_hooked_repository("p47")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-p47-remote
git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
printf broken > $room/tree/build/dev/erlang/gleam_stdlib/ebin/gleam@list.beam
bad extra >> src/shop/page.gleam
git commit -qam bad --no-verify",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git push -q ../test-hook-p47-remote feature 2>&1")

        // Assert
        output
        |> should
        |> contain_string("CI will fail for feature")
        |> or_fail_with("Expected: CI will fail for feature")
      }),
    ]),
    group("a private folder", [
      it("checks a commit with an empty private folder", fn() {
        // Arrange
        let root = create_hooked_repository("t29e")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
rm -rf $room",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("builds the private folder again when it is empty", fn() {
        // Arrange
        let root = create_hooked_repository("t29f")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
rm -rf $room
good w >> src/shop/page.gleam
git commit -qam w > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "grep -c 'Downloaded' $room/build.txt")

        // Assert
        output
        |> should
        |> contain_string("1")
        |> or_fail_with("Expected: 1")
      }),
      it("checks a commit after a warm build", fn() {
        // Arrange
        let root = create_hooked_repository("t29")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit after the repository moved", fn() {
        // Arrange
        let root = create_hooked_repository("t30")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
cd ..
mv test-hook-t30 test-hook-t30-away
mkdir test-hook-t30
mv test-hook-t30-away test-hook-t30/moved",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "cd moved
try_both",
          )

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit in a copy of the repository", fn() {
        // Arrange
        let root = create_hooked_repository("t31")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
rm -rf ../test-hook-t31-copy
cp -R . ../test-hook-t31-copy",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "cd ../test-hook-t31-copy
try_both",
          )

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit in a copy with other code than the first", fn() {
        // Arrange
        let root = create_hooked_repository("t32")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
rm -rf ../test-hook-t32-copy
cp -R . ../test-hook-t32-copy
good only_in_first >> src/shop/cart.gleam
git commit -qam first2 > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "cd ../test-hook-t32-copy
try_both",
          )

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a compiled file of a dependency is broken", fn() {
        // Arrange
        let root = create_hooked_repository("t33")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
printf broken > $room/tree/build/dev/erlang/gleam_stdlib/ebin/gleam@list.beam",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a compiled file of the package is broken", fn() {
        // Arrange
        let root = create_hooked_repository("t34")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
printf broken > $room/tree/build/dev/erlang/shop/ebin/shop@cart.beam",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a cache file of a dependency is broken", fn() {
        // Arrange
        let root = create_hooked_repository("t35")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
for file in $room/tree/build/dev/erlang/gleam_stdlib/_gleam_artefacts/gleam@list.cache*; do printf broken > \"$file\"; done",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a cache file of the package is broken", fn() {
        // Arrange
        let root = create_hooked_repository("t36")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
for file in $room/tree/build/dev/erlang/shop/_gleam_artefacts/shop@cart.cache*; do printf broken > \"$file\"; done",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a package is half downloaded", fn() {
        // Arrange
        let root = create_hooked_repository("t37")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
rm -rf $room/tree/build/packages/gleam_stdlib/src/gleam",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it("checks a commit when a folder of the build is missing", fn() {
        // Arrange
        let root = create_hooked_repository("t38")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
rm -rf $room/tree/build/dev/erlang/glance/ebin",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it(
        "checks a commit when the build is from another version of Gleam",
        fn() {
          // Arrange
          let root = create_hooked_repository("t39")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
for file in $room/tree/build/dev/erlang/*/_gleam_artefacts/*.cache_meta; do printf broken > \"$file\"; done",
            )

          // Act
          let #(_exit_code, output) = run_steps(root, "try_both")

          // Assert
          output
          |> should
          |> contain_string("bad 1 good 0")
          |> or_fail_with("Expected: bad 1 good 0")
        },
      ),
      it("checks a commit after a module was deleted", fn() {
        // Arrange
        let root = create_hooked_repository("t40")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
git rm -q src/shop/cart.gleam
git commit -qm gone > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it(
        "checks a commit when a dependency is compiled for a newer Erlang",
        fn() {
          // Arrange
          let root = create_hooked_repository("t41")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
file=$room/tree/build/dev/erlang/gleam_stdlib/ebin/gleam@string.beam
erl -noshell -eval '[F] = init:get_plain_arguments(), {ok, _, Chunks} = beam_lib:all_chunks(F), New = [case C of {\"Code\", <<H:32, Set:32, _Max:32, R/binary>>} -> {\"Code\", <<H:32, Set:32, 999:32, R/binary>>}; _ -> C end || C <- Chunks], {ok, B} = beam_lib:build_module(New), ok = file:write_file(F, B), halt().' -extra \"$file\"",
            )

          // Act
          let #(_exit_code, output) = run_steps(root, "try_both")

          // Assert
          output
          |> should
          |> contain_string("bad 1 good 0")
          |> or_fail_with("Expected: bad 1 good 0")
        },
      ),
      it("checks a commit when a stopped run left a lock of Git", fn() {
        // Arrange
        let root = create_hooked_repository("t42")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
touch $room/index.lock",
          )

        // Act
        let #(_exit_code, output) = run_steps(root, "try_both")

        // Assert
        output
        |> should
        |> contain_string("bad 1 good 0")
        |> or_fail_with("Expected: bad 1 good 0")
      }),
      it(
        "finds a problem when a source file is missing in the private folder",
        fn() {
          // Arrange
          let root = create_hooked_repository("t43")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
bad hidden >> src/shop/cart.gleam
git commit -qam hidden --no-verify
rm $room/tree/src/shop/cart.gleam
good z >> src/shop/page.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm z; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "finds a problem when a source file has other text in the private folder",
        fn() {
          // Arrange
          let root = create_hooked_repository("t44")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
good other > $room/tree/src/shop/page.gleam
bad hidden >> src/shop/page.gleam
git add -A",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm z; echo \"exit $?\"")

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "checks a commit with no network when a package is half downloaded",
        fn() {
          // Arrange
          let root = create_hooked_repository("t45")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
rm -rf $room/tree/build/packages/gleam_stdlib/src/gleam
export HTTPS_PROXY=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9",
            )

          // Act
          let #(_exit_code, output) = run_steps(root, "try_both")

          // Assert
          output
          |> should
          |> contain_string("bad 1 good 0")
          |> or_fail_with("Expected: bad 1 good 0")
        },
      ),
      it("lets code pass that does not compile", fn() {
        // Arrange
        let root = create_hooked_repository("t46")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good warm >> src/shop/page.gleam; git commit -qam warm > /dev/null 2>&1
echo 'pub fn x( {' >> src/shop/page.gleam",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qam broken > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
    ]),
    group("the commit-msg hook", [
      it("stops a commit whose message breaks a rule", fn() {
        // Arrange
        let root = create_hooked_repository("c1")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'WIP: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("shows the problem of the message", fn() {
        // Arrange
        let root = create_hooked_repository("c2")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm 'WIP: the page'")

        // Assert
        output
        |> should
        |> contain_string(
          "commit message:1:1: [Git.NoWip] the commit is not finished",
        )
        |> or_fail_with(
          "Expected: commit message:1:1: [Git.NoWip] the commit is not finished",
        )
      }),
      it("says where Git keeps the message", fn() {
        // Arrange
        let root = create_hooked_repository("c2b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm 'WIP: the page'")

        // Assert
        output
        |> should
        |> contain_string(
          "dream_quality: the commit stops for its message. Git keeps the message in ",
        )
        |> or_fail_with(
          "Expected: dream_quality: the commit stops for its message. Git keeps the message in ",
        )
      }),
      it("lets a message that breaks a rule pass with --no-verify", fn() {
        // Arrange
        let root = create_hooked_repository("c3")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit --no-verify -qm 'WIP: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "stops an amend that gives the commit a message that breaks a rule",
        fn() {
          // Arrange
          let root = create_hooked_repository("c4")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
good w >> src/shop/page.gleam
git commit -qam 'fix: the page' > /dev/null 2>&1",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -q --amend -m 'WIP: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it("gives a merge to the rules of merge commits only", fn() {
        // Arrange
        let root = create_hooked_repository("c6")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb other
good w >> src/shop/page.gleam
git commit -qam 'fix: other' > /dev/null 2>&1
git checkout -q main
git checkout -qb feature
good z >> src/shop/cart.gleam
git commit -qam 'fix: cart' > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git merge -q --no-ff -m 'WIP: merge' other > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "lets a commit pass while an earlier commit of the branch breaks a rule",
        fn() {
          // Arrange
          let root = create_hooked_repository("c7")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'
good w >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it("lets an amend repair the message of the last commit", fn() {
        // Arrange
        let root = create_hooked_repository("c7b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
good w >> src/shop/page.gleam
git commit --no-verify -qam 'WIP: the page'",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit --amend -qm 'feat: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "says that CI will fail, and asks for no run, for a pushed message that breaks a rule",
        fn() {
          // Arrange
          let root = create_hooked_repository("c8b")
          let _arranged =
            run_steps(
              root,
              "create_remote ../test-hook-c8b-remote
git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git push -q ../test-hook-c8b-remote feature 2>&1 | grep -c 'gleam run'",
            )

          // Assert
          output
          |> should
          |> contain_string("0")
          |> or_fail_with("Expected: 0")
        },
      ),
      it(
        "lets a commit cover an earlier commit with its name in a Nolint line",
        fn() {
          // Arrange
          let root = create_hooked_repository("c9")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -q --allow-empty -m 'fix: the page' -m \"Nolint: Git.NoWip $(git rev-parse --short HEAD) -- it was pushed\" > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it("says that CI will fail for a pushed commit that breaks a rule", fn() {
        // Arrange
        let root = create_hooked_repository("c8")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-c8-remote
git checkout -qb feature
git commit --no-verify -q --allow-empty -m 'WIP: the page'",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git push -q ../test-hook-c8-remote feature 2>&1")

        // Assert
        output
        |> should
        |> contain_string("CI will fail for feature")
        |> or_fail_with("Expected: CI will fail for feature")
      }),
    ]),
    group("the checklist", [
      it("asks for the checklist at git commit -a", fn() {
        // Arrange
        let root = create_hooked_repository("k20")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qam 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("asks for the checklist at git commit with a path", fn() {
        // Arrange
        let root = create_hooked_repository("k21")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qm 'fix: the page' src/shop/page.gleam > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("does not say No problems when the checklist stops a commit", fn() {
        // Arrange
        let root = create_hooked_repository("k22")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qm 'fix: the page' 2>&1 | grep -c 'No problems'",
          )

        // Assert
        output
        |> should
        |> contain_string("0")
        |> or_fail_with("Expected: 0")
      }),
      it("stops a commit at each commit when Git has no terminal to ask", fn() {
        // Arrange
        let root = create_hooked_repository("k1")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("shows the items of the staged files when it stops a commit", fn() {
        // Arrange
        let root = create_hooked_repository("k1b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "no_tty git commit -qm 'fix: the page' 2>&1")

        // Assert
        output
        |> should
        |> contain_string(
          "The checklist of this commit:

The change reads well
  1. Read the change.
  Good: It reads well.
  If not: Write it again.",
        )
        |> or_fail_with(
          "Expected: The checklist of this commit:

The change reads well
  1. Read the change.
  Good: It reads well.
  If not: Write it again.",
        )
      }),
      it("says which line to add when Git has no terminal to ask", fn() {
        // Arrange
        let root = create_hooked_repository("k1c")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "no_tty git commit -qm 'fix: the page' 2>&1")

        // Assert
        output
        |> should
        |> contain_string(
          "dream_quality: the commit stops. Do the checks, then commit again with the line Checklist: done in the message. Git keeps the message in ",
        )
        |> or_fail_with(
          "Expected: dream_quality: the commit stops. Do the checks, then commit again with the line Checklist: done in the message. Git keeps the message in ",
        )
      }),
      it("passes a commit whose message has the line Checklist: done", fn() {
        // Arrange
        let root = create_hooked_repository("k2")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qm 'fix: the page' -m 'Checklist: done' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it("adds the line Checklist: done for a yes on the terminal", fn() {
        // Arrange
        let root = create_hooked_repository("k3")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "answer y \"git commit -qm 'fix: the page'\" > /dev/null 2>&1; git log --format=%B -1",
          )

        // Assert
        output
        |> should
        |> contain_string(
          "fix: the page

Checklist: done",
        )
        |> or_fail_with(
          "Expected: fix: the page

Checklist: done",
        )
      }),
      it("asks the question on the terminal", fn() {
        // Arrange
        let root = create_hooked_repository("k3b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "answer y \"git commit -qm 'fix: the page'\" 2>&1")

        // Assert
        output
        |> should
        |> contain_string("Did you do these checks? [y/N] ")
        |> or_fail_with("Expected: Did you do these checks? [y/N] ")
      }),
      it("stops the commit for a no on the terminal", fn() {
        // Arrange
        let root = create_hooked_repository("k4")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "answer n \"git commit -qm 'fix: the page'\" > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("makes no commit for a no on the terminal", fn() {
        // Arrange
        let root = create_hooked_repository("k4b")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "answer n \"git commit -qm 'fix: the page'\" > /dev/null 2>&1; git log --format=%s -1",
          )

        // Assert
        output
        |> should
        |> contain_string("fix: the checklist")
        |> or_fail_with("Expected: fix: the checklist")
      }),
      it("puts the line above the scissors line of git commit -v", fn() {
        // Arrange
        let root = create_hooked_repository("k5")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "answer y \"git commit -q -v -e -m 'fix: the page'\" > /dev/null 2>&1; git log --format=%B -1",
          )

        // Assert
        output
        |> should
        |> contain_string(
          "fix: the page

Checklist: done",
        )
        |> or_fail_with(
          "Expected: fix: the page

Checklist: done",
        )
      }),
      it("asks for no item when no item fits the staged files", fn() {
        // Arrange
        let root = create_hooked_repository("k6")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
ask_checklist AtEachCommit
printf '# Notes\\n' > notes.md
git add notes.md",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "no_tty git commit -qm 'fix: the notes' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 0")
        |> or_fail_with("Expected: exit 0")
      }),
      it(
        "asks nothing at a commit when the checklist is in the pull request",
        fn() {
          // Arrange
          let root = create_hooked_repository("k7")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
ask_checklist InPullRequest
good w >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "no_tty git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 0")
          |> or_fail_with("Expected: exit 0")
        },
      ),
      it(
        "puts the new text of the template in the commit that changes an item",
        fn() {
          // Arrange
          let root = create_hooked_repository("k8")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
ask_checklist InPullRequest
sed 's/The change reads well/The change reads well to a new reader/' dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam
git add dev",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "no_tty git commit -qm 'fix: the words' > /dev/null 2>&1; git show HEAD:.github/pull_request_template.md",
            )

          // Assert
          output
          |> should
          |> contain_string("- [ ] **The change reads well to a new reader**")
          |> or_fail_with(
            "Expected: - [ ] **The change reads well to a new reader**",
          )
        },
      ),
      it("reminds of the checklist of the pull request at a push", fn() {
        // Arrange
        let root = create_hooked_repository("k9")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-k9-remote
git checkout -qb feature
ask_checklist InPullRequest",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git push -q ../test-hook-k9-remote feature 2>&1")

        // Assert
        output
        |> should
        |> contain_string(
          "dream_quality: if this branch has a pull request, look at its checklist again: this push can touch an item.",
        )
        |> or_fail_with(
          "Expected: dream_quality: if this branch has a pull request, look at its checklist again: this push can touch an item.",
        )
      }),
      it("does not remind of a checklist that the standards do not have", fn() {
        // Arrange
        let root = create_hooked_repository("k10")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-k10-remote
git checkout -qb feature
good w >> src/shop/page.gleam
git add src
git commit -qm 'fix: the page' > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "echo \"count $(git push -q ../test-hook-k10-remote feature 2>&1 | grep -c 'look at its checklist')\"",
          )

        // Assert
        output
        |> should
        |> contain_string("count 0")
        |> or_fail_with("Expected: count 0")
      }),
    ]),
    group("packages", [
      it(
        "keeps the check of the root package when a package in a folder installs its hooks",
        fn() {
          // Arrange
          let root = create_hooked_repository("m1")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
bad extra >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it("checks a package in a folder with its own hooks", fn() {
        // Arrange
        let root = create_hooked_repository("m2")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
add_package two
bad extra >> two/src/shop/page.gleam
git add two",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it(
        "names the package of a problem when a commit changes two packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("m3")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
good w >> src/shop/page.gleam
bad extra >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm 'fix: the page' 2>&1")

          // Assert
          output
          |> should
          |> contain_string(
            "The report is about the staged files of the package in two.",
          )
          |> or_fail_with(
            "Expected: The report is about the staged files of the package in two.",
          )
        },
      ),
      it(
        "checks the message with each package when a commit changes a file outside the packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("m4")
          let _arranged =
            run_steps(
              root,
              "mkdir one
git mv dev src STANDARDS.md standards_baseline gleam.toml manifest.toml one/
mv build one/build
mv .gitignore one/.gitignore
git add -A
git commit -qm move --no-verify
rm -rf .git/dream_quality-hooks .git/hooks/pre-commit .git/hooks/post-commit .git/hooks/commit-msg .git/hooks/pre-push
(cd one && gleam run --no-print-progress -m our_standards -- hook install > /dev/null)
seed_seat \"$PWD/.git\" %2Fone one/
cp -R one two
git add -A
git commit -qm two --no-verify
(cd two && gleam run --no-print-progress -m our_standards -- hook install > /dev/null)
seed_seat \"$PWD/.git\" %2Ftwo two/
git checkout -qb feature
echo notes > NOTES.md
git add NOTES.md",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'WIP: notes' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it("shows the checklist of each package with one question", fn() {
        // Arrange
        let root = create_hooked_repository("m5")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
add_package two
ask_checklist AtEachCommit
(cd two && ask_checklist AtEachCommit)
good w >> src/shop/page.gleam
good w >> two/src/shop/page.gleam
git add src two",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "no_tty git commit -qm 'fix: the pages' 2>&1")

        // Assert
        output
        |> should
        |> contain_string("The checklist of the package in two:")
        |> or_fail_with("Expected: The checklist of the package in two:")
      }),
      it(
        "keeps the hooks of the root package when the package in a folder removes its hooks",
        fn() {
          // Arrange
          let root = create_hooked_repository("m6")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
(cd two && gleam run --no-print-progress -m our_standards -- hook remove > /dev/null)
bad extra >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "deletes the private folder when the last package removes its hooks",
        fn() {
          // Arrange
          let root = create_hooked_repository("m7")
          let _arranged =
            run_steps(
              root,
              "gleam run --no-print-progress -m our_standards -- hook remove > /dev/null",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "[ -e .git/dream_quality ] && echo kept || echo gone",
            )

          // Assert
          output
          |> should
          |> contain_string("gone")
          |> or_fail_with("Expected: gone")
        },
      ),
      it(
        "deletes the private folder of a linked worktree when the package removes its hooks",
        fn() {
          // Arrange
          let root = create_hooked_repository("m8")
          let _arranged =
            run_steps(
              root,
              "git worktree add -q ../test-hook-m8-tree -b tree
seed_seat \"$PWD/.git/worktrees/test-hook-m8-tree\" %2F ''
(cd ../test-hook-m8-tree && good w >> src/shop/page.gleam && git commit -qam 'fix: the page' > /dev/null 2>&1)
gleam run --no-print-progress -m our_standards -- hook remove > /dev/null",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "[ -e .git/worktrees/test-hook-m8-tree/dream_quality ] && echo kept || echo gone",
            )

          // Assert
          output
          |> should
          |> contain_string("gone")
          |> or_fail_with("Expected: gone")
        },
      ),
      it("goes on when the branch moved a package", fn() {
        // Arrange
        let root = create_hooked_repository("m9")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
add_package two
git mv two three",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm 'fix: the move' 2>&1")

        // Assert
        output
        |> should
        |> contain_string("the package in two/ is not in this commit")
        |> or_fail_with("Expected: the package in two/ is not in this commit")
      }),
      it(
        "shows the report of each package when a commit has a problem in two packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("m10")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
bad extra >> src/shop/page.gleam
bad extra >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the pages' 2>&1 | grep -c 'Lint.NoNestedCase]'",
            )

          // Assert
          output
          |> should
          |> contain_string("2")
          |> or_fail_with("Expected: 2")
        },
      ),
      it(
        "starts the report of each package with its name when a commit has a problem in two packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("pk16")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
bad extra >> src/shop/page.gleam
bad extra >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "echo \"count $(git commit -qm 'fix: the pages' 2>&1 | grep -c -x -e 'The package in two:' -e 'The package at the root:')\"",
            )

          // Assert
          output
          |> should
          |> contain_string("count 2")
          |> or_fail_with("Expected: count 2")
        },
      ),
      it("puts a file of the package above its folder into the commit", fn() {
        // Arrange
        let root = create_hooked_repository("pk19")
        let _arranged =
          run_steps(
            root,
            "git checkout -qb feature
add_package two
sed 's/set_document(\"STANDARDS.md\")/set_document(\"..\\/TWO.md\")/' two/dev/our_standards.gleam > two.tmp && mv two.tmp two/dev/our_standards.gleam
git add two",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'fix: the document of two' > /dev/null 2>&1; echo \"in the commit: $(git ls-tree --name-only HEAD TWO.md)\"",
          )

        // Assert
        output
        |> should
        |> contain_string("in the commit: TWO.md\n")
        |> or_fail_with("Expected: TWO.md in the commit")
      }),
      it(
        "puts the file for agents of the package above its folder into the commit",
        fn() {
          // Arrange
          let root = create_hooked_repository("pk20")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
sed -e 's/set_baseline, set_document,/set_agent_document, set_baseline, set_document,/' -e 's/set_document(\"STANDARDS.md\")/set_document(\"STANDARDS.md\") |> set_agent_document(\"..\\/AGENTS.md\")/' two/dev/our_standards.gleam > two.tmp && mv two.tmp two/dev/our_standards.gleam
git add two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the file for agents of two' > /dev/null 2>&1; echo \"in the commit: $(git ls-tree --name-only HEAD AGENTS.md two/AGENTS.md | tr '\\n' ' ')\"",
            )

          // Assert
          output
          |> should
          |> contain_string("in the commit: AGENTS.md \n")
          |> or_fail_with(
            "Expected the top-level AGENTS.md in the commit, and no two/AGENTS.md",
          )
        },
      ),
      it(
        "names no package in the report when the repository has one package",
        fn() {
          // Arrange
          let root = create_hooked_repository("pk17")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
bad extra >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "echo \"count $(git commit -qm 'fix: the page' 2>&1 | grep -c '^The package ')\"",
            )

          // Assert
          output
          |> should
          |> contain_string("count 0")
          |> or_fail_with("Expected: count 0")
        },
      ),
      it(
        "starts the report of a push with the name of its package when the repository has two packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("pk18")
          let assert #(0, _) =
            run_steps(
              root,
              "create_remote ../test-hook-pk18-remote
git checkout -qb feature
add_package two
bad extra >> two/src/shop/page.gleam
git add two
git commit -qm 'fix: the page' --no-verify",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git push -q ../test-hook-pk18-remote feature 2>&1")

          // Assert
          output
          |> should
          |> contain_string("The package in two:\n")
          |> or_fail_with("Expected: The package in two:")
        },
      ),
      it(
        "names each package with a problem in one line when a commit stops",
        fn() {
          // Arrange
          let root = create_hooked_repository("m11")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
bad extra >> src/shop/page.gleam
bad extra >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm 'fix: the pages' 2>&1")

          // Assert
          output
          |> should
          |> contain_string(
            "the commit stops. The reports are about the staged files of the package at the root and of the package in two.",
          )
          |> or_fail_with(
            "Expected: the commit stops. The reports are about the staged files of the package at the root and of the package in two.",
          )
        },
      ),
      it(
        "shows one heading for each package in the checklist of two packages",
        fn() {
          // Arrange
          let root = create_hooked_repository("m16")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
ask_checklist AtEachCommit
(cd two && ask_checklist AtEachCommit)
good w >> src/shop/page.gleam
good w >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "no_tty git commit -qm 'fix: the pages' 2>&1 | grep -c 'The checklist of this commit'",
            )

          // Assert
          output
          |> should
          |> contain_string("0")
          |> or_fail_with("Expected: 0")
        },
      ),
      it(
        "says one time what to add when the checklist of two packages stops a commit",
        fn() {
          // Arrange
          let root = create_hooked_repository("m13")
          let _arranged =
            run_steps(
              root,
              "git checkout -qb feature
add_package two
ask_checklist AtEachCommit
(cd two && ask_checklist AtEachCommit)
good w >> src/shop/page.gleam
good w >> two/src/shop/page.gleam
git add src two",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "no_tty git commit -qm 'fix: the pages' 2>&1 | grep -c 'Checklist: done'",
            )

          // Assert
          output
          |> should
          |> contain_string("1")
          |> or_fail_with("Expected: 1")
        },
      ),
      it("names the package in a folder when CI will fail for a push", fn() {
        // Arrange
        let root = create_hooked_repository("pk15")
        let _arranged =
          run_steps(
            root,
            "create_remote ../test-hook-pk15-remote
git checkout -qb feature
add_package two
bad extra >> two/src/shop/page.gleam
git add two
git commit -qm 'fix: the page' --no-verify",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git push -q ../test-hook-pk15-remote feature 2>&1")

        // Assert
        output
        |> should
        |> contain_string("CI will fail for feature, for the package in two.")
        |> or_fail_with(
          "Expected: CI will fail for feature, for the package in two.",
        )
      }),
    ]),
    group("a new repository", [
      it("checks the message of the first commit of a repository", fn() {
        // Arrange
        let root = create_hooked_repository("f3")
        let _arranged =
          run_steps(
            root,
            "mv .git/dream_quality/%2F ../test-hook-f3-room
rm -rf .git
start_empty_repository main
gleam run --no-print-progress -m our_standards -- hook install > /dev/null
mkdir -p .git/dream_quality
mv ../test-hook-f3-room .git/dream_quality/%2F
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'WIP: first' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it("checks the files of the first commit of a repository", fn() {
        // Arrange
        let root = create_hooked_repository("f3b")
        let _arranged =
          run_steps(
            root,
            "mv .git/dream_quality/%2F ../test-hook-f3b-room
rm -rf .git
start_empty_repository main
gleam run --no-print-progress -m our_standards -- hook install > /dev/null
mkdir -p .git/dream_quality
mv ../test-hook-f3b-room .git/dream_quality/%2F
bad extra >> src/shop/page.gleam
git add -A",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'fix: first' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
    ]),
    group("no branch", [
      it("asks for no flag when Git checked out no branch", fn() {
        // Arrange
        let root = create_hooked_repository("d3")
        let _arranged =
          run_steps(
            root,
            "ask_branch_rule
git checkout -q --detach
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'fix: the page' 2>&1 | grep -c -e '--branch'",
          )

        // Assert
        output
        |> should
        |> contain_string("0")
        |> or_fail_with("Expected: 0")
      }),
      it(
        "stops a commit with a new problem when the repository has no base branch",
        fn() {
          // Arrange
          let root = create_hooked_repository("nb1")
          let _arranged =
            run_steps(
              root,
              "git branch -m feat/a
bad extra >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
            )

          // Assert
          output
          |> should
          |> contain_string("exit 1")
          |> or_fail_with("Expected: exit 1")
        },
      ),
      it(
        "says why each problem fails when the repository has no base branch",
        fn() {
          // Arrange
          let root = create_hooked_repository("nb2")
          let _arranged =
            run_steps(
              root,
              "git branch -m feat/a
bad extra >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm 'fix: the page' 2>&1")

          // Assert
          output
          |> should
          |> contain_string(
            "finds no branch main and no origin/main to compare with",
          )
          |> or_fail_with(
            "Expected: finds no branch main and no origin/main to compare with",
          )
        },
      ),
      it("checks the files when Git checked out no branch", fn() {
        // Arrange
        let root = create_hooked_repository("d1")
        let _arranged =
          run_steps(
            root,
            "ask_branch_rule
git checkout -q --detach
bad extra >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(
            root,
            "git commit -qm 'fix: the page' > /dev/null 2>&1; echo \"exit $?\"",
          )

        // Assert
        output
        |> should
        |> contain_string("exit 1")
        |> or_fail_with("Expected: exit 1")
      }),
      it(
        "says that the rules of the branch name did not run when Git checked out no branch",
        fn() {
          // Arrange
          let root = create_hooked_repository("d2")
          let _arranged =
            run_steps(
              root,
              "ask_branch_rule
git checkout -q --detach
good w >> src/shop/page.gleam
git add src",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git commit -qm 'fix: the page' 2>&1")

          // Assert
          output
          |> should
          |> contain_string("Git checked out no branch")
          |> or_fail_with("Expected: Git checked out no branch")
        },
      ),
      it("names the cause when it cannot read the branch of a rebase", fn() {
        // Arrange
        let root = create_hooked_repository("d4")
        let _arranged =
          run_steps(
            root,
            "ask_branch_rule
git checkout -q --detach
mkdir -p .git/rebase-merge/head-name
good w >> src/shop/page.gleam
git add src",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git commit -qm 'fix: the page' 2>&1")

        // Assert
        #(
          contains(output, "/rebase-merge/head-name: Is a directory"),
          contains(output, "Git checked out no branch"),
        )
        |> should
        |> be_equal(#(True, False))
        |> or_fail_with(
          "Expected the file that it cannot read, not a commit with no branch",
        )
      }),
    ]),
    group("a repository", [
      it("puts the baseline in a commit in a linked worktree", fn() {
        // Arrange
        let root = create_hooked_repository("r21")
        let _arranged =
          run_steps(
            root,
            "git worktree add -q ../test-hook-r21-tree -b tree
seed_seat \"$PWD/.git/worktrees/test-hook-r21-tree\" %2F ''
cd ../test-hook-r21-tree
good load > src/shop/cart.gleam; good save >> src/shop/cart.gleam
git commit -qam fix > /dev/null 2>&1",
          )

        // Act
        let #(_exit_code, output) =
          run_steps(root, "git show --name-only --format= HEAD")

        // Assert
        output
        |> should
        |> contain_string("standards_baseline/src/shop/cart.gleam.jsonl")
        |> or_fail_with(
          "Expected: standards_baseline/src/shop/cart.gleam.jsonl",
        )
      }),
      it(
        "puts the baseline in a commit of a package in a folder with a space",
        fn() {
          // Arrange
          let root = create_hooked_repository("r27")
          let _arranged =
            run_steps(
              root,
              "mkdir 'pkg one'
git mv dev src STANDARDS.md standards_baseline gleam.toml manifest.toml 'pkg one/'
mv build 'pkg one/build'
mv .gitignore 'pkg one/.gitignore'
git add -A
git commit -qm move --no-verify
rm -rf .git/dream_quality-hooks .git/hooks/pre-commit .git/hooks/post-commit .git/hooks/commit-msg .git/hooks/pre-push
(cd 'pkg one' && gleam run --no-print-progress -m our_standards -- hook install > /dev/null)
seed_seat \"$PWD/.git\" %2Fpkg%20one 'pkg one/'
git checkout -qb feature
{ good load; good save; } > 'pkg one/src/shop/cart.gleam'
cd 'pkg one/src'
git commit -qam sub > /dev/null 2>&1
cd ../..",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(root, "git show --name-only --format= HEAD")

          // Assert
          output
          |> should
          |> contain_string(
            "pkg one/standards_baseline/src/shop/cart.gleam.jsonl",
          )
          |> or_fail_with(
            "Expected: pkg one/standards_baseline/src/shop/cart.gleam.jsonl",
          )
        },
      ),
      it(
        "puts the baseline in a commit of a package in a folder with a quote and a letter outside ASCII",
        fn() {
          // Arrange
          let root = create_hooked_repository("r27b")
          let _arranged =
            run_steps(
              root,
              "mkdir \"pkg it's ü\"
git mv dev src STANDARDS.md standards_baseline gleam.toml manifest.toml \"pkg it's ü/\"
mv build \"pkg it's ü/build\"
mv .gitignore \"pkg it's ü/.gitignore\"
git add -A
git commit -qm move --no-verify
rm -rf .git/dream_quality-hooks .git/hooks/pre-commit .git/hooks/post-commit .git/hooks/commit-msg .git/hooks/pre-push
(cd \"pkg it's ü\" && gleam run --no-print-progress -m our_standards -- hook install > /dev/null)
git checkout -qb feature
{ good load; good save; } > \"pkg it's ü/src/shop/cart.gleam\"
cd \"pkg it's ü/src\"
git commit -qam sub > /dev/null 2>&1
cd ../..",
            )

          // Act
          let #(_exit_code, output) =
            run_steps(
              root,
              "git -c core.quotePath=false show --name-only --format= HEAD",
            )

          // Assert
          output
          |> should
          |> contain_string(
            "pkg it's ü/standards_baseline/src/shop/cart.gleam.jsonl",
          )
          |> or_fail_with(
            "Expected: pkg it's ü/standards_baseline/src/shop/cart.gleam.jsonl",
          )
        },
      ),
    ]),
  ])
}
