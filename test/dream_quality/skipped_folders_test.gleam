//// The folders of outputs and dependencies: no search for files reads
//// in them, outside the source folders of the package. A Gleam rule, an
//// Erlang rule and a text rule each get the same files.

import dream_quality.{type Problem}
import dream_quality/command.{run_standards}
import dream_quality/result.{type Diagnostic, get_diagnostics, get_problems}
import dream_quality/rules/erlang.{no_anonymous_fun}
import dream_quality/standards.{type Standards, set_paths, set_root}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/packages.{create_link}
import fixtures/projects.{create_package_with}
import fixtures/rule_sets.{create_standards_with}
import fixtures/rules.{line_rule}
import fixtures/text_rules.{whole_text_rule}
import gleam/list.{filter, map, sort, unique}
import gleam/string.{compare, drop_start, length, starts_with}
import simplifile.{set_permissions_octal}

pub fn tests() -> TestSuite {
  describe("the folders that the tool never reads", [
    group("the folders of outputs and dependencies", [
      it("a Gleam rule never reads a module in any of them at the root", fn() {
        // Arrange
        let root =
          create_package_with("skip-root-gleam", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("build/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("ebin/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("gen/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("_build/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("deps/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("node_modules/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #(".git/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
          ])

        // Act
        let paths =
          create_standards_with([line_rule(1)])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["src/app.gleam"])
        |> or_fail_with("Expected only the files of the package")
      }),
      it(
        "a Gleam rule never reads a module in any of them deep in the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-deep-gleam", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/web/build/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/web/ebin/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/web/gen/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/web/_build/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/web/deps/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #(
                "priv/web/node_modules/y.gleam",
                "pub fn f() -> Int {\n  1\n}\n",
              ),
              #("priv/web/.git/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/ebin/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/gen/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/_build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/deps/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #(
                "examples/node_modules/z.gleam",
                "pub fn f() -> Int {\n  1\n}\n",
              ),
              #("examples/.git/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.gleam"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule never reads an Erlang file in any of them at the root",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-root-erl", [
              #(
                "src/app.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "build/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "ebin/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "gen/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "_build/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "deps/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "node_modules/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                ".git/x/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.erl"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule never reads an Erlang file in any of them deep in the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-deep-erl", [
              #(
                "src/app.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/build/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/ebin/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/gen/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/_build/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/deps/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/node_modules/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/web/.git/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/build/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/ebin/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/gen/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/_build/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/deps/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/node_modules/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/.git/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.erl"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it("a text rule never reads a text in any of them at the root", fn() {
        // Arrange
        let root =
          create_package_with("skip-root-md", [
            #("src/app.md", "a\n"),
            #("build/x/y.md", "a\n"),
            #("ebin/x/y.md", "a\n"),
            #("gen/x/y.md", "a\n"),
            #("_build/x/y.md", "a\n"),
            #("deps/x/y.md", "a\n"),
            #("node_modules/x/y.md", "a\n"),
            #(".git/x/y.md", "a\n"),
          ])

        // Act
        let paths =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["src/app.md"])
        |> or_fail_with("Expected only the files of the package")
      }),
      it(
        "a text rule never reads a text in any of them deep in the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-deep-md", [
              #("src/app.md", "a\n"),
              #("priv/web/build/y.md", "a\n"),
              #("priv/web/ebin/y.md", "a\n"),
              #("priv/web/gen/y.md", "a\n"),
              #("priv/web/_build/y.md", "a\n"),
              #("priv/web/deps/y.md", "a\n"),
              #("priv/web/node_modules/y.md", "a\n"),
              #("priv/web/.git/y.md", "a\n"),
              #("examples/build/z.md", "a\n"),
              #("examples/ebin/z.md", "a\n"),
              #("examples/gen/z.md", "a\n"),
              #("examples/_build/z.md", "a\n"),
              #("examples/deps/z.md", "a\n"),
              #("examples/node_modules/z.md", "a\n"),
              #("examples/.git/z.md", "a\n"),
            ])

          // Act
          let paths =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.md"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
    ]),
    group("the source folders", [
      it(
        "a Gleam rule reads a module in a folder with one of the names under src, test or dev",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-src-gleam", [
              #("src/app/build/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/ebin/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/gen/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/_build/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/deps/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/node_modules/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("test/build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("test/deps/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("dev/node_modules/w.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal([
            "dev/node_modules/w.gleam",
            "src/app/_build/y.gleam",
            "src/app/build/y.gleam",
            "src/app/deps/y.gleam",
            "src/app/ebin/y.gleam",
            "src/app/gen/y.gleam",
            "src/app/node_modules/y.gleam",
            "test/build/z.gleam",
            "test/deps/z.gleam",
          ])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a Gleam rule reads the source folders of a package inside the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-nested-gleam", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("examples/demo/gleam.toml", "name = \"demo\"\n"),
              #(
                "examples/demo/src/gen/y.gleam",
                "pub fn f() -> Int {\n  1\n}\n",
              ),
              #("examples/demo/build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["examples/demo/src/gen/y.gleam", "src/app.gleam"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a Gleam rule never reads a module under a folder named src with no gleam.toml beside it",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-fake-gleam", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("priv/src/gen/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.gleam"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule reads an Erlang file in a folder with one of the names under src, test or dev",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-src-erl", [
              #(
                "src/app/build/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "src/app/ebin/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "src/app/gen/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "src/app/_build/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "src/app/deps/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "src/app/node_modules/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "test/build/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "test/deps/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "dev/node_modules/w.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal([
            "dev/node_modules/w.erl",
            "src/app/_build/y.erl",
            "src/app/build/y.erl",
            "src/app/deps/y.erl",
            "src/app/ebin/y.erl",
            "src/app/gen/y.erl",
            "src/app/node_modules/y.erl",
            "test/build/z.erl",
            "test/deps/z.erl",
          ])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule reads the source folders of a package inside the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-nested-erl", [
              #(
                "src/app.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #("examples/demo/gleam.toml", "name = \"demo\"\n"),
              #(
                "examples/demo/src/gen/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "examples/demo/build/z.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["examples/demo/src/gen/y.erl", "src/app.erl"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule never reads an Erlang file under a folder named src with no gleam.toml beside it",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-fake-erl", [
              #(
                "src/app.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "priv/src/gen/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.erl"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a text rule reads a text in a folder with one of the names under src, test or dev",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-src-md", [
              #("src/app/build/y.md", "a\n"),
              #("src/app/ebin/y.md", "a\n"),
              #("src/app/gen/y.md", "a\n"),
              #("src/app/_build/y.md", "a\n"),
              #("src/app/deps/y.md", "a\n"),
              #("src/app/node_modules/y.md", "a\n"),
              #("test/build/z.md", "a\n"),
              #("test/deps/z.md", "a\n"),
              #("dev/node_modules/w.md", "a\n"),
            ])

          // Act
          let paths =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal([
            "dev/node_modules/w.md",
            "src/app/_build/y.md",
            "src/app/build/y.md",
            "src/app/deps/y.md",
            "src/app/ebin/y.md",
            "src/app/gen/y.md",
            "src/app/node_modules/y.md",
            "test/build/z.md",
            "test/deps/z.md",
          ])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a text rule reads the source folders of a package inside the package",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-nested-md", [
              #("src/app.md", "a\n"),
              #("examples/demo/gleam.toml", "name = \"demo\"\n"),
              #("examples/demo/src/gen/y.md", "a\n"),
              #("examples/demo/build/z.md", "a\n"),
            ])

          // Act
          let paths =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["examples/demo/src/gen/y.md", "src/app.md"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a text rule never reads a text under a folder named src with no gleam.toml beside it",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-fake-md", [
              #("src/app.md", "a\n"),
              #("priv/src/gen/y.md", "a\n"),
            ])

          // Act
          let paths =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.md"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
    ]),
    group("the named paths", [
      it("reads a folder of a dependency that set_paths names", fn() {
        // Arrange
        let root =
          create_package_with("skip-named", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("node_modules/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
          ])

        // Act
        let paths =
          create_standards_with([line_rule(1)])
          |> set_paths(["node_modules/x"])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["node_modules/x/y.gleam"])
        |> or_fail_with("Expected the named folder to be read")
      }),
      it(
        "skips the folders of the list below a path that set_paths names",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-named-below", [
              #("node_modules/x/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/x/build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/x/deps/w.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> set_paths(["node_modules/x"])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["node_modules/x/y.gleam"])
          |> or_fail_with(
            "Expected the folders of the list skipped below the path",
          )
        },
      ),
      it(
        "says that the tool never reads a text that a rule names in a folder of the list",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-named-text", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/x/a.md", "a\n"),
            ])

          // Act
          let messages =
            create_standards_with([whole_text_rule(["node_modules/x/a.md"])])
            |> get_diagnostic_messages(root)

          // Assert
          messages
          |> should
          |> be_equal([
            "node_modules/x/a.md: the tool never reads the folders of outputs and dependencies, such as node_modules, and Test.Whole reads this file: move the file, or change the paths of the rule",
          ])
          |> or_fail_with("Expected the diagnostic that names the folder")
        },
      ),
      it(
        "reads a named folder of a dependency with a Gleam, an Erlang and a text rule",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-named-kinds", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/y/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/y/m.erl", "-module(m).\nf() -> fun() -> 1 end.\n"),
              #("node_modules/y/a.md", "a\n"),
              #("node_modules/y/build/z.md", "z\n"),
              #(
                "node_modules/y/build/z.erl",
                "-module(z).\nf() -> fun() -> 1 end.\n",
              ),
              #("node_modules/w/b.md", "b\n"),
            ])

          // Act
          let paths =
            create_standards_with([
              line_rule(1),
              no_anonymous_fun(),
              whole_text_rule(["**/*.md"]),
            ])
            |> set_paths(["node_modules/y"])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal([
            "node_modules/y/a.md", "node_modules/y/m.erl",
            "node_modules/y/y.gleam",
          ])
          |> or_fail_with("Expected each kind of rule to read the named folder")
        },
      ),
      it("reads a named file of a dependency with an Erlang rule", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-file", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("deps/y/m.erl", "-module(m).\nf() -> fun() -> 1 end.\n"),
            #("deps/y/n.erl", "-module(n).\nf() -> fun() -> 1 end.\n"),
          ])

        // Act
        let paths =
          create_standards_with([no_anonymous_fun()])
          |> set_paths(["deps/y/m.erl"])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["deps/y/m.erl"])
        |> or_fail_with("Expected the named file and no other")
      }),
      it(
        "reads the folders of the list under a source folder that set_paths names",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-named-src", [
              #("src/app/gen/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("src/app/build/z.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> set_paths(["src/app"])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app/build/z.gleam", "src/app/gen/y.gleam"])
          |> or_fail_with("Expected the code under the source folder")
        },
      ),
      it("reports a named text in a folder that it cannot read", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-locked", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("deps/y/m.md", "m\n"),
          ])
        set_permissions(root <> "/deps/y", 0o000)

        // Act
        let messages =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_paths(["deps/y/m.md"])
          |> get_diagnostic_messages(root)
        set_permissions(root <> "/deps/y", 0o755)

        // Assert
        messages
        |> should
        |> be_equal(["deps/y/m.md: could not read: Permission denied"])
        |> or_fail_with("Expected the named text that it cannot read")
      }),
      it("reads nothing for a named text that is not there", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-absent", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("deps/y/m.md", "m\n"),
          ])

        // Act
        let paths =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_paths(["deps/y/none.md"])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no text for a path that is not there")
      }),
      it("reports a named folder whose place it cannot check", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-loop-folder", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("lib/src/build/a.md", "a\n"),
          ])
        create_link(target: "gleam.toml", at: root <> "/lib/gleam.toml")

        // Act
        let messages =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_paths(["lib/src/build"])
          |> get_diagnostic_messages(root)

        // Assert
        messages
        |> should
        |> be_equal([
          "lib/gleam.toml: could not read: Too many levels of symbolic links",
        ])
        |> or_fail_with("Expected the gleam.toml that it cannot check")
      }),
      it("reports a named file whose place it cannot check", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-loop-file", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("lib/src/build/a.md", "a\n"),
          ])
        create_link(target: "gleam.toml", at: root <> "/lib/gleam.toml")

        // Act
        let messages =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> set_paths(["lib/src/build/a.md"])
          |> get_diagnostic_messages(root)

        // Assert
        messages
        |> should
        |> be_equal([
          "lib/gleam.toml: could not read: Too many levels of symbolic links",
        ])
        |> or_fail_with("Expected the gleam.toml that it cannot check")
      }),
      it("reports a link to a text that the walk cannot check", fn() {
        // Arrange
        let root =
          create_package_with("skip-locked-link", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("secret/b.md", "b\n"),
            #("docs/a.md", "a\n"),
          ])
        create_link(target: "../secret/b.md", at: root <> "/docs/b.md")
        set_permissions(root <> "/secret", 0o000)

        // Act
        let messages =
          create_standards_with([whole_text_rule(["**/*.md"])])
          |> get_diagnostic_messages(root)
        set_permissions(root <> "/secret", 0o755)

        // Assert
        messages
        |> should
        |> be_equal(["docs/b.md: could not read: Permission denied"])
        |> or_fail_with(
          "Expected the link that the walk cannot check, not a link to nothing",
        )
      }),
      it(
        "reports a gleam.toml that the walk of texts cannot check, and walks on",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-locked-root", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("docs/a.md", "a\n"),
              #("locked/src/b.md", "b\n"),
            ])
          set_permissions(root <> "/locked", 0o444)

          // Act
          let messages =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_diagnostic_messages(root)
          set_permissions(root <> "/locked", 0o755)

          // Assert
          messages
          |> should
          |> be_equal([
            "locked/gleam.toml: could not read: Permission denied",
            "locked/src: could not read: Permission denied",
          ])
          |> or_fail_with("Expected the diagnostic of the root check")
        },
      ),
      it(
        "names the folder that it cannot look in for a text that a rule names",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-named-parent", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("docs/b.md", "# B\n"),
            ])
          let docs = root <> "/docs"
          let assert Ok(Nil) = simplifile.set_permissions_octal(docs, 0o000)

          // Act
          let messages =
            create_standards_with([whole_text_rule(["docs/src/a.md"])])
            |> get_diagnostic_messages(root)
          let assert Ok(Nil) = simplifile.set_permissions_octal(docs, 0o755)

          // Assert
          messages
          |> should
          |> be_equal([
            "docs/src/a.md: the tool cannot check "
            <> root
            <> "/docs/gleam.toml to tell whether it reads this file: Permission denied",
          ])
          |> or_fail_with("Expected the folder and the cause")
        },
      ),
      it("says that a missing text that a rule names is missing", fn() {
        // Arrange
        let root =
          create_package_with("skip-named-missing", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
          ])

        // Act
        let messages =
          create_standards_with([whole_text_rule(["docs/a.md"])])
          |> get_diagnostic_messages(root)

        // Assert
        messages
        |> should
        |> be_equal([
          "docs/a.md: no such file, and Test.Whole reads it: add the file, or change the paths of the rule",
        ])
        |> or_fail_with("Expected the diagnostic of a missing file")
      }),
    ]),
    group("links", [
      it(
        "a Gleam rule never reads a folder of a dependency that a link in src points to",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-link-gleam", [
              #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
              #("node_modules/lib/y.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            ])
          create_link(target: "../node_modules/lib", at: root <> "/src/lib")

          // Act
          let paths =
            create_standards_with([line_rule(1)])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.gleam"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "an Erlang rule never reads a folder of a dependency that a link in src points to",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-link-erl", [
              #(
                "src/app.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
              #(
                "node_modules/lib/y.erl",
                "-module(x).\n-export([f/0]).\nf() -> fun() -> 1 end.\n",
              ),
            ])
          create_link(target: "../node_modules/lib", at: root <> "/src/lib")

          // Act
          let paths =
            create_standards_with([no_anonymous_fun()])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.erl"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
      it(
        "a text rule never reads a folder of a dependency that a link in src points to",
        fn() {
          // Arrange
          let root =
            create_package_with("skip-link-md", [
              #("src/app.md", "a\n"),
              #("node_modules/lib/y.md", "a\n"),
            ])
          create_link(target: "../node_modules/lib", at: root <> "/src/lib")

          // Act
          let paths =
            create_standards_with([whole_text_rule(["**/*.md"])])
            |> get_problem_paths(root)

          // Assert
          paths
          |> should
          |> be_equal(["src/app.md"])
          |> or_fail_with("Expected only the files of the package")
        },
      ),
    ]),
    group("the names that are files", [
      it("reads a text file whose name is one of the folders", fn() {
        // Arrange
        let root =
          create_package_with("skip-file-name", [
            #("src/app.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("build", "a\n"),
            #("deps", "a\n"),
          ])

        // Act
        let paths =
          create_standards_with([whole_text_rule(["build", "deps"])])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["build", "deps"])
        |> or_fail_with("Expected the files named build and deps to be read")
      }),
      it("reads a module whose name is one of the folders", fn() {
        // Arrange
        let root =
          create_package_with("skip-module-name", [
            #("src/build.gleam", "pub fn f() -> Int {\n  1\n}\n"),
            #("src/app/gen.gleam", "pub fn f() -> Int {\n  1\n}\n"),
          ])

        // Act
        let paths =
          create_standards_with([line_rule(1)])
          |> get_problem_paths(root)

        // Assert
        paths
        |> should
        |> be_equal(["src/app/gen.gleam", "src/build.gleam"])
        |> or_fail_with("Expected the modules named build and gen to be read")
      }),
    ]),
  ])
}

