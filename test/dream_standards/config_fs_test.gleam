//// Config discovery on the real filesystem: the repo root is the nearest
//// ancestor with a gleam.toml, one run one package, and a missing config
//// file is the default config. Fixtures live under build/test-config.

import dream_standards/internal/config
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/types.{type AssertionResult, AssertionFailed, AssertionOk}
import dream_test/unit.{describe, it}
import gleam/string
import simplifile

const fixture_root = "build/test-config"

/// Creates a directory, tolerating one that already exists.
fn ensure_directory(path: String) -> Nil {
  case simplifile.create_directory(path) {
    Ok(Nil) -> Nil
    Error(simplifile.Eexist) -> Nil
    Error(cause) -> panic as { simplifile.describe_error(cause) }
  }
}

/// Creates a package directory with a gleam.toml and returns its path.
fn make_package(name: String) -> String {
  ensure_directory(fixture_root)
  let root = fixture_root <> "/" <> name
  ensure_directory(root)
  let assert Ok(Nil) =
    simplifile.write(root <> "/gleam.toml", "name = \"" <> name <> "\"\n")
  ensure_directory(root <> "/src")
  root
}

fn all(
  checks: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case checks {
    [] -> Ok(AssertionOk)
    [first, ..rest] -> continue_all(first, rest)
  }
}

fn continue_all(
  first: Result(AssertionResult, String),
  rest: List(Result(AssertionResult, String)),
) -> Result(AssertionResult, String) {
  case first {
    Error(message) -> Error(message)
    // or_fail_with wraps a failed assertion in Ok, so the failure lives
    // inside the Ok: an AssertionFailed fails the test.
    Ok(AssertionFailed(failure)) -> Error(failure.message)
    Ok(_) -> all(rest)
  }
}

