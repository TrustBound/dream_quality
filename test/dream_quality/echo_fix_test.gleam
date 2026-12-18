//// The unsafe fix of Lint.NoEcho, for each form of `echo`, and attacked
//// with places where removing `echo` alone would be wrong.

import dream_quality.{type ProblemFix, type Safety, Unsafe}
import dream_quality/rules/code.{no_echo}
import dream_quality/sample.{
  type SampleError, create_sample, get_fixed_source, get_fixes, run_rule,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import gleam/list.{length, map}
import gleam/result.{try}

const path = "src/shop.gleam"

pub fn tests() -> TestSuite {
  describe("the fix of Lint.NoEcho", [
    it("keeps the value of echo x", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  echo x\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x\n}\n"))
      |> or_fail_with("Expected x")
    }),
    it("keeps the value before x |> echo", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  x |> echo\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x\n}\n"))
      |> or_fail_with("Expected x without the pipe")
    }),
    it("removes the label of echo x as a label", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  echo x as \"total\"\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x\n}\n"))
      |> or_fail_with("Expected x without its label")
    }),
    it("removes the label of a piped echo", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  x |> echo as \"total\"\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x\n}\n"))
      |> or_fail_with("Expected x without the pipe and the label")
    }),
    it("keeps the rest of a pipe around echo", fn() {
      // Arrange
      let source =
        "pub fn get(x: Int) -> Int {\n  x\n  |> echo\n  |> add(1)\n}\n\nfn add(a: Int, b: Int) -> Int {\n  a + b\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "pub fn get(x: Int) -> Int {\n  x\n  |> add(1)\n}\n\nfn add(a: Int, b: Int) -> Int {\n  a + b\n}\n",
      ))
      |> or_fail_with("Expected the pipe to add")
    }),
    it("keeps the value in a let", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  let y = echo x\n  y\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  let y = x\n  y\n}\n"))
      |> or_fail_with("Expected let y = x")
    }),
    it("removes a statement of echo and a variable that is not used", fn() {
      // Arrange
      let source =
        "pub fn get(prices: List(Int)) -> Int {\n  echo prices\n  0\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(prices: List(Int)) -> Int {\n  \n  0\n}\n"))
      |> or_fail_with("Expected no unused value left, which Gleam warns about")
    }),
    it("keeps a call in a statement that is not used", fn() {
      // Arrange
      let source =
        "pub fn get() -> Int {\n  echo save()\n  0\n}\n\nfn save() -> Nil {\n  Nil\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok(
        "pub fn get() -> Int {\n  save()\n  0\n}\n\nfn save() -> Nil {\n  Nil\n}\n",
      ))
      |> or_fail_with("Expected the call to stay, as it can do work")
    }),
    it("gives no fix for a tuple in a statement that is not used", fn() {
      // Arrange
      let source = "pub fn get(a: Int) -> Int {\n  echo #(a, a)\n  0\n}\n"

      // Act
      let count = count_fixes(source)

      // Assert
      count
      |> should
      |> be_equal(Ok(0))
      |> or_fail_with("Expected no fix that leaves an unused value")
    }),
    it("gives no fix when a comment is in the bytes that go", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  echo // look\n  x\n}\n"

      // Act
      let count = count_fixes(source)

      // Assert
      count
      |> should
      |> be_equal(Ok(0))
      |> or_fail_with("Expected the comment to stay")
    }),
    it("removes a label whose text has the two slashes of a link", fn() {
      // Arrange
      let source =
        "pub fn get(x: Int) -> Int {\n  echo x as \"see https://shop.test\"\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x\n}\n"))
      |> or_fail_with(
        "Expected the slashes in a string not to count as a comment",
      )
    }),
    it("keeps a comment that starts where the bytes that go end", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  echo x // the total\n}\n"

      // Act
      let fixed = fix(source)

      // Assert
      fixed
      |> should
      |> be_equal(Ok("pub fn get(x: Int) -> Int {\n  x // the total\n}\n"))
      |> or_fail_with("Expected the comment after the value to stay")
    }),
    it("makes the fix unsafe because the compiled code changes", fn() {
      // Arrange
      let source = "pub fn get(x: Int) -> Int {\n  echo x\n}\n"

      // Act
      let safety =
        run_rule(create_sample(path:, source:), no_echo())
        |> result.map(get_fixes)
        |> result.map(map(_, get_safety))

      // Assert
      safety
      |> should
      |> be_equal(Ok([Unsafe(because: "the compiled code changes")]))
      |> or_fail_with("Expected the reason of the unsafe fix")
    }),
  ])
}

fn get_safety(fix: ProblemFix) -> Safety {
  fix.fix.safety
}

fn fix(source: String) -> Result(String, SampleError) {
  run_rule(create_sample(path:, source:), no_echo())
  |> try(get_fixed_source(_, path:))
}

fn count_fixes(source: String) -> Result(Int, SampleError) {
  run_rule(create_sample(path:, source:), no_echo())
  |> result.map(get_fixes)
  |> result.map(length)
}
