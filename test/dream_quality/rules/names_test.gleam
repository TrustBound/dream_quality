//// The tests of the module dream_quality/rules/names: one group for each
//// of its rules.

import dream_quality.{Source, Test}
import dream_quality/rules/names.{
  banned_first_words, banned_words, max_name_words, no_get_from_storage,
  no_module_prefix, no_property_without_get,
}
import dream_quality/sample.{create_expected_problem, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/snapshots.{create_kit_sample_with}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/names", [
    // The rule Naming.BannedFirstWords: no function name starts with a banned word.
    group("Naming.BannedFirstWords", [
      it("reports a function that starts with a banned word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn process_order(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          run_rule(sample, banned_first_words(words: ["process", "handle"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn process_order",
            message: "process_order starts with process, which your standards ban as a first word: start it with a verb that names the job",
          ),
        ])
        |> or_fail_with("Expected process_order to be reported")
      }),
      it("reports a private function too", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn handle_order(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          run_rule(sample, banned_first_words(words: ["process", "handle"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn handle_order",
            message: "handle_order starts with handle, which your standards ban as a first word: start it with a verb that names the job",
          ),
        ])
        |> or_fail_with("Expected a private function to be reported")
      }),
      it("accepts a name of one word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn process(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          run_rule(sample, banned_first_words(words: ["process", "handle"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a name of one word to pass, as it can be a noun",
        )
      }),
      it("accepts a banned word later in the name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_process(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          run_rule(sample, banned_first_words(words: ["process", "handle"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the first word to count")
      }),
      it("accepts a first word that only starts like a banned word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn processor_count(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          run_rule(sample, banned_first_words(words: ["process", "handle"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a whole word to be needed")
      }),
    ]),
    // The rule Naming.BannedWords: no name has a banned word.
    group("Naming.BannedWords", [
      it("reports a banned word in a function name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn read_req(body: String) -> String {",
            "  body",
            "}",
          ])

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
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type ReqBody {",
            "  ReqBody(text: String)",
            "}",
          ])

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
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn read(body: String) -> String {",
            "  let ctx = body",
            "  ctx",
            "}",
          ])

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
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn read_request(body: String) -> String {",
            "  body",
            "}",
          ])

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
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import web",
            "",
            "pub fn read(body: String) -> String {",
            "  web.parse_req(body)",
            "}",
          ])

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
          create_kit_sample_with(name: "shop", kind: Source, lines: [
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
          ])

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
      it(
        "checks the names of a constructor pattern and of a text pattern",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn read(text: String, user: User) -> String {",
              "  let User(name: ctx_name, ctx_id:) = user",
              "  case text {",
              "    \"ctx\" <> ctx_rest -> ctx_rest",
              "    _ -> text",
              "  }",
              "}",
            ])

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
        },
      ),
      it(
        "checks the names of use, of an anonymous function and of a discarded parameter",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn read(_ctx: Int) -> Int {",
              "  use ctx_value <- run",
              "  map([1], fn(ctx_item) { ctx_item })",
              "}",
            ])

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
            create_kit_sample_with(name: "shop", kind: Source, lines: [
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
            ])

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
    ]),
    // The rule Naming.MaxNameWords: a name has at most `max_words` words.
    group("Naming.MaxNameWords", [
      it("reports a function name with more words than the most", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total_order_price(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_name_words(max_words: 3))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total_order_price",
            message: "get_total_order_price has 4 words, the most is 3: leave out what the context already says",
          ),
        ])
        |> or_fail_with("Expected four words to be reported")
      }),
      it("reports a type name in camel case", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type OrderLineItemPrice {",
            "  Price(cents: Int)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_name_words(max_words: 3))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type OrderLineItemPrice",
            message: "OrderLineItemPrice has 4 words, the most is 3: leave out what the context already says",
          ),
        ])
        |> or_fail_with("Expected the words of the camel case name to count")
      }),
      it("accepts a name with exactly the most words", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_order_price(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_name_words(max_words: 3))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected three words to pass")
      }),
      it("counts the letters of an acronym as one word", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type HTTPServerPool {",
            "  Pool(size: Int)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_name_words(max_words: 3))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected HTTP to be one word")
      }),
    ]),
    // The rule Naming.NoGetFromStorage: a `get_` function reads no storage.
    group("Naming.NoGetFromStorage", [
      it("reports a get_ function that reads a file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import simplifile",
            "",
            "pub fn get_config(path: String) -> Result(String, Nil) {",
            "  simplifile.read(path)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_config",
            message: "get_config calls simplifile.read, which is on your list of storage: start the name with the verb that your standards give for storage",
          ),
        ])
        |> or_fail_with("Expected the read to be reported")
      }),
      it("reports a call of a module on the list", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/database.{query}",
            "",
            "pub fn get_user(id: Int) -> User {",
            "  id |> query",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_user",
            message: "get_user calls shop/database.query, which is on your list of storage: start the name with the verb that your standards give for storage",
          ),
        ])
        |> or_fail_with("Expected a function of a listed module to be reported")
      }),
      it("accepts a load_ function that reads a file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import simplifile",
            "",
            "pub fn load_config(path: String) -> Result(String, Nil) {",
            "  simplifile.read(path)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected another verb to pass")
      }),
      it("accepts a get_ function that reads a field", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_name(user: User) -> String {",
            "  user.name",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a get_ function with no storage to pass")
      }),
      it(
        "accepts another function of the same module as the listed function",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "import simplifile",
              "",
              "pub fn get_exists(path: String) -> Bool {",
              "  simplifile.is_file(path)",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              no_get_from_storage(storage: ["simplifile.read", "shop/database"]),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected only the listed function to count")
        },
      ),
    ]),
    // The Naming.NoModulePrefix rule: the module is the namespace. A function
    // whose name repeats the module's last segment says twice what the import
    // already says.
    group("Naming.NoModulePrefix", [
      it("passes a name that ends with the module name", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "user", kind: Source, lines: [
            "pub fn show_user(id: Int) -> Int {",
            "  id",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the start of a name to count")
      }),
      it("reports a public function that starts with the module name", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn pool_open(config: Config) -> Pool {",
            message: "the function name starts with the module name pool: remove it, or name the module after its subject",
          ),
        ])
        |> or_fail_with("Expected pool_open to be reported")
      }),
      it("takes the module name from the last segment of the path", fn() {
        // Arrange
        // the module path ends in runner, so the prefix is runner.
        let snapshot =
          create_kit_sample_with(
            name: "dream_postgres/internal/query/runner",
            kind: Source,
            lines: [
              "pub fn runner_open(config: Config) -> Runner {",
              "  Nil",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn runner_open(config: Config) -> Runner {",
            message: "the function name starts with the module name runner: remove it, or name the module after its subject",
          ),
        ])
        |> or_fail_with("Expected runner_open to be reported")
      }),
      it("derives the problem message from the matched segment", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(
            name: "dream_postgres/internal/query/runner",
            kind: Source,
            lines: [
              "pub fn runner_open(config: Config) -> Runner {",
              "  Nil",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn runner_open(config: Config) -> Runner {",
            message: "the function name starts with the module name runner: remove it, or name the module after its subject",
          ),
        ])
        |> or_fail_with("Expected the message to name the segment")
      }),
      it("lets a private function repeat the module name", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "fn pool_open(size: Int) -> Int {",
            "  size",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private function to pass")
      }),
      it("accepts a conversion from the module's own type", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(vector: Vector) -> List(Float) {",
            "  vector.items",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected vector_to_list on a Vector to pass")
      }),
      it("accepts a conversion from the module's own type alias", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(
            name: "dream_postgres/vector",
            kind: Source,
            lines: [
              "pub type Vector =",
              "  List(Float)",
              "",
              "pub fn vector_to_list(vector: Vector) -> List(Float) {",
              "  vector",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a conversion from the alias to pass")
      }),
      it("accepts a conversion from a type whose name has several words", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "http_client", kind: Source, lines: [
            "pub type HttpClient {",
            "  HttpClient(host: String)",
            "}",
            "",
            "pub fn http_client_to_string(client: HttpClient) -> String {",
            "  client.host",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected http_client_to_string on an HttpClient to pass",
        )
      }),
      it("passes a name with _to_ whose first argument is another type", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(items: List(Float)) -> List(Float) {",
            "  items",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it("passes a name with _to_ from a type of another module", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(vector: other.Vector) -> List(Float) {",
            "  []",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it(
        "passes a name with _to_ from a type that the module does not declare",
        fn() {
          // Arrange
          let snapshot =
            create_kit_sample_with(name: "vector", kind: Source, lines: [
              "pub fn vector_to_list(vector: Vector) -> List(Float) {",
              "  []",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_module_prefix())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the name has _to_")
        },
      ),
      it("passes a name with _to_ from a declared type with another name", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Options {",
            "  Options(size: Int)",
            "}",
            "",
            "pub fn vector_to_list(options: Options) -> List(Float) {",
            "  []",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it("passes a name with _to_ whose first argument has no type", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list(vector) -> List(Float) {",
            "  []",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it("passes a name with _to_ and no arguments", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_list() -> List(Float) {",
            "  []",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it("passes a name that ends in _to_", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "vector", kind: Source, lines: [
            "pub type Vector {",
            "  Vector(items: List(Float))",
            "}",
            "",
            "pub fn vector_to_(vector: Vector) -> List(Float) {",
            "  vector.items",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no report: the name has _to_")
      }),
      it("reports a property reader that starts with the module name", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "cookie", kind: Source, lines: [
            "pub type Cookie {",
            "  Cookie(name: String)",
            "}",
            "",
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn cookie_name(cookie: Cookie) -> String {",
            message: "the function name starts with the module name cookie: remove it, or name the module after its subject",
          ),
        ])
        |> or_fail_with("Expected cookie_name to be reported")
      }),
      it("accepts a property reader that starts with get_", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "cookie", kind: Source, lines: [
            "pub type Cookie {",
            "  Cookie(name: String)",
            "}",
            "",
            "pub fn get_cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected get_cookie_name to pass")
      }),
      it("passes a function named after what it does", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "pub fn open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected open to pass")
      }),
      it("passes pooled in module pool, no word boundary", fn() {
        // Arrange
        // pooled does not start with pool_.
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "pub fn pooled(config: Config) -> Pool {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected pooled to pass")
      }),
      it("compares only the last segment of the module path", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(
            name: "dream_postgres/internal/query/runner",
            kind: Source,
            lines: [
              "pub fn query_open(config: Config) -> Runner {",
              "  Nil",
              "}",
            ],
          )

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected query_open to pass")
      }),
      it("accepts a factory named exactly after the module", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "runner", kind: Source, lines: [
            "pub fn runner(config: Config) -> Runner {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the factory exception to pass")
      }),
      it("passes main in any module", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "pub fn main() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected main to pass")
      }),
      it("passes test files, defined by the snapshot kind", fn() {
        // Arrange
        // the same function, but the file is a test file.
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Test, lines: [
            "pub fn pool_open(config: Config) -> Pool {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the test file to pass")
      }),
      it("passes an external function", fn() {
        // Arrange
        // the implementation is Erlang, the name is the contract.
        let snapshot =
          create_kit_sample_with(name: "pool", kind: Source, lines: [
            "@external(erlang, \"pool_ffi\", \"open\")",
            "pub fn pool_open(config: Config) -> Pool",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the external function to pass")
      }),
      it(
        "passes a conversion from a type whose name is longer than the module",
        fn() {
          // Arrange
          // Part 1: StoreFailure is the type of the module failure.
          let snapshot =
            create_kit_sample_with(name: "failure", kind: Source, lines: [
              "pub type StoreFailure {",
              "  StoreDown(host: String)",
              "}",
              "",
              "pub fn failure_to_text(failure: StoreFailure) -> String {",
              "  failure.host",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_module_prefix())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for failure_to_text")
        },
      ),
      it("reports a verb module whose function starts with the verb", fn() {
        // Arrange
        // Part 1 and 4.2: name the module after its subject, not after a verb.
        let snapshot =
          create_kit_sample_with(name: "format", kind: Source, lines: [
            "pub fn format_price(cents: Int) -> String {",
            "  int.to_string(cents)",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_module_prefix())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn format_price(cents: Int) -> String {",
            message: "the function name starts with the module name format: remove it, or name the module after its subject",
          ),
        ])
        |> or_fail_with("Expected format_price to be reported")
      }),
      it(
        "reports a name with into, which is not the _to_ of a conversion",
        fn() {
          // Arrange
          // 4.2 allows only {from}_to_{to}. `_into_` holds `to_`, not `_to_`.
          let snapshot =
            create_kit_sample_with(name: "pool", kind: Source, lines: [
              "pub type Pool {",
              "  Pool(size: Int)",
              "}",
              "",
              "pub fn pool_into_list(pool: Pool) -> List(Int) {",
              "  [pool.size]",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_module_prefix())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn pool_into_list(pool: Pool) -> List(Int) {",
              message: "the function name starts with the module name pool: remove it, or name the module after its subject",
            ),
          ])
          |> or_fail_with("Expected pool_into_list to be reported")
        },
      ),
    ]),
    // The rule Naming.NoPropertyWithoutGet: a function that reads a field starts with `get_`.
    group("Naming.NoPropertyWithoutGet", [
      it("reports a function named after the type and the field it reads", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn cookie_name",
            message: "cookie_name only reads the field name of a Cookie: name it get_cookie_name",
          ),
        ])
        |> or_fail_with("Expected cookie_name to be reported")
      }),
      it("splits a type name of two words", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn cookie_jar_size(jar: CookieJar) -> Int {",
            "  jar.size",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn cookie_jar_size",
            message: "cookie_jar_size only reads the field size of a CookieJar: name it get_cookie_jar_size",
          ),
        ])
        |> or_fail_with("Expected the words of CookieJar to make the name")
      }),
      it("accepts a name that starts with get_", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected get_cookie_name to pass")
      }),
      it("accepts a function that does more than read the field", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  string.uppercase(cookie.name)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function that changes the value to pass")
      }),
      it("accepts a name that is not the type and the field", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn label(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected another name to be a question for the checklist",
        )
      }),
      it("accepts a private function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a private function to pass")
      }),
      it("accepts a test file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop_test", kind: Test, lines: [
            "pub fn cookie_name(cookie: Cookie) -> String {",
            "  cookie.name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_property_without_get())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a test file to pass")
      }),
    ]),
  ])
}