pub fn tests() -> TestSuite {
  describe("internal/config discovery", [
    it("finds the repo root as the nearest ancestor with a gleam.toml", fn() {
      // Arrange
      let root = make_package("root-walk")

      // Act
      let found = config.find_repo_root(root <> "/src/main.gleam")

      // Assert
      found
      |> should
      |> be_equal(Ok(root))
      |> or_fail_with("Expected the package root, not the repo root")
    }),
    it("finds a directory target's own gleam.toml", fn() {
      // Arrange
      let root = make_package("self-root")

      // Act: the target is a directory and a package; discovery checks it
      // before its ancestors.
      let found = config.find_repo_root(root)

      // Assert
      found
      |> should
      |> be_equal(Ok(root))
      |> or_fail_with("Expected the target's own manifest to win")
    }),
    it("starts the ancestor walk at the current directory", fn() {
      // Act: a bare file name has no directory part, so the walk starts at
      // ".", which is the repo root and carries a gleam.toml.
      let found = config.find_repo_root("gleam.toml")

      // Assert
      found
      |> should
      |> be_equal(Ok("."))
      |> or_fail_with("Expected the current directory to be the root")
    }),
    it("reports no package when no ancestor has a gleam.toml", fn() {
      // Act: an absolute path under a directory that does not exist, with
      // no gleam.toml at / either.
      let found = config.find_repo_root("/no-such-root-xyz/src/main.gleam")

      // Assert
      found
      |> should
      |> be_equal(
        Error(config.NoPackage(path: "/no-such-root-xyz/src/main.gleam")),
      )
      |> or_fail_with("Expected the NoPackage error")
    }),
    it("treats the filesystem root as its own ancestor", fn() {
      // Act: /x.gleam has one directory part, the root itself.
      let found = config.find_repo_root("/x.gleam")

      // Assert
      found
      |> should
      |> be_equal(Error(config.NoPackage(path: "/x.gleam")))
      |> or_fail_with("Expected the NoPackage error at the root")
    }),
    it("reports an unreadable package manifest as an error", fn() {
      // Arrange: a directory with mode 000 makes every stat inside it fail
      // with permission denied, which is not "missing".
      ensure_directory(fixture_root)
      let locked = fixture_root <> "/locked"
      let assert Ok(Nil) = simplifile.delete_all([locked])
      ensure_directory(locked)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let found = config.find_repo_root(locked <> "/src/main.gleam")

      // Assert: the ancestor walk reaches the locked directory and stops
      // with the stat failure, not "no package".
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([locked])
      found
      |> should
      |> be_equal(
        Error(config.Unreadable(
          path: locked <> "/src/gleam.toml",
          detail: "Eacces",
        )),
      )
      |> or_fail_with("Expected the manifest stat failure as the error")
    }),
    it("uses the default config when no config file exists", fn() {
      // Arrange
      let root = make_package("no-config-file")

      // Act
      let loaded = config.load(root)

      // Assert
      loaded
      |> should
      |> be_equal(Ok(config.default()))
      |> or_fail_with("Expected the default config")
    }),
    it("parses the config file at the repo root", fn() {
      // Arrange
      let root = make_package("with-config-file")
      let assert Ok(Nil) =
        simplifile.write(
          root <> "/dream_standards.toml",
          "[standards]\npaths = [\"src\"]\n",
        )

      // Act
      let loaded = config.load(root)

      // Assert
      case loaded {
        Ok(cfg) ->
          cfg.paths
          |> should
          |> be_equal(["src"])
          |> or_fail_with("Expected the configured paths")
        Error(cause) -> panic as { describe_error(cause) }
      }
    }),
    it("reports an unreadable config file", fn() {
      // Arrange: a directory where the config file should be cannot be read.
      let root = make_package("unreadable-config")
      let assert Ok(Nil) =
        simplifile.delete_all([root <> "/dream_standards.toml"])
      let assert Ok(Nil) =
        simplifile.create_directory(root <> "/dream_standards.toml")

      // Act
      let loaded = config.load(root)

      // Assert
      case loaded {
        Error(config.Unreadable(path:, detail:)) ->
          all([
            path
              |> should
              |> be_equal(root <> "/dream_standards.toml")
              |> or_fail_with("Expected the config path in the error"),
            string.starts_with(detail, "unreadable")
              |> should
              |> be_equal(False)
              |> or_fail_with("Expected a read error, not a description"),
          ])
        other -> panic as { describe_parsed(other) }
      }
    }),
    it("reports an unreadable config location as an error", fn() {
      // Arrange: a locked directory makes the exists check fail with
      // permission denied, which is not a missing file.
      ensure_directory(fixture_root)
      let locked = fixture_root <> "/locked-load"
      let assert Ok(Nil) = simplifile.delete_all([locked])
      ensure_directory(locked)
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o000)

      // Act
      let loaded = config.load(locked)

      // Assert: the stat failure is the error, not the default config.
      let assert Ok(Nil) = simplifile.set_permissions_octal(locked, 0o755)
      let assert Ok(Nil) = simplifile.delete_all([locked])
      loaded
      |> should
      |> be_equal(
        Error(config.Unreadable(
          path: locked <> "/dream_standards.toml",
          detail: "Eacces",
        )),
      )
      |> or_fail_with("Expected the config stat failure as the error")
    }),
    it(
      "discovers the current directory and loads its config when no paths are given",
      fn() {
        // Act
        let discovered = config.discover([])

        // Assert: the current directory is the package, and its
        // dream_standards.toml is loaded, not the default config. The repo's
        // config excludes the test fixtures, which the default leaves empty.
        case discovered {
          Ok(config.Discovery(root:, config:)) ->
            all([
              root
                |> should
                |> be_equal(".")
                |> or_fail_with("Expected the current directory as the root"),
              config.exclude
                |> should
                |> be_equal(["test/fixtures/**"])
                |> or_fail_with("Expected the repo's config to be loaded"),
            ])
          Error(cause) -> panic as { describe_error(cause) }
        }
      },
    ),
    it("discovers the package for one path", fn() {
      // Arrange
      let root = make_package("discover-one")

      // Act
      let discovered = config.discover([root <> "/src/main.gleam"])

      // Assert
      discovered
      |> should
      |> be_equal(Ok(config.Discovery(root: root, config: config.default())))
      |> or_fail_with("Expected the package root")
    }),
    it("accepts several paths in the same package", fn() {
      // Arrange
      let root = make_package("discover-same")

      // Act
      let discovered =
        config.discover([
          root <> "/src/one.gleam",
          root <> "/src/two.gleam",
        ])

      // Assert
      discovered
      |> should
      |> be_equal(Ok(config.Discovery(root: root, config: config.default())))
      |> or_fail_with("Expected one package for both paths")
    }),
    it("rejects paths from different packages", fn() {
      // Arrange
      let root_a = make_package("discover-a")
      let root_b = make_package("discover-b")
      let second = root_b <> "/src/main.gleam"

      // Act
      let discovered = config.discover([root_a <> "/src/main.gleam", second])

      // Assert
      discovered
      |> should
      |> be_equal(Error(config.DifferentPackages(path: second)))
      |> or_fail_with("Expected the different-package error")
    }),
    it("lets command-line paths replace configured paths", fn() {
      // Arrange
      let assert Ok(cfg) = config.parse("[standards]\npaths = [\"src\"]\n")

      // Act
      let configured = config.resolve_paths(cfg, [], "pkg")
      let replaced = config.resolve_paths(cfg, ["lib"], "pkg")
      let rooted = config.resolve_paths(config.default(), [], "pkg")

      // Assert
      all([
        configured
          |> should
          |> be_equal(["src"])
          |> or_fail_with("Expected the configured paths"),
        replaced
          |> should
          |> be_equal(["lib"])
          |> or_fail_with("Expected the command-line paths to win"),
        rooted
          |> should
          |> be_equal(["pkg"])
          |> or_fail_with("Expected the repo root when nothing is configured"),
      ])
    }),
  ])
}

fn describe_parsed(
  parsed: Result(config.Config, config.ConfigError),
) -> String {
  case parsed {
    Ok(_) -> "unexpected ok"
    Error(cause) -> describe_error(cause)
  }
}

fn describe_error(error: config.ConfigError) -> String {
  case error {
    config.Unreadable(path:, detail:) -> "unreadable " <> path <> ": " <> detail
    config.Unparseable(path:, detail:) ->
      "unparseable " <> path <> ": " <> detail
    config.UnknownKey(key:) -> "unknown key " <> key
    config.UnknownRule(name:) -> "unknown rule " <> name
    config.UnknownDepartment(name:) -> "unknown department " <> name
    config.InvalidSeverity(value:) -> "invalid severity " <> value
    config.WrongType(key:, expected:) -> key <> " should be " <> expected
    config.NoPackage(path:) -> "no package at " <> path
    config.DifferentPackages(path:) -> "different package at " <> path
  }
}
