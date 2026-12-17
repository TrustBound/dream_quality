//// The rule Naming.BannedWords: no name has a banned word.

import dream_quality
import dream_quality/rules/names.{banned_words}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/snapshots
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("Naming.BannedWords", [
    it("reports a banned word in a function name", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub fn read_req(body: String) -> String {", "  body", "}"],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub fn read_req",
          message: "the name read_req has the word req, which your standards ban: rename it",
        ),
      ])
      |> or_fail_with("Expected req to be reported")
    }),
    it("reports a banned word in a type name in camel case", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: ["pub type ReqBody {", "  ReqBody(text: String)", "}"],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "pub type ReqBody",
          message: "the name ReqBody has the word req, which your standards ban: rename it",
        ),
      ])
      |> or_fail_with("Expected the camel case word to be reported")
    }),
    it("reports a banned word in a variable", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn read(body: String) -> String {",
            "  let ctx = body",
            "  ctx",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "ctx = body",
          message: "the name ctx has the word ctx, which your standards ban: rename it",
        ),
      ])
      |> or_fail_with("Expected the variable to be reported")
    }),
    it("accepts a word that only starts with a banned word", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn read_request(body: String) -> String {",
            "  body",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a whole word to be needed")
    }),
    it("accepts a banned word in a name that the code only uses", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "import web",
            "",
            "pub fn read(body: String) -> String {",
            "  web.parse_req(body)",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected a name from another module to pass")
    }),
    it("checks each name that a pattern gives", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn read(items: List(Int), pair: #(Int, Int), data: BitArray) -> Int {",
            "  let #(ctx_a, _) = pair",
            "  let [ctx_b, ..ctx_c] = items",
            "  let assert <<ctx_d:int>> = data",
            "  case items {",
            "    [1] -> 0",
            "    [_ as ctx_e] -> ctx_e",
            "    _ -> 0",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "ctx_a",
          message: "the name ctx_a has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "ctx_b",
          message: "the name ctx_b has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "ctx_c",
          message: "the name ctx_c has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "ctx_d",
          message: "the name ctx_d has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "_ as ctx_e",
          message: "the name ctx_e has the word ctx, which your standards ban: rename it",
        ),
      ])
      |> or_fail_with("Expected each name of a pattern to be checked")
    }),
    it("checks the names of a constructor pattern and of a text pattern", fn() {
      // Arrange
      let sample =
        snapshots.create_kit_sample_with(
          name: "shop",
          kind: dream_quality.Source,
          lines: [
            "pub fn read(text: String, user: User) -> String {",
            "  let User(name: ctx_name, ctx_id:) = user",
            "  case text {",
            "    \"ctx\" <> ctx_rest -> ctx_rest",
            "    _ -> text",
            "  }",
            "}",
          ],
        )

      // Act
      let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "ctx_name",
          message: "the name ctx_name has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "ctx_id:",
          message: "the name ctx_id has the word ctx, which your standards ban: rename it",
        ),
        create_expected_problem(
          at: "\"ctx\" <> ctx_rest",
          message: "the name ctx_rest has the word ctx, which your standards ban: rename it",
        ),
      ])
      |> or_fail_with(
        "Expected the names in a constructor and after a text to be checked",
      )
    }),
    it(
      "checks the names of use, of an anonymous function and of a discarded parameter",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "pub fn read(_ctx: Int) -> Int {",
              "  use ctx_value <- run",
              "  map([1], fn(ctx_item) { ctx_item })",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn read",
            message: "the name _ctx has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "ctx_value",
            message: "the name ctx_value has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "fn(ctx_item)",
            message: "the name ctx_item has the word ctx, which your standards ban: rename it",
          ),
        ])
        |> or_fail_with(
          "Expected use, the anonymous function and the discarded name to be checked",
        )
      },
    ),
    it(
      "checks the labels, the constants, the type parameters and the aliases",
      fn() {
        // Arrange
        let sample =
          snapshots.create_kit_sample_with(
            name: "shop",
            kind: dream_quality.Source,
            lines: [
              "import gleam/string as ctx_text",
              "",
              "pub const ctx_limit = 1",
              "",
              "pub type Box(ctx_kind) {",
              "  Box(Int, ctx_size: Int)",
              "}",
              "",
              "pub type CtxPair(ctx_left) =",
              "  #(ctx_left, Int)",
              "",
              "pub fn read(ctx_label value: Int) -> Int {",
              "  value",
              "}",
            ],
          )

        // Act
        let problems = run_rule(sample, banned_words(words: ["req", "ctx"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "import gleam/string as ctx_text",
            message: "the name ctx_text has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub const ctx_limit",
            message: "the name ctx_limit has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub type Box",
            message: "the name ctx_kind has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub type Box",
            message: "the name ctx_size has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub type CtxPair",
            message: "the name CtxPair has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub type CtxPair",
            message: "the name ctx_left has the word ctx, which your standards ban: rename it",
          ),
          create_expected_problem(
            at: "pub fn read",
            message: "the name ctx_label has the word ctx, which your standards ban: rename it",
          ),
        ])
        |> or_fail_with("Expected each kind of name to be checked")
      },
    ),
  ])
}
