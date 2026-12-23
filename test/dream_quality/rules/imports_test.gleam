//// The rules of the dependencies: Imports.DependencyLevels and
//// Imports.ForbiddenDevelopmentDependencies read gleam.toml. The levels and
//// the lists come from the team, so these tests use the packages of a shop.

import dream_quality.{create_texts_setting, set_texts}
import dream_quality/rules/imports.{
  allowed_dependencies, dependency_levels, forbidden_development_dependencies,
  no_git_dependencies, no_path_dependencies,
}
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/commands.{DependencyStandards, run_in_vm}
import fixtures/git_branches.{read_commit, run_git, start_branch}
import fixtures/init_folders.{save_nested}
import fixtures/projects.{create_pin_project}
import gleam/string.{contains, drop_end, repeat}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("the rules of the dependencies", [
    it("accepts both dependency tables on a checked out release", fn() {
      // Arrange
      let root = create_pin_project("pin-release")
      start_branch(root, "release/3.0.0")

      // Act
      let run = run_in_vm(arguments: [], standards: DependencyStandards(root))

      // Assert
      run.exit_code |> should |> be_equal(0) |> or_fail_with(run.output)
    }),
    it("checks the target of a feature PR into a release branch", fn() {
      // Arrange
      let root = create_pin_project("pin-feature")
      run_git(root, ["update-ref", "refs/remotes/origin/release/3.0.0", "HEAD"])
      let flags = [
        "check",
        "--branch=feature/driver",
        "--base=origin/release/3.0.0",
        "--pull-request=" <> root <> "/pr.json",
      ]

      // Act
      let run =
        run_in_vm(arguments: flags, standards: DependencyStandards(root))

      // Assert
      run.exit_code |> should |> be_equal(0) |> or_fail_with(run.output)
    }),
    it("rejects a release head when the PR base is only a commit", fn() {
      // Arrange
      let root = create_pin_project("pin-unknown")
      let flags = [
        "check",
        "--branch=release/3.0.0",
        "--base=" <> read_commit(root, "HEAD"),
        "--pull-request=" <> root <> "/pr.json",
      ]

      // Act
      let run =
        run_in_vm(arguments: flags, standards: DependencyStandards(root))

      // Assert
      #(run.exit_code, contains(run.output, "Imports.NoGitDependency"))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with(run.output)
    }),
    it("keeps a feature checkout strict even with a release base", fn() {
      // Arrange
      let root = create_pin_project("pin-feature-base")
      start_branch(root, "release/1.0.0")
      start_branch(root, "feature/release/1.0.0")

      // Act
      let run =
        run_in_vm(
          arguments: ["--base=release/1.0.0"],
          standards: DependencyStandards(root),
        )

      // Assert
      #(run.exit_code, contains(run.output, "Imports.NoGitDependency"))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with(run.output)
    }),
    it("requires Hex for a detached checkout without an explicit branch", fn() {
      // Arrange
      let root = create_pin_project("pin-detached")
      run_git(root, ["checkout", "--detach", "--quiet"])

      // Act
      let run = run_in_vm(arguments: [], standards: DependencyStandards(root))

      // Assert
      #(run.exit_code, contains(run.output, "Imports.NoGitDependency"))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with(run.output)
    }),
    it("rejects both pins on main", fn() {
      // Arrange
      let root = create_pin_project("pin-main")

      // Act
      let run = run_in_vm(arguments: [], standards: DependencyStandards(root))

      // Assert
      #(
        run.exit_code,
        contains(run.output, "driver in [dependencies] has a Git address"),
        contains(run.output, "checker in [dev-dependencies] has a Git address"),
      )
      |> should
      |> be_equal(#(1, True, True))
      |> or_fail_with(run.output)
    }),
    it("does not let a release head authorize its own PR into main", fn() {
      // Arrange
      let root = create_pin_project("pin-promote")
      let flags = [
        "check",
        "--branch=release/3.0.0",
        "--base=main",
        "--pull-request=" <> root <> "/pr.json",
      ]

      // Act
      let run =
        run_in_vm(arguments: flags, standards: DependencyStandards(root))

      // Assert
      #(run.exit_code, contains(run.output, "Imports.NoGitDependency"))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with(run.output)
    }),
    it(
      "rejects movable, missing and malformed pins alongside a valid one",
      fn() {
        // Arrange
        let root = create_pin_project("pin-bad")
        let sha = read_commit(root, "HEAD")
        let bad =
          "[dependencies]\n"
          <> "missing = { git = \"repo\" }\n"
          <> "short = { git = \"repo\", ref = \""
          <> drop_end(sha, 1)
          <> "\" }\n"
          <> "moving = { git = \"repo\", ref = \"main\" }\n"
          <> "tag = { git = \"repo\", ref = \"3.0.0\" }\n"
          <> "zero = { git = \"repo\", ref = \""
          <> repeat("0", 40)
          <> "\" }\n"
          <> "invalid = { git = \"repo\", ref = \""
          <> repeat("g", 40)
          <> "\" }\n"
          <> "badtype = { git = \"repo\", ref = 1 }\n"
          <> "empty = { git = \"\", ref = \""
          <> sha
          <> "\" }\n"
          <> "good = { git = \"repo\", ref = \""
          <> sha
          <> "\" }\n"
          <> "[dev-dependencies]\nlocal = { path = \"../local\" }\n"
          <> "dev = { git = \"repo\", ref = \"HEAD\" }\n"
        save_nested(root <> "/gleam.toml", bad)

        // Act
        let run =
          run_in_vm(
            arguments: ["--branch=release/3.0.0"],
            standards: DependencyStandards(root),
          )

        // Assert
        #(
          run.exit_code,
          contains(run.output, "Imports.NoGitDependency, 9 errors"),
          contains(run.output, "dev in [dev-dependencies] needs a Git address"),
          contains(run.output, "Imports.NoPathDependency"),
        )
        |> should
        |> be_equal(#(1, True, True, True))
        |> or_fail_with(run.output)
      },
    ),
    it("reports a broken dependency table on release branches", fn() {
      // Arrange
      let root = create_pin_project("pin-parse")
      save_nested(root <> "/gleam.toml", "dependencies = 1\n")

      // Act
      let run =
        run_in_vm(
          arguments: ["--branch=release/2.0.0"],
          standards: DependencyStandards(root),
        )

      // Assert
      #(run.exit_code, contains(run.output, "Imports.NoGitDependency"))
      |> should
      |> be_equal(#(1, True))
      |> or_fail_with(run.output)
    }),
    it("reports a dependency with a path", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money = { path = \"../shop_money\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_money = { path",
          message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a development dependency with a path", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dev-dependencies]\nshop_checks = { path = \"../shop_checks\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks = { path",
          message: "shop_checks in [dev-dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a path in the table with an underscore", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dev_dependencies]\nshop_checks = { path = \"../shop_checks\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks = { path",
          message: "shop_checks in [dev_dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a path under a header of its own", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies.shop_money]\npath = \"../shop_money\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies.shop_money]",
          message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("passes a dependency with a version", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a path in an inline table of dependencies on line 1", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\ndependencies = { shop_money = { path = \"../shop_money\" } }\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_web\"",
          message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a path in a dotted key at the header of the table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money.path = \"../shop_money\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies]",
          message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a path in a dotted key with no header on line 1", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\ndependencies.shop_money.path = \"../shop_money\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_web\"",
          message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it(
      "reports the real line of a path after a header in a multi-line string",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop_web\"\ndescription = \"\"\"\n[dependencies]\nshop_money = 1\n\"\"\"\n\n[dependencies]\nshop_money = { path = \"../shop_money\" }\n",
          )

        // Act
        let problems = run_rule(sample, no_path_dependencies())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "shop_money = { path",
            message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
          ),
        ])
        |> or_fail_with("Expected the problems of the dependencies")
      },
    ),
    it(
      "reports the real line of a path after a key in a multi-line string",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop_web\"\n\n[dependencies]\nnote = '''\nshop_money = 1\n'''\nshop_money = { path = \"../shop_money\" }\n",
          )

        // Act
        let problems = run_rule(sample, no_path_dependencies())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "shop_money = { path",
            message: "shop_money in [dependencies] has a path: a package on Hex depends only on Hex packages, so depend on a version from Hex",
          ),
        ])
        |> or_fail_with("Expected the problems of the dependencies")
      },
    ),
    it("passes a dependency whose name holds the word path", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nfilepath = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("passes a path that is not in a table of dependencies", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[tools.shop_money]\npath = \"../shop_money\"\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("does not call a Git dependency a path dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money = { git = \"https://example.com/shop_money.git\", ref = \"1a2b3c\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_path_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a dependency with a Git address", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money = { git = \"https://example.com/shop_money.git\", ref = \"1a2b3c\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_git_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_money = { git",
          message: "shop_money in [dependencies] has a Git address: a package on Hex depends only on Hex packages, so depend on a version from Hex",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("does not call a path dependency a Git dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\nshop_money = { path = \"../shop_money\" }\n",
        )

      // Act
      let problems = run_rule(sample, no_git_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a gleam.toml that it cannot read on line 1", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_web\n")

      // Act
      let problems = run_rule(sample, no_git_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name",
          message: "the rule cannot read gleam.toml, so it cannot check it: found \n where \" must be",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a gleam.toml that the list rule cannot read on line 1", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_web\n")

      // Act
      let problems = run_rule(sample, allowed_dependencies([]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name",
          message: "the rule cannot read gleam.toml, so it cannot check it: found \n where \" must be",
        ),
      ])
      |> or_fail_with("Expected the reason on line 1")
    }),
    it("reports dependencies that are not a table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\ndependencies = \"gleam_stdlib\"\n",
        )

      // Act
      let problems = run_rule(sample, no_git_dependencies())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name",
          message: "the rule cannot read gleam.toml, so it cannot check it: the value of dependencies in gleam.toml is String where Table must be",
        ),
      ])
      |> or_fail_with(
        "Expected the value of another type, not a package with no dependencies",
      )
    }),
    it(
      "reports development dependencies that are not a table to the list rule",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "name = \"shop_web\"\ndev-dependencies = 1\n",
          )

        // Act
        let problems = run_rule(sample, allowed_dependencies([]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "name",
            message: "the rule cannot read gleam.toml, so it cannot check it: the value of dev-dependencies in gleam.toml is Int where Table must be",
          ),
        ])
        |> or_fail_with(
          "Expected the value of another type, not a package with no dependencies",
        )
      },
    ),
    it(
      "reports a gleam.toml with no name to the rule of forbidden development dependencies",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "gleam.toml",
            source: "[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
          )

        // Act
        let problems =
          run_rule(
            sample,
            forbidden_development_dependencies(for_packages: get_forbidden()),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "[dev_dependencies]",
            message: "the rule cannot read gleam.toml, so it cannot check it: gleam.toml has no value at name",
          ),
        ])
        |> or_fail_with("Expected the missing name, not a package with no name")
      },
    ),
    it("reports a dependency that is not on the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\ngleam_stdlib = \">= 0.44.0 and < 2.0.0\"\nshop_tax = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems = run_rule(sample, allowed_dependencies(["gleam_stdlib"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_tax =",
          message: "shop_tax in [dependencies] is not on the list of allowed dependencies: remove it, or add it to the list of the rule",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports a development dependency that is not on the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dev-dependencies]\ngleeunit = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems = run_rule(sample, allowed_dependencies(["gleam_stdlib"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "gleeunit =",
          message: "gleeunit in [dev-dependencies] is not on the list of allowed dependencies: remove it, or add it to the list of the rule",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("passes the dependencies on the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\ngleam_stdlib = \">= 0.44.0 and < 2.0.0\"\n\n[dev-dependencies]\ngleeunit = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, allowed_dependencies(["gleam_stdlib", "gleeunit"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("reports each dependency for an empty list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_web\"\n\n[dependencies]\ngleam_stdlib = \">= 0.44.0 and < 2.0.0\"\nshop_tax = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems = run_rule(sample, allowed_dependencies([]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "gleam_stdlib =",
          message: "gleam_stdlib in [dependencies] is not on the list of allowed dependencies: remove it, or add it to the list of the rule",
        ),
        create_expected_problem(
          at: "shop_tax =",
          message: "shop_tax in [dependencies] is not on the list of allowed dependencies: remove it, or add it to the list of the rule",
        ),
      ])
      |> or_fail_with("Expected the problems of the dependencies")
    }),
    it("passes a dependency at a lower level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_money = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a lower level to pass")
    }),
    it("reports a dependency at the same level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_tax = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_tax = \">= 1.0.0 and < 2.0.0\"",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the same level to be reported")
    }),
    it("reports a dependency at a higher level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\nshop_web = \">= 1.0.0 and < 2.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_web =",
          message: "shop_money is at level 0 and depends on shop_web at level 2: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected a higher level to be reported")
    }),
    it("reports each dependency that is too high", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_web = \"1.0.0\"\nshop_money = \"1.0.0\"\nshop_tax = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_web =",
          message: "shop_cart is at level 1 and depends on shop_web at level 2: a package depends only on packages at a lower level",
        ),
        create_expected_problem(
          at: "shop_tax =",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected both high dependencies")
    }),
    it("passes a package that is on no level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_app\"\n\n[dependencies]\nshop_web = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an app to pass")
    }),
    it("passes a dependency that is on no level", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\ngleam_stdlib = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unknown dependency to pass")
    }),
    it("does not read the development dependencies for levels", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_web = \"1.0.0\"\n\n[dev-dependencies]\nshop_cart = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the development dependencies to have no level")
    }),
    it("puts a name on two levels at the lower one", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_money = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          dependency_levels(from_lowest: [
            ["shop_money"],
            ["shop_cart", "shop_money"],
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the lower level to count")
    }),
    it("finds the line of a dotted table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies.shop_tax]\npath = \"../shop_tax\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies.shop_tax]",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the header of the dotted table")
    }),
    it("finds the line of a quoted key", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\n\"shop_tax\" = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "\"shop_tax\" =",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line of the quoted key")
    }),
    it("finds the key with spaces around it", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[ dependencies ]\n  shop_tax   =   \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "  shop_tax   =",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line of the key")
    }),
    it("does not take a key of another table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dev_dependencies]\nshop_tax = \"1.0.0\"\n\n[dependencies]\nshop_tax = { path = \"../shop_tax\" }\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_tax = {",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the line in the table of dependencies")
    }),
    it("names line 1 for an inline table", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\ndependencies = { shop_tax = \"1.0.0\" }\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart\"",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected line 1 when no line names the key")
    }),
    it("names the header for a dotted key", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dependencies]\nshop_tax.version = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies]",
          message: "shop_cart is at level 1 and depends on shop_tax at level 1: a package depends only on packages at a lower level",
        ),
      ])
      |> or_fail_with("Expected the header when no line names the key alone")
    }),
    it("names line 1 when the file does not parse", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_cart\n")

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart",
          message: parse_message,
        ),
      ])
      |> or_fail_with("Expected the place of the parse error")
    }),
    it("reports a file with no name to the rule of levels", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "[dependencies]\nshop_web = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "[dependencies]",
          message: "the rule cannot read gleam.toml, so it cannot check it: gleam.toml has no value at name",
        ),
      ])
      |> or_fail_with("Expected the missing name, not a package on no level")
    }),
    it("passes a package that is not on the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an unlisted package to pass")
    }),
    it("reports a forbidden development dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected the forbidden dependency")
    }),
    it("reads the table with a hyphen", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev-dependencies]\nshop_lint = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected the table with a hyphen to be read")
    }),
    it("reads both tables of development dependencies", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev-dependencies]\nshop_lint = \"1.0.0\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected both tables")
    }),
    it("passes an allowed development dependency", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\ngleeunit = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an allowed dependency to pass")
    }),
    it("does not read the dependencies for the list", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected the dependencies to be left to the levels")
    }),
    it("joins two entries of one package", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\nshop_lint = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: [
            #("shop_money", ["shop_lint"]),
            #("shop_money", ["shop_checks"]),
          ]),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "shop_checks =",
          message: "shop_checks must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
        create_expected_problem(
          at: "shop_lint =",
          message: "shop_lint must not be a development dependency of shop_money: remove it, and check shop_money with it from a project of its own",
        ),
      ])
      |> or_fail_with("Expected both entries to count")
    }),
    it("names line 1 when the list cannot read the file", fn() {
      // Arrange
      let sample =
        create_sample(path: "gleam.toml", source: "name = \"shop_money\n")

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: get_forbidden()),
        )

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_money",
          message: parse_message,
        ),
      ])
      |> or_fail_with("Expected the place of the parse error")
    }),
    it("says that a key is there two times", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_cart\"\nname = \"shop_web\"\n",
        )

      // Act
      let problems =
        run_rule(sample, dependency_levels(from_lowest: get_levels()))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "name = \"shop_cart\"",
          message: "the rule cannot read gleam.toml, so it cannot check it: the key name is there two times",
        ),
      ])
      |> or_fail_with("Expected the reason of the parse error")
    }),
    it("forbids nothing for an entry with no colon", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "gleam.toml",
          source: "name = \"shop_money\"\n\n[dev_dependencies]\nshop_checks = \"1.0.0\"\n",
        )

      // Act
      let problems =
        run_rule(
          sample,
          forbidden_development_dependencies(for_packages: [])
            |> set_texts(
              setting: create_texts_setting(
                name: "forbidden",
                description: "",
                default: [],
              ),
              value: ["shop_money"],
            ),
        )

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected an entry with no list to forbid nothing")
    }),
  ])
}

const parse_message =
  "the rule cannot read gleam.toml, so it cannot check it: found \n where \" must be"

fn get_levels() -> List(List(String)) {
  [["shop_money"], ["shop_cart", "shop_tax"], ["shop_web"]]
}

fn get_forbidden() -> List(#(String, List(String))) {
  [#("shop_money", ["shop_checks", "shop_lint"])]
}
