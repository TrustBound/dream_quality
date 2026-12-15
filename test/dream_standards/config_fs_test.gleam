//// Config discovery on the real filesystem: the repo root is the nearest
//// ancestor with a gleam.toml, one run one package, and a missing config
//// file is the default config. Fixtures live under build/test-config.

import dream_standards/internal/config
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/configs
import fixtures/packages
import gleam/dict

pub fn tests() -> TestSuite {
  describe("internal/config discovery", [
    it("finds the repo root as the nearest ancestor with a gleam.toml", fn() {
      let root = packages.package("root-walk")
      config.find_repo_root(root <> "/src/main.gleam")
      |> should
      |> be_equal(Ok(root))
      |> or_fail_with("Expected the package root, not the repo root")
    }),
    it("finds a directory target's own gleam.toml", fn() {
      // Act: the target is a directory and a package; discovery checks it
      // before its ancestors.
      let root = packages.package("self-root")
      config.find_repo_root(root)
      |> should
      |> be_equal(Ok(root))
      |> or_fail_with("Expected the target's own manifest to win")
    }),
    it("starts the ancestor walk at the current directory", fn() {
      // Act: a bare file name has no directory part, so the walk starts at
      // ".", which is the repo root and carries a gleam.toml.
      config.find_repo_root("gleam.toml")
      |> should
      |> be_equal(Ok("."))
      |> or_fail_with("Expected the current directory to be the root")
    }),
    it("reports no package when no ancestor has a gleam.toml", fn() {
      // Act: an absolute path under a directory that does not exist, with
      // no gleam.toml at / either.
      config.find_repo_root("/no-such-root-xyz/src/main.gleam")
      |> should
      |> be_equal(
        Error(config.NoPackage(path: "/no-such-root-xyz/src/main.gleam")),
      )
      |> or_fail_with("Expected the NoPackage error")
    }),
    it("treats the filesystem root as its own ancestor", fn() {
      // Act: /x.gleam has one directory part, the root itself.
      config.find_repo_root("/x.gleam")
      |> should
      |> be_equal(Error(config.NoPackage(path: "/x.gleam")))
      |> or_fail_with("Expected the NoPackage error at the root")
    }),
    it("reports an unreadable package manifest as an error", fn() {
      // Arrange: a directory with mode 000 makes every stat inside it fail
      // with permission denied, which is not "missing".
      let locked = packages.fixture_root <> "/locked"
      packages.locked_dir(locked)

      // Act
      let found = config.find_repo_root(locked <> "/src/main.gleam")

      // Assert: the ancestor walk reaches the locked directory and stops
      // with the stat failure, not "no package".
      packages.unlock(locked)
      packages.remove([locked])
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
      let root = packages.package("no-config-file")
      config.load(root)
      |> should
      |> be_equal(Ok(config.default()))
      |> or_fail_with("Expected the default config")
    }),
    it("parses the config file at the repo root", fn() {
      let root = packages.package("with-config-file")
      packages.write(
        root <> "/dream_standards.toml",
        "[standards]\npaths = [\"src\"]\n",
      )
      config.load(root)
      |> should
      |> be_equal(
        Ok(config.Config(
          paths: ["src"],
          exclude: [],
          warn_fails: False,
          departments: dict.new(),
          rules: dict.new(),
        )),
      )
      |> or_fail_with("Expected the configured paths")
    }),
    it("reports an unreadable config file", fn() {
      // Arrange: a directory where the config file should be cannot be read.
      let root = packages.unreadable_config_package("unreadable-config")

      // Act
      let loaded = config.load(root)

      // Assert
      loaded
      |> should
      |> be_equal(
        Error(config.Unreadable(
          path: root <> "/dream_standards.toml",
          detail: "Eisdir",
        )),
      )
      |> or_fail_with("Expected the directory-as-config read error")
    }),
    it("reports an unreadable config location as an error", fn() {
      // Arrange: a locked directory makes the exists check fail with
      // permission denied, which is not a missing file.
      let locked = packages.fixture_root <> "/locked-load"
      packages.locked_dir(locked)

      // Act
      let loaded = config.load(locked)

      // Assert: the stat failure is the error, not the default config.
      packages.unlock(locked)
      packages.remove([locked])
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
        discovered
        |> should
        |> be_equal(
          Ok(config.Discovery(root: ".", config: configs.repo_config())),
        )
        |> or_fail_with("Expected the repo's own config to be discovered")
      },
    ),
    it("discovers the package for one path", fn() {
      let root = packages.package("discover-one")
      config.discover([root <> "/src/main.gleam"])
      |> should
      |> be_equal(Ok(config.Discovery(root: root, config: config.default())))
      |> or_fail_with("Expected the package root")
    }),
    it("accepts several paths in the same package", fn() {
      let root = packages.package("discover-same")
      config.discover([root <> "/src/one.gleam", root <> "/src/two.gleam"])
      |> should
      |> be_equal(Ok(config.Discovery(root: root, config: config.default())))
      |> or_fail_with("Expected one package for both paths")
    }),
    it("rejects paths from different packages", fn() {
      let root_a = packages.package("discover-a")
      let root_b = packages.package("discover-b")
      let second = root_b <> "/src/main.gleam"
      config.discover([root_a <> "/src/main.gleam", second])
      |> should
      |> be_equal(Error(config.DifferentPackages(path: second)))
      |> or_fail_with("Expected the different-package error")
    }),
    it("lets command-line paths replace configured paths", fn() {
      let configured =
        config.resolve_paths(
          configs.parse_ok("[standards]\npaths = [\"src\"]\n"),
          [],
          "pkg",
        )
      let replaced =
        config.resolve_paths(
          configs.parse_ok("[standards]\npaths = [\"src\"]\n"),
          ["lib"],
          "pkg",
        )
      let rooted = config.resolve_paths(config.default(), [], "pkg")
      #(configured, replaced, rooted)
      |> should
      |> be_equal(#(["src"], ["lib"], ["pkg"]))
      |> or_fail_with(
        "Expected the configured paths, the command-line replacement, and the repo root",
      )
    }),
  ])
}