/// The paths of the problems of a run, relative to the root, each one
/// time and in order.
fn get_problem_paths(standards: Standards, root: String) -> List(String) {
  standards
  |> set_root(root)
  |> run_standards
  |> get_problems
  |> map(get_problem_path(_, root))
  |> unique
  |> sort(compare)
}

fn get_problem_path(problem: Problem, root: String) -> String {
  drop_root(problem.path, root)
}

/// The diagnostics of a run as path and message, without the diagnostics
/// of other files.
fn get_diagnostic_messages(standards: Standards, root: String) -> List(String) {
  standards
  |> set_root(root)
  |> run_standards
  |> get_diagnostics
  |> map(get_diagnostic_message(_, root))
  |> filter(is_text_diagnostic)
}

fn get_diagnostic_message(diagnostic: Diagnostic, root: String) -> String {
  drop_root(diagnostic.path, root) <> ": " <> diagnostic.message
}

fn is_text_diagnostic(message: String) -> Bool {
  starts_with(message, "node_modules/") || is_other_text_diagnostic(message)
}

fn is_other_text_diagnostic(message: String) -> Bool {
  is_docs_or_locked(message) || is_named_folder(message)
}

fn is_named_folder(message: String) -> Bool {
  starts_with(message, "deps/") || starts_with(message, "lib/")
}

fn is_docs_or_locked(message: String) -> Bool {
  starts_with(message, "docs/") || starts_with(message, "locked/")
}

fn set_permissions(path: String, mode: Int) -> Nil {
  let assert Ok(Nil) = set_permissions_octal(path, mode)
  Nil
}

fn drop_root(path: String, root: String) -> String {
  case starts_with(path, root <> "/") {
    True -> drop_start(path, length(root) + 1)
    False -> path
  }
}
