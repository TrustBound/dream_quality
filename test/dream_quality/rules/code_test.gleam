//// The tests of the module dream_quality/rules/code: one group for each
//// of its rules.

import dream_quality.{Problem, SettingValueUnknown, Source, Test}
import dream_quality/rules/code.{
  FirstOnly, FirstOrLast, LastOnly, banned_calls, bool_prefix, client_place,
  few_paths, max_bool_fields, max_file_lines, max_function_lines,
  no_anonymous_logic, no_assert, no_copied_function, no_echo, no_error_discard,
  no_fixed_option, no_fixed_text, no_hidden_unused_parameter, no_kept_capture,
  no_let_assert, no_nested_case, no_paired_options, no_panic, no_todo,
  set_client_place, written_return_type,
}
import dream_quality/sample.{create_expected_problem, get_problems, run_rule}
import dream_quality/severity
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/golden.{discard_message, get_inner_case_span, nested_message}
import fixtures/kitchen_sink.{get_discard_lines, get_nested_case_lines}
import fixtures/snapshots.{create_kit_sample, create_kit_sample_with}
import glance.{Span}
import gleam/option.{None}
import gleam/result.{map}
import matchers/have_problems.{have_problems}
import matchers/problem_spans.{problem_spans}
import snippets/doc/rules/client_place_last.{create_last_rule, get_place}

pub fn tests() -> TestSuite {
  describe("dream_quality/rules/code", [
    // The rule Lint.BannedCalls: the code calls no function on the list.
    group("Lint.BannedCalls", [
      it("reports a call through the name of the module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait() -> Nil {",
            "  process.sleep(10)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "process.sleep(10)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with("Expected the qualified call to be reported")
      }),
      it("reports a call of a function imported by name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process.{sleep}",
            "",
            "pub fn wait() -> Nil {",
            "  sleep(10)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "sleep(10)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with("Expected the unqualified call to be reported")
      }),
      it("reports a call through an alias", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process as timer",
            "import gleam/erlang/process.{sleep as pause}",
            "",
            "pub fn wait() -> Nil {",
            "  timer.sleep(10)",
            "  pause(5)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "timer.sleep(10)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "pause(5)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with("Expected calls through aliases to be reported")
      }),
      it("reports a step of a pipe", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/io",
            "",
            "pub fn show(text: String) -> Nil {",
            "  text |> io.println",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "text |> io.println",
            message: "this code calls gleam/io.println, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with(
          "Expected a pipe step of a banned module to be reported",
        )
      }),
      it("reports an external function that names a banned function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@external(erlang, \"persistent_term\", \"put\")",
            "fn put_term(key: String, value: Int) -> Nil",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn put_term",
            message: "this external function calls persistent_term:put, which your standards ban: remove it",
          ),
        ])
        |> or_fail_with("Expected the external function to be reported")
      }),
      it("accepts a local function with the same name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn wait() -> Nil {",
            "  sleep(10)",
            "}",
            "",
            "fn sleep(time: Int) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function of the module to pass")
      }),
      it("accepts another function of the same module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process",
            "",
            "pub fn get_self() -> Pid {",
            "  process.self()",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the listed function to count")
      }),
      it("accepts a variable that hides the name of the module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait(process: Timer) -> Nil {",
            "  process.sleep(10)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a field of a variable to pass")
      }),
      it("finds calls in each kind of expression", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process.{sleep}",
            "",
            "pub fn wait(data: BitArray) -> #(Nil, Int) {",
            "  let a = #(sleep(1), -get_time(sleep(2)))",
            "  let b = get_pair(sleep(3)).0",
            "  let c = <<get_byte(sleep(4)):int, data:bits-size(get_size(sleep(5)))>>",
            "  let d = !is_ready(sleep(6))",
            "  record(time: sleep(7), size:)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "sleep(1)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(2)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(3)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(4)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(5)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(6)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
          create_expected_problem(
            at: "sleep(7)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with(
          "Expected a call in a tuple, a negation, a tuple index, a bit array and a labelled argument to be found",
        )
      }),
      it("accepts a call of the value of a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn wait() -> Nil {",
            "  get_handler()(1)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a call with no name to pass")
      }),
      it("reports a pipe into a capture", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/erlang/process",
            "",
            "pub fn wait(time: Int) -> Nil {",
            "  time |> process.sleep(_)",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "time |> process.sleep(_)",
            message: "this code calls gleam/erlang/process.sleep, which your standards ban: remove the call",
          ),
        ])
        |> or_fail_with("Expected a pipe into a capture to be reported")
      }),
      it("accepts a pipe into an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn wait(time: Int) -> Int {",
            "  time |> fn(value) { value }",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an anonymous function to be no call")
      }),
      it("accepts an attribute that is not external", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@deprecated(\"Use pause\")",
            "pub fn wait(time: Int) -> Int {",
            "  time",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            banned_calls(calls: [
              "gleam/erlang/process.sleep",
              "gleam/io",
              "persistent_term:put",
            ]),
          )

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected only an external attribute to name a function",
        )
      }),
    ]),
    // The rule Types.MaxBoolFields: a constructor has few `Bool` fields.
    group("Types.MaxBoolFields", [
      it("reports a constructor with more Bool fields than the most", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Order {",
            "  Order(is_paid: Bool, is_sent: Bool, is_open: Bool)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_bool_fields(max_fields: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub type Order",
            message: "Order has 3 Bool fields, the most is 2: make the states a type of their own",
          ),
        ])
        |> or_fail_with("Expected three Bool fields to be reported")
      }),
      it("accepts a constructor with exactly the most Bool fields", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Order {",
            "  Order(id: Int, is_paid: Bool, is_sent: Bool)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_bool_fields(max_fields: 2))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected two Bool fields to pass")
      }),
      it("counts each constructor apart", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Order {",
            "  Open(is_paid: Bool, is_sent: Bool)",
            "  Closed(is_paid: Bool, is_sent: Bool)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_bool_fields(max_fields: 2))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the fields of two constructors not to add up")
      }),
      it("does not count a Bool inside another type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Order {",
            "  Order(a: Option(Bool), b: List(Bool), c: Bool)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_bool_fields(max_fields: 2))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only fields of the type Bool to count")
      }),
    ]),
    // The rule Functions.BoolPrefix: a function with a listed prefix returns a written Bool.
    group("Functions.BoolPrefix", [
      it("reports an is_ function that returns a String", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn is_open(cart: Int) -> String {",
            "  \"yes\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open returns String, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected the String to be reported")
      }),
      it("reports an is_ function that writes no return type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn is_open(cart: Int) {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open writes no return type: write -> Bool after its parameters",
          ),
        ])
        |> or_fail_with("Expected the missing type to be reported")
      }),
      it("reports a private is_ function that returns an Int", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn is_open(cart: Int) -> Int {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn is_open",
            message: "is_open returns Int, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected the private function to be reported")
      }),
      it("reports an alias of Bool by its written name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Flag =",
            "  Bool",
            "",
            "pub fn is_open(cart: Int) -> Flag {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open returns Flag, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected the alias to be reported, as the docs say")
      }),
      it("reports a generic type that holds a Bool", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn is_open(cart: Int) -> Result(Bool, Nil) {",
            "  Ok(cart > 0)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open returns Result(Bool, Nil), not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected Result(Bool, Nil) to be reported")
      }),
      it("reports Bool when the module makes its own type Bool", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Bool {",
            "  Yes",
            "  No",
            "}",
            "",
            "pub fn is_open(cart: Int) -> Bool {",
            "  Yes",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open returns Bool, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected the local type Bool to be reported")
      }),
      it(
        "reports Bool when the module imports a type Bool from another module",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "import shop/flags.{type Bool}",
              "",
              "pub fn is_open(cart: Int) -> Bool {",
              "  flags.yes()",
              "}",
            ])

          // Act
          let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn is_open",
              message: "is_open returns Bool, not Bool: return a Bool, or give it a name without the prefix",
            ),
          ])
          |> or_fail_with("Expected the imported Bool to be reported")
        },
      ),
      it("reports gleam.Bool when gleam names another module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import shop/gleam",
            "",
            "pub fn is_open(cart: Int) -> gleam.Bool {",
            "  gleam.yes()",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open returns gleam.Bool, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with(
          "Expected the Bool of another module named gleam to be reported",
        )
      }),
      it("accepts a written Bool", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn is_open(cart: Int) -> Bool {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected Bool to pass")
      }),
      it("accepts gleam.Bool with the module gleam imported", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam",
            "",
            "pub fn is_open(cart: Int) -> gleam.Bool {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected gleam.Bool to pass")
      }),
      it("accepts the Bool of gleam under another module name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam as prelude",
            "",
            "pub fn is_open(cart: Int) -> prelude.Bool {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected prelude.Bool to pass")
      }),
      it("accepts an import of Bool from gleam under another name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam.{type Bool as Flag}",
            "",
            "pub fn is_open(cart: Int) -> Flag {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the imported name of Bool to pass")
      }),
      it("accepts Bool imported from gleam with no new name", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam.{type Bool}",
            "",
            "pub fn is_open(cart: Int) -> Bool {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the imported Bool of gleam to pass")
      }),
      it("accepts a name that only contains the prefix", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn this_is_it(cart: Int) -> Int {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a prefix in the middle of a name to pass")
      }),
      it("reports a function for each prefix of the list", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn has_items(cart: Int) -> Int {",
            "  cart",
            "}",
            "",
            "pub fn is_open(cart: Int) -> Bool {",
            "  cart > 0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_", "has_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn has_items",
            message: "has_items returns Int, not Bool: return a Bool, or give it a name without the prefix",
          ),
        ])
        |> or_fail_with("Expected has_items to be reported")
      }),
      it("reports a test function with the prefix", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Test, lines: [
            "pub fn is_open_test() {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, bool_prefix(prefixes: ["is_"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open_test",
            message: "is_open_test writes no return type: write -> Bool after its parameters",
          ),
        ])
        |> or_fail_with("Expected a test function to be checked too")
      }),
    ]),
    // The rule Functions.WrittenReturnType: each public function writes its return type.
    group("Functions.WrittenReturnType", [
      it("reports a public function that writes no return type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(cart: Int) {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, written_return_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "the public function get_total writes no return type: write -> and the type after its parameters",
          ),
        ])
        |> or_fail_with("Expected the public function to be reported")
      }),
      it("reports each public function in the order of the file", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(cart: Int) {",
            "  cart",
            "}",
            "",
            "pub fn get_count(cart: Int) {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, written_return_type())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "the public function get_total writes no return type: write -> and the type after its parameters",
          ),
          create_expected_problem(
            at: "pub fn get_count",
            message: "the public function get_count writes no return type: write -> and the type after its parameters",
          ),
        ])
        |> or_fail_with("Expected both public functions in order")
      }),
      it("accepts a private function that writes no return type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn get_total(cart: Int) {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, written_return_type())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the private function to pass")
      }),
      it("accepts a public function that writes its return type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(cart: Int) -> Int {",
            "  cart",
            "}",
          ])

        // Act
        let problems = run_rule(sample, written_return_type())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the written type to pass")
      }),
      it("accepts a public function that returns Nil and writes it", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn main() -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, written_return_type())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a written Nil to pass")
      }),
    ]),
    // The rule Functions.ClientPlace: a client is the first parameter, or the last one without a label.
    group("Functions.ClientPlace", [
      it("reports a connection between two plain parameters", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save_order(id: Int, connection: Connection, order: Order) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn save_order",
            message: "connection is neither the first parameter nor the last one without a label: put it after the other parameters without a label",
          ),
        ])
        |> or_fail_with("Expected the connection in the middle to be reported")
      }),
      it("reports a connection with a label", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save_order(order: Order, on connection: Connection) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn save_order",
            message: "connection is neither the first parameter nor the last one without a label: put it after the other parameters without a label",
          ),
        ])
        |> or_fail_with("Expected a labelled connection to be reported")
      }),
      it("accepts a connection that is the subject", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn close(connection: Connection, timeout: Int) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the first parameter to pass")
      }),
      it(
        "accepts a connection after the plain parameters and before the labels",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn save_order(order: Order, connection: Connection, by person: User) -> Nil {",
              "  Nil",
              "}",
            ])

          // Act
          let problems = run_rule(sample, client_place(types: ["Connection"]))

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected the last plain parameter to pass")
        },
      ),
      it("accepts a function with two connections", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn copy_order(id: Int, from: Connection, to: Connection) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the rule to check only one connection")
      }),
      it("accepts parameters with no type", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save_order(id, connection, order) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, client_place(types: ["Connection"]))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a parameter with no type to pass")
      }),
      it("reports a first connection when only the last place is allowed", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn close(connection: Connection, timeout: Int) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            client_place(types: ["Connection"]) |> set_client_place(LastOnly),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn close",
            message: "connection is not the last parameter without a label: put it after the other parameters without a label",
          ),
        ])
        |> or_fail_with(
          "Expected the first connection to be reported with LastOnly",
        )
      }),
      it(
        "accepts the last plain connection when only the last place is allowed",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn save_order(order: Order, connection: Connection, by person: User) -> Nil {",
              "  Nil",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              client_place(types: ["Connection"]) |> set_client_place(LastOnly),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected the last plain connection to pass with LastOnly",
          )
        },
      ),
      it(
        "accepts a connection that is the only plain parameter when only the last place is allowed",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn close(connection: Connection, after timeout: Int) -> Nil {",
              "  Nil",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              client_place(types: ["Connection"]) |> set_client_place(LastOnly),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected a connection that is first and last to pass with LastOnly",
          )
        },
      ),
      it(
        "reports a labelled connection when only the last place is allowed",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn save_order(order: Order, on connection: Connection) -> Nil {",
              "  Nil",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              client_place(types: ["Connection"]) |> set_client_place(LastOnly),
            )

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn save_order",
              message: "connection is not the last parameter without a label: put it after the other parameters without a label",
            ),
          ])
          |> or_fail_with(
            "Expected a labelled connection to be reported with LastOnly",
          )
        },
      ),
      it("reports a last connection when only the first place is allowed", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save_order(order: Order, connection: Connection) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems =
          run_rule(
            sample,
            client_place(types: ["Connection"]) |> set_client_place(FirstOnly),
          )

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn save_order",
            message: "connection is not the first parameter: put it first",
          ),
        ])
        |> or_fail_with(
          "Expected the last connection to be reported with FirstOnly",
        )
      }),
      it(
        "accepts a first connection when only the first place is allowed",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn close(connection: Connection, timeout: Int) -> Nil {",
              "  Nil",
              "}",
            ])

          // Act
          let problems =
            run_rule(
              sample,
              client_place(types: ["Connection"]) |> set_client_place(FirstOnly),
            )

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected the first connection to pass with FirstOnly",
          )
        },
      ),
      it("gives the place that set_client_place set", fn() {
        // Arrange
        let rule = create_last_rule()

        // Act
        let place = get_place(rule)

        // Assert
        place
        |> should
        |> be_equal(Ok(LastOnly))
        |> or_fail_with("Expected LastOnly")
      }),
      it(
        "accepts a first connection again after FirstOrLast replaces LastOnly",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn close(connection: Connection, timeout: Int) -> Nil {",
              "  Nil",
              "}",
            ])
          let rule =
            client_place(types: ["Connection"])
            |> set_client_place(LastOnly)
            |> set_client_place(FirstOrLast)

          // Act
          let problems = run_rule(sample, rule)

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected FirstOrLast to allow the first place again")
        },
      ),
      it("gives the problem of a rule without the place, not a default", fn() {
        // Arrange
        let rule = no_nested_case(max_depth: 1)

        // Act
        let place = get_place(rule)

        // Assert
        place
        |> should
        |> be_equal(
          Error(
            SettingValueUnknown(
              rule: "Lint.NoNestedCase",
              setting: "place",
              value: [],
              allowed: ["both", "first", "last"],
            ),
          ),
        )
        |> or_fail_with("Expected the problem of the missing place")
      }),
      it("gives FirstOrLast for a rule that kept the default", fn() {
        // Arrange
        let rule = client_place(types: ["Connection"])

        // Act
        let place = get_place(rule)

        // Assert
        place
        |> should
        |> be_equal(Ok(FirstOrLast))
        |> or_fail_with("Expected FirstOrLast")
      }),
    ]),
    // The rule Functions.FewPaths: a function has at most `max_paths` paths, unless it only routes.
    group("Functions.FewPaths", [
      it(
        "reports a function that calculates and chooses between three texts",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn format_delivery(hours: Int) -> String {",
              "  let days = hours / 24",
              "  case days {",
              "    0 -> \"Today\"",
              "    1 -> \"Tomorrow\"",
              "    _ -> \"Later\"",
              "  }",
              "}",
            ])

          // Act
          let problems = run_rule(sample, few_paths(max_paths: 2))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn format_delivery",
              message: "format_delivery has 3 paths and does more than route, the most is 2: move the case at line 3 into a function of its own",
            ),
          ])
          |> or_fail_with("Expected three paths to be reported")
        },
      ),
      it("accepts a function that only routes, with many branches", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn format_days(days: Int) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    1 -> \"Tomorrow\"",
            "    2 -> \"In two days\"",
            "    _ -> to_text(days)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a router to pass")
      }),
      it("accepts a function with two paths", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn load_name(id: Int) -> Result(String, Nil) {",
            "  let key = id * 2",
            "  case find(key) {",
            "    Ok(user) -> Ok(user.name)",
            "    Error(Nil) -> Error(Nil)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected the case that works and the case that fails to pass",
        )
      }),
      it("counts each && and each || as a path", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn is_open(shop: Shop) -> Bool {",
            "  shop.open && shop.staffed || shop.online",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn is_open",
            message: "is_open has 3 paths and does more than route, the most is 2: move the condition at line 2 into a function of its own",
          ),
        ])
        |> or_fail_with("Expected two operators to add two paths")
      }),
      it("counts the branches of a case inside an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_names(users: List(User)) -> List(String) {",
            "  map(users, fn(user) {",
            "    case user.name {",
            "      \"\" -> \"none\"",
            "      \"admin\" -> \"root\"",
            "      name -> name",
            "    }",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_names",
            message: "get_names has 3 paths and does more than route, the most is 2: move the case at line 3 into a function of its own",
          ),
        ])
        |> or_fail_with("Expected the anonymous function to count")
      }),
      it("counts a branch with steps as work, not as routing", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn format_days(days: Int) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    1 -> \"Tomorrow\"",
            "    _ -> {",
            "      let text = to_text(days)",
            "      text <> \" days\"",
            "    }",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn format_days",
            message: "format_days has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
          ),
        ])
        |> or_fail_with(
          "Expected a block with steps to make the function do work",
        )
      }),
      it("counts a branch with a case as work, not as routing", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn format_days(days: Int, short: Bool) -> String {",
            "  case days {",
            "    0 -> \"Today\"",
            "    _ -> case short {",
            "      True -> \"Later\"",
            "      False -> \"Some day\"",
            "    }",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn format_days",
            message: "format_days has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
          ),
        ])
        |> or_fail_with("Expected an inner case to make the function do work")
      }),
      it("counts a case with a condition in its subject as work", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn format_state(open: Bool, staffed: Bool) -> String {",
            "  case open && staffed {",
            "    True -> \"Open\"",
            "    False -> \"Closed\"",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, few_paths(max_paths: 2))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn format_state",
            message: "format_state has 3 paths and does more than route, the most is 2: move the case at line 2 into a function of its own",
          ),
        ])
        |> or_fail_with(
          "Expected a condition in the subject to make the function do work",
        )
      }),
    ]),
    // The rule Files.MaxFileLines: a file has at most `max_lines` lines.
    group("Files.MaxFileLines", [
      it("reports a file with more lines than the most", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "pub fn get_two() -> Int {",
            "  2",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_file_lines(max_lines: 3))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_two",
            message: "this file has 6 lines, the most is 3: move a part with its own job into a module of its own",
          ),
        ])
        |> or_fail_with(
          "Expected six lines to be reported on the first line over the limit",
        )
      }),
      it("accepts a file with exactly the most lines", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_one() -> Int {",
            "  1",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_file_lines(max_lines: 3))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected three lines to pass")
      }),
      it("does not count the empty lines at the end", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_one() -> Int {",
            "  1",
            "}",
            "",
            "",
          ])

        // Act
        let problems = run_rule(sample, max_file_lines(max_lines: 3))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the end of the file not to count")
      }),
    ]),
    // The rule Functions.MaxFunctionLines: a function has at most `max_lines` lines.
    group("Functions.MaxFunctionLines", [
      it("reports a function with more lines than the most", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  let tax = price / 5",
            "  price + tax",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_function_lines(max_lines: 4))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "get_total has 5 lines, the most is 4: move a step into a function of its own",
          ),
        ])
        |> or_fail_with("Expected five lines to be reported")
      }),
      it("accepts a function with exactly the most lines", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  price + price / 5",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_function_lines(max_lines: 4))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected four lines to pass")
      }),
      it("does not count the doc comment", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "/// Gets the total.",
            "///",
            "/// Returns the price with the tax.",
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "  price + price / 5",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_function_lines(max_lines: 4))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the doc comment to stay out of the count")
      }),
      it("counts the empty lines inside the function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  let price = order.price",
            "",
            "  price + price / 5",
            "}",
          ])

        // Act
        let problems = run_rule(sample, max_function_lines(max_lines: 4))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_total",
            message: "get_total has 5 lines, the most is 4: move a step into a function of its own",
          ),
        ])
        |> or_fail_with("Expected an empty line to count")
      }),
    ]),
    // The rule Lint.NoAnonymousLogic: the body of an anonymous function is one call.
    group("Lint.NoAnonymousLogic", [
      it("reports an anonymous function that computes a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn format_labels(ids: List(Int)) -> List(String) {",
            "  map(ids, fn(id) { \"#\" <> to_string(id) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(id)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with(
          "Expected the logic in the anonymous function to be reported",
        )
      }),
      it("reports an anonymous function with two steps", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() {",
            "    let doubled = limit * 2",
            "    send_count(doubled)",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected two steps to be reported")
      }),
      it("reports an anonymous function that only gives a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_default() -> fn() -> Int {",
            "  fn() { 0 }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn() { 0 }",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected a body with no call to be reported")
      }),
      it("accepts one call to a named function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(result: Subject(Int), limit: Int) -> Pid {",
            "  spawn(fn() { send_count(result, limit) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected one call to pass")
      }),
      it("accepts one call through the name of a module", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  process.spawn(fn() { counter.send_count(limit) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a qualified call to pass")
      }),
      it("accepts one call written as a pipe", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn clean_names(names: List(String)) -> List(String) {",
            "  map(names, fn(name) { name |> trim })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a pipe into one function to pass")
      }),
      it(
        "reports a fold step that takes apart a tuple and inserts a route",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn scope_routes(",
              "  inner_router: Router,",
              "  router_value: Router,",
              "  prefix_segments: List(String),",
              "  prefix_param_names: List(String),",
              "  enter: Enter,",
              ") -> Router {",
              "  let scoped_router =",
              "    list.fold(",
              "      list.reverse(inner_router.routes),",
              "      router_value,",
              "      fn(outer_router, inner_route) {",
              "        let #(method_string, segments, handler) = inner_route",
              "        insert_route(",
              "          outer_router,",
              "          method_string,",
              "          list.append(prefix_segments, segments),",
              "          scoped_handler(handler, prefix_param_names, enter),",
              "        )",
              "      },",
              "    )",
              "  scoped_router",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_anonymous_logic())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn(outer_router, inner_route)",
              message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
            ),
          ])
          |> or_fail_with(
            "Expected the fold step of the pull request to be reported",
          )
        },
      ),
      it("reports a let of a pattern before one call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_pairs(pairs: List(#(Int, Int))) -> Nil {",
            "  each(pairs, fn(pair) {",
            "    let #(count, limit) = pair",
            "    send_count(count, limit)",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(pair)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the let before the call to be reported")
      }),
      it("reports a call whose argument is a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { send_count(double(limit)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the call in the argument to be reported")
      }),
      it(
        "reports a call whose argument is a call through the name of a module",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn add_routes(router: Router, prefix: List(String)) -> Router {",
              "  fold(routes, router, fn(router, segments) {",
              "    insert_route(router, list.append(prefix, segments))",
              "  })",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_anonymous_logic())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn(router, segments)",
              message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
            ),
          ])
          |> or_fail_with(
            "Expected the qualified call in the argument to be reported",
          )
        },
      ),
      it("reports a constructor that holds a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { send_count(Ok(double(limit))) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with(
          "Expected the call inside the constructor to be reported",
        )
      }),
      it("reports a field of the result of a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_sender(id: Int) -> Pid {",
            "  spawn(fn() { send_total(load_order(id).total) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the call before the field to be reported")
      }),
      it("reports an argument that is an operator", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { send_count(limit * 2) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the operator in the argument to be reported")
      }),
      it("reports a capture in an argument that holds a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn add_all(lists: List(List(Int)), limit: Int) -> List(List(Int)) {",
            "  map(lists, fn(items) { map(items, add(_, double(limit))) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(items)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the call inside the capture to be reported")
      }),
      it("reports a use before one call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save_all(ids: List(Int)) -> List(Result(Nil, Nil)) {",
            "  map(ids, fn(id) {",
            "    use order <- try(load_order(id))",
            "    save_order(order)",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(id)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the use before the call to be reported")
      }),
      it("reports a block around one call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { { send_count(limit) } })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the block to be reported")
      }),
      it("reports a pipe whose start is a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn clean_names(names: List(String)) -> List(String) {",
            "  map(names, fn(name) { trim(name) |> lowercase })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(name)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the call before the pipe to be reported")
      }),
      it("reports a pipe of two steps", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn clean_names(names: List(String)) -> List(String) {",
            "  map(names, fn(name) { name |> trim |> lowercase })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(name)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the second step of the pipe to be reported")
      }),
      it("reports a pipe into a call whose argument is a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn pad_names(names: List(String), width: Int) -> List(String) {",
            "  map(names, fn(name) { name |> pad(double(width)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(name)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with(
          "Expected the call in the argument of the pipe to be reported",
        )
      }),
      it("accepts one call that uses names from outside the function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn add_routes(router: Router, prefix: List(String)) -> Router {",
            "  fold(routes, router, fn(router, segments) { insert_route(router, prefix, segments) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a closure of one call to pass, because a reader checks it",
        )
      }),
      it("accepts arguments that are fields, constructors and literals", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_sender(order: Order, limit: Int) -> Pid {",
            "  spawn(fn() {",
            "    send_total(order.total, Count(limit), count.Limit(limit), Ok(order.id), #(1, \"a\"), [limit, ..order.limits], Nil)",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected plain values to pass")
      }),
      it("accepts a record update with plain values", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_sender(order: Order, limit: Int) -> Pid {",
            "  spawn(fn() { send_order(Order(..order, limit: limit)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a record update of plain values to pass")
      }),
      it("accepts a capture and an anonymous function as arguments", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_sender(orders: List(Order), limit: Int) -> Pid {",
            "  spawn(fn() { send_each(orders, discount(_, limit), fn(order) { send_order(order) }) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function value as an argument to pass")
      }),
      it("accepts a pipe of a field into a call with plain values", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn pad_totals(orders: List(Order), width: Int) -> List(String) {",
            "  map(orders, fn(order) { order.total |> pad(width) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a pipe of plain values to pass")
      }),
      it("accepts a pipe into a capture of plain values", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn pad_names(names: List(String), width: Int) -> List(String) {",
            "  map(names, fn(name) { name |> pad(_, width) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a pipe into a capture of plain values to pass",
        )
      }),
      it("reports a pipe into a capture that holds a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn pad_names(names: List(String), width: Int) -> List(String) {",
            "  map(names, fn(name) { name |> pad(_, double(width)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(name)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with(
          "Expected the call inside the piped capture to be reported",
        )
      }),
      it("reports a pipe into a block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn clean_names(names: List(String)) -> List(String) {",
            "  map(names, fn(name) { name |> { trim } })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn(name)",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with("Expected the block after the pipe to be reported")
      }),
      it("accepts an element of a tuple and a shorthand label", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(pair: #(Int, Int), limit: Int) -> Pid {",
            "  spawn(fn() { send_count(pair.0, limit:) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a tuple element and a shorthand label to pass",
        )
      }),
      it("accepts a record update with a shorthand label", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_sender(order: Order, limit: Int) -> Pid {",
            "  spawn(fn() { send_order(Order(..order, limit:)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a record update with a shorthand label to pass",
        )
      }),
      it("reports an argument that calls the result of a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn start_counter(limit: Int) -> Pid {",
            "  spawn(fn() { send_count(get_counter()(limit)) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn()",
            message: "the body of this anonymous function is not one call of a named function on plain values: move the body into a named function that takes each value that it needs as a parameter, and pass that function",
          ),
        ])
        |> or_fail_with(
          "Expected the call of a returned function to be reported",
        )
      }),
      it("accepts use, which is not an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn load_receipt(id: Int) -> Result(Receipt, Nil) {",
            "  use order <- try(load_order(id))",
            "  let total = order.total * 2",
            "  Ok(Receipt(total))",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_anonymous_logic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected use to pass")
      }),
    ]),
    // The rule Lint.NoAssert: the code has no `assert`.
    group("Lint.NoAssert", [
      it("reports a condition that must be true", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_assert())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "assert size",
            message: "assert crashes when the condition is false: return a Result",
          ),
        ])
        |> or_fail_with("Expected the assert to be reported")
      }),
      it("reports an assert with a message", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0 as \"size\"",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_assert())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "assert size",
            message: "assert crashes when the condition is false: return a Result",
          ),
        ])
        |> or_fail_with("Expected an assert with a message to be reported")
      }),
      it("leaves a let assert to its own rule", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_first(items: List(Int)) -> Int {",
            "  let assert [first, ..] = items",
            "  first",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_assert())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected let assert to pass")
      }),
    ]),
    // The rule Lint.NoCopiedFunction: no two functions have the same types and the same body.
    group("Lint.NoCopiedFunction", [
      it(
        "counts the patterns of lists, bit arrays and records, and each shorthand field",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn get_total(items: List(Int), data: BitArray, bill: Bill) -> Bill {",
              "  let assert [first, ..rest] as all = items",
              "  let assert <<size:8>> = data",
              "  let Bill(tax:, ..) = bill",
              "  Bill(..bill, tax:) |> apply(add_tax(tax:, _))",
              "}",
              "",
              "pub fn get_sum(list: List(Int), bytes: BitArray, sale: Bill) -> Bill {",
              "  let assert [first, ..rest] as all = list",
              "  let assert <<size:8>> = bytes",
              "  let Bill(tax:, ..) = sale",
              "  Bill(..sale, tax:) |> apply(add_tax(tax:, _))",
              "}",
            ])

          // Act
          let problems =
            run_rule(sample, no_copied_function(min_body_nodes: 23))

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "pub fn get_sum",
              message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 23 nodes when the parameters have the same names",
            ),
          ])
          |> or_fail_with("Expected the pair to be reported at the limit")
        },
      ),
      it("reports a pair whose body has as many nodes as the limit", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order, rate: Int) -> Int {",
            "  order.price + order.price * rate / 100",
            "}",
            "",
            "pub fn get_sum(cart: Order, tax: Int) -> Int {",
            "  cart.price + cart.price * tax / 100",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 9))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 9 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("leaves a pair whose body has one node fewer than the limit", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order, rate: Int) -> Int {",
            "  order.price + order.price * rate / 100",
            "}",
            "",
            "pub fn get_sum(cart: Order, tax: Int) -> Int {",
            "  cart.price + cart.price * tax / 100",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 10))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected no problem below the limit")
      }),
      it("counts each shorthand field of a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(bill: Bill) -> Receipt {",
            "  let total = bill.subtotal + bill.tax",
            "  Receipt(total:, paid: bill.paid >= total)",
            "}",
            "",
            "pub fn get_sum(sale: Bill) -> Receipt {",
            "  let total = sale.subtotal + sale.tax",
            "  Receipt(total:, paid: sale.paid >= total)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 14))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 14 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("counts each pattern of each branch of a case", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(value: Result(Int, Nil)) -> Int {",
            "  case value {",
            "    Ok(amount) -> amount",
            "    Error(_) -> 0",
            "  }",
            "}",
            "",
            "pub fn get_sum(found: Result(Int, Nil)) -> Int {",
            "  case found {",
            "    Ok(amount) -> amount",
            "    Error(_) -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 8))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 8 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("counts the body of an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(items: List(Item)) -> List(Int) {",
            "  list.map(items, fn(item) { item.price + 1 })",
            "}",
            "",
            "pub fn get_sum(lines: List(Item)) -> List(Int) {",
            "  list.map(lines, fn(item) { item.price + 1 })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 9))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 9 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("counts a use and its pattern", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(id: Int) -> Result(Int, Nil) {",
            "  use value <- result.try(load(id))",
            "  Ok(value + 1)",
            "}",
            "",
            "pub fn get_sum(key: Int) -> Result(Int, Nil) {",
            "  use value <- result.try(load(key))",
            "  Ok(value + 1)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 13))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 13 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("counts each pattern inside a tuple pattern", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(pair: #(Int, #(Int, Int))) -> Int {",
            "  let #(first, #(second, third)) = pair",
            "  first + second + third",
            "}",
            "",
            "pub fn get_sum(item: #(Int, #(Int, Int))) -> Int {",
            "  let #(first, #(second, third)) = item",
            "  first + second + third",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 12))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 12 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported at the limit")
      }),
      it("reports a copy with other names for the parameters", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order, rate: Int) -> Int {",
            "  order.price + order.price * rate / 100",
            "}",
            "",
            "pub fn get_sum(cart: Order, tax: Int) -> Int {",
            "  cart.price + cart.price * tax / 100",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 9 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected the second function to be reported")
      }),
      it("accepts two bodies that call different functions", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn load_user(id: Int) -> Result(User, Nil) {",
            "  find_user(id)",
            "}",
            "",
            "pub fn load_admin(id: Int) -> Result(User, Nil) {",
            "  find_admin(id)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected other functions in the body to make the bodies differ",
        )
      }),
      it("accepts the same body with other parameter types", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(order: Order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_cost(item: Item) -> Int {",
            "  item.price",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected other types to make the functions differ")
      }),
      it("accepts the same body with other labels in a call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn create_order(id: Int) -> Order {",
            "  Order(id: id, paid: False)",
            "}",
            "",
            "pub fn create_cart(id: Int) -> Order {",
            "  Order(cart: id, paid: False)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a label to stay a label")
      }),
      it("accepts functions with no type on a parameter", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_cost(order) -> Int {",
            "  order.price",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected the rule to compare only functions with each type",
        )
      }),
      it("accepts the same field of another value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(order: Order, other: Order) -> Int {",
            "  order.price",
            "}",
            "",
            "pub fn get_other_price(order: Order, other: Order) -> Int {",
            "  other.price",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the place of each parameter to count")
      }),
      it("reports a copy whose body starts with a let", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(price: Int) -> Int {",
            "  let tax = price / 5",
            "  price + tax",
            "}",
            "",
            "pub fn get_sum(cost: Int) -> Int {",
            "  let tax = cost / 5",
            "  cost + tax",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub fn get_sum",
            message: "get_sum has the same parameter types and result type as get_total at line 1, and the same body of 8 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with("Expected a body with a let to be compared")
      }),
      it("accepts an external function with the same Gleam body", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_size(items: List(Int)) -> Int {",
            "  0",
            "}",
            "",
            "@external(erlang, \"erlang\", \"length\")",
            "pub fn get_length(items: List(Int)) -> Int {",
            "  0",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected an external function to pass, as it runs other code",
        )
      }),
      it("accepts two functions whose bodies are only todo", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn load_invoice(id: Int) -> Nil {",
            "  todo",
            "}",
            "",
            "fn approve_invoice(id: Int) -> Nil {",
            "  todo",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a body of only todo to hold no code to copy")
      }),
      it(
        "accepts two functions whose bodies are only todo with the same text",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "fn load_invoice(id: Int) -> Nil {",
              "  todo as \"later\"",
              "}",
              "",
              "fn approve_invoice(id: Int) -> Nil {",
              "  todo as \"later\"",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected a todo with a text to hold no code to copy")
        },
      ),
      it("reports a copy with a todo after other code", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn load_invoice(id: Int) -> Nil {",
            "  log(id)",
            "  todo",
            "}",
            "",
            "fn approve_invoice(id: Int) -> Nil {",
            "  log(id)",
            "  todo",
            "}",
            "",
            "fn log(id: Int) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn approve_invoice",
            message: "approve_invoice has the same parameter types and result type as load_invoice at line 1, and the same body of 4 nodes when the parameters have the same names",
          ),
        ])
        |> or_fail_with(
          "Expected a body with code before the todo to be compared",
        )
      }),
      it("accepts the same body in a definition for each target", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "@target(erlang)",
            "fn read_clock(zone: String) -> String {",
            "  zone <> \"!\"",
            "}",
            "",
            "@target(javascript)",
            "fn read_clock(zone: String) -> String {",
            "  zone <> \"!\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_copied_function(min_body_nodes: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function for each target to be no copy")
      }),
    ]),
    // The rule Lint.NoEcho: the code has no `echo`.
    group("Lint.NoEcho", [
      it("reports an echo of a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(size: Int) -> Int {",
            "  echo size",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_echo())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "echo size",
            message: "echo prints the file and the line into the program: remove it, or use io.println for real output",
          ),
        ])
        |> or_fail_with("Expected the echo to be reported")
      }),
      it("reports an echo as a step of a pipe", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(size: Int) -> Int {",
            "  size",
            "  |> echo",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_echo())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "echo",
            message: "echo prints the file and the line into the program: remove it, or use io.println for real output",
          ),
        ])
        |> or_fail_with("Expected an echo in a pipe to be reported")
      }),
      it("accepts output that a program means to show", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "import gleam/io",
            "",
            "pub fn show_price(price: String) -> Nil {",
            "  io.println(price)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_echo())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected io.println to pass")
      }),
    ]),
    // Lint.NoErrorDiscard: a `case` directly on a function call has a
    // pattern that drops the reason of an `Error`. The tests try to break the
    // claim from both sides: wrong code that looks right must give a report,
    // and correct code that looks wrong must give none.
    group("Lint.NoErrorDiscard", [
      group("a pattern that drops the reason of a call", [
        it("reports Error(_) in a test module", fn() {
          // Arrange
          let snapshot =
            create_kit_sample_with(name: "user_test", kind: Test, lines: [
              "pub fn get_user_id_test() -> Int {",
              "  case int.parse(\"7\") {",
              "    Ok(id) -> id",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the rule to check test modules too")
        }),
        it("reports Error(_) in a case directly on a call", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the dropped reason")
        }),
        it(
          "reports Error(_reason), because a name with _ is still dropped",
          fn() {
            // Arrange
            let snapshot =
              create_kit_sample([
                "pub fn run(text: String) -> Int {",
                "  case parse(text) {",
                "    Ok(number) -> number",
                "    Error(_reason) -> 0",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([
              create_expected_problem(
                at: "Error(_reason) -> 0",
                message: discard_message,
              ),
            ])
            |> or_fail_with("Expected the named discard")
          },
        ),
        it("reports the pattern with a message that states only the fact", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the message of the rule")
        }),
        it("reports the Error pattern itself, not the case", fn() {
          // Arrange
          // The span is `Error(_)` on line 4.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> map(get_problems)
          |> should
          |> be_ok()
          |> problem_spans()
          |> be_equal([Span(start: 84, end: 92)])
          |> or_fail_with("Expected the span of the pattern")
        }),
        it("reports Error(_) -> Nil on a call whose reason is Nil", fn() {
          // Arrange
          // int.parse has no reason, and 6.1 still asks for Error(Nil).
          let snapshot =
            create_kit_sample([
              "pub fn show(text: String) -> Nil {",
              "  case int.parse(text) {",
              "    Ok(number) -> io.println(int.to_string(number))",
              "    Error(_) -> Nil",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> Nil",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected Error(_) where Error(Nil) belongs")
        }),
        it("reports a case on a pipe into a function", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case text |> parse {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the pipe to count as a call")
        }),
        it("reports a case on a pipe into a call with arguments", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case text |> parse_with(base: 10) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the piped call")
        }),
        it("reports a case on a pipe into a function capture", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case text |> parse_with(_, 10) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the piped capture")
        }),
        it("reports a reason that is logged in the pipe of the subject", fn() {
          // Arrange
          // 6.1: a case directly on a call names the reason, even after log_failure.
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load() |> log_failure {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the pipe that logs to still need a name")
        }),
        it("reports Error(_) inside Ok, in a case on a call", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load() {",
              "    Ok(Error(_)) -> 0",
              "    Ok(Ok(number)) -> number",
              "    Error(reason) -> fail(reason)",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_)) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the inner reason")
        }),
        it("reports Error(_) inside a tuple, in a case on a call", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load_pair() {",
              "    #(Error(_), _) -> 0",
              "    #(Ok(number), _) -> number",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_), _) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the reason in the tuple")
        }),
        it("reports Error(_) inside a list, in a case on a call", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load_all() {",
              "    [Error(_), ..] -> 0",
              "    _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_), ..] -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the reason in the list")
        }),
        it("reports Error(_) as the tail of a list, in a case on a call", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load_all() {",
              "    [_, ..Error(_)] -> 0",
              "    _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_)] -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the reason in the tail")
        }),
        it("reports Error(_) inside a constructor of another module", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case load() {",
              "    option.Some(Error(_)) -> 0",
              "    _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_)) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the reason inside option.Some")
        }),
        it("reports Error(_) with a guard", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String, strict: Bool) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    Error(_) if strict -> 0",
              "    Error(reason) -> fail(reason)",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) if strict -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the guarded discard")
        }),
        it("reports Error(_) in one alternative of a clause", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(0) | Error(_) -> 0",
              "    Ok(number) -> number",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the discard in the alternative")
        }),
        it("reports _ next to Ok when no pattern names Error", fn() {
          // Arrange
          // Each Error of the call comes to the _.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    _ -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(at: "_ -> 0", message: discard_message),
          ])
          |> or_fail_with("Expected the catch-all")
        }),
        it("reports _reason next to Ok when no pattern names Error", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    _reason -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "_reason -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the named catch-all")
        }),
        it("reports the catch-all pattern itself, not the case", fn() {
          // Arrange
          // The span is `_` on line 4.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    _ -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> map(get_problems)
          |> should
          |> be_ok()
          |> problem_spans()
          |> be_equal([Span(start: 84, end: 85)])
          |> or_fail_with("Expected the span of the catch-all")
        }),
        it("reports _ next to Ok that has a guard", fn() {
          // Arrange
          // The _ gets each Error, and also the numbers below one.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) if number > 0 -> number",
              "    _ -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(at: "_ -> 0", message: discard_message),
          ])
          |> or_fail_with("Expected the catch-all after a guard")
        }),
        it("reports only the pattern of the subject that is a call", fn() {
          // Arrange
          // `found` is a name, so its Error(_) gets no report.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String, found: Result(Int, String)) -> Int {",
              "  case parse(text), found {",
              "    Error(_), Error(_) -> 0",
              "    _, _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_), Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected one report, for the call")
        }),
        it("reports a case on a call that is itself a subject", fn() {
          // Arrange
          // The inner case is on a call. The outer _ has no Ok next to it.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case case parse(text) {",
              "    Error(_) -> 0",
              "    Ok(value) -> value",
              "  } {",
              "    _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the inner case")
        }),
        it("reports Error(_) when Error is imported under another name", fn() {
          // Arrange
          // `Error as Failure` binds Failure. Error is still the one of Result.
          let snapshot =
            create_kit_sample([
              "import level.{Error as Failure}",
              "",
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected the Result constructor")
        }),
      ]),
      group("correct code that looks wrong", [
        it("passes Error(_) as a name that is passed up", fn() {
          // Arrange
          // Part 1: the whole failure goes up.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Result(Int, String) {",
              "  case parse(text) {",
              "    Ok(number) -> Ok(number * 2)",
              "    Error(_) as failure -> failure",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the reason goes up")
        }),
        it("passes Error(_) in a case on a name that keeps the reason", fn() {
          // Arrange
          // Part 1: `found` still holds the reason.
          let snapshot =
            create_kit_sample([
              "pub fn keep(found: Result(Int, String)) -> Result(Int, String) {",
              "  case found {",
              "    Ok(_) -> Ok(1)",
              "    Error(_) -> found",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the name keeps the reason")
        }),
        it(
          "passes _ next to Ok in a case on a name that keeps the reason",
          fn() {
            // Arrange
            // `found` holds the reason, so the _ loses nothing for good.
            let snapshot =
              create_kit_sample([
                "pub fn count(found: Result(Int, String)) -> Int {",
                "  case found {",
                "    Ok(number) -> number",
                "    _ -> 0",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report: the name keeps the reason")
          },
        ),
        it("passes Error(_) after the reason went to the log", fn() {
          // Arrange
          // Part 1 and 6.1: the Result has a name first.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  let found = parse(text)",
              "  log(found)",
              "  case found {",
              "    Ok(number) -> number",
              "    Error(_) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the reason is in the log")
        }),
        it("passes a function that asks only if a Result failed", fn() {
          // Arrange
          // Part 1: the caller keeps the reason.
          let snapshot =
            create_kit_sample([
              "pub fn has_failed(found: Result(value, reason)) -> Bool {",
              "  case found {",
              "    Ok(_) -> False",
              "    Error(_) -> True",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the caller keeps the reason")
        }),
        it(
          "passes Error(_) of a custom type with its own Error constructor",
          fn() {
            // Arrange
            // Part 1: the module declares Error, so it is not the one of Result.
            let snapshot =
              create_kit_sample([
                "pub type Level {",
                "  Error(code: Int)",
                "  Warning",
                "}",
                "",
                "pub fn is_error() -> Bool {",
                "  case get_level() {",
                "    Error(_) -> True",
                "    Warning -> False",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report for the own constructor")
          },
        ),
        it(
          "passes Error(_) when another module gives the Error constructor",
          fn() {
            // Arrange
            let snapshot =
              create_kit_sample([
                "import level.{Error, Warning}",
                "",
                "pub fn is_error() -> Bool {",
                "  case get_level() {",
                "    Error(_) -> True",
                "    Warning -> False",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report for the imported constructor")
          },
        ),
        it(
          "passes Error(_) when an import names another constructor Error",
          fn() {
            // Arrange
            let snapshot =
              create_kit_sample([
                "import level.{Failure as Error}",
                "",
                "pub fn is_error() -> Bool {",
                "  case get_level() {",
                "    Error(_) -> True",
                "    _ -> False",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report for the alias")
          },
        ),
        it(
          "passes _ next to Ok when the module has its own Ok constructor",
          fn() {
            // Arrange
            let snapshot =
              create_kit_sample([
                "pub type Check {",
                "  Ok(Int)",
                "  Bad",
                "}",
                "",
                "pub fn count() -> Int {",
                "  case run_check() {",
                "    Ok(number) -> number",
                "    _ -> 0",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report for the own Ok")
          },
        ),
        it("passes Error(Nil), the pattern for a call with no reason", fn() {
          // Arrange
          // 6.1: with no reason, write Nil.
          let snapshot =
            create_kit_sample([
              "pub fn get_count(counts: Dict(String, Int), name: String) -> Int {",
              "  case get(counts, name) {",
              "    Ok(count) -> count",
              "    Error(Nil) -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for Error(Nil)")
        }),
        it("passes a reason that has a name and is used", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Result(Int, String) {",
              "  case parse(text) {",
              "    Ok(number) -> Ok(number)",
              "    Error(reason) -> Error(reason)",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for a named reason")
        }),
        it("passes a case that handles one reason and passes up the rest", fn() {
          // Arrange
          // 6.1: the correct example.
          let snapshot =
            create_kit_sample([
              "pub fn load_port(path: String) -> Result(Int, SettingsError) {",
              "  case load_settings(path) {",
              "    Ok(settings) -> Ok(settings.port)",
              "    Error(FileMissing) -> Ok(3000)",
              "    Error(reason) -> Error(reason)",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for the example of 6.1")
        }),
        it("passes a variable next to Ok, which passes the reason on", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String) -> Int {",
              "  case parse(text) {",
              "    Ok(number) -> number",
              "    other -> recover(other)",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the variable keeps the reason")
        }),
        it("passes a lone _ on a call, which may not be a Result", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run() -> Int {",
              "  case run_job() {",
              "    _ -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report without Ok")
        }),
        it("passes a case on a constructor, which calls nothing", fn() {
          // Arrange
          // `Wrapped(found)` makes a value, and `found` keeps the reason.
          let snapshot =
            create_kit_sample([
              "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
              "  case Wrapped(found) {",
              "    Wrapped(Error(_)) -> found",
              "    Wrapped(Ok(_)) -> found",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for a constructor")
        }),
        it("passes a case on a pipe into a constructor", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
              "  case found |> Wrapped {",
              "    Wrapped(Error(_)) -> found",
              "    Wrapped(Ok(_)) -> found",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for a piped constructor")
        }),
        it("passes a case on a pipe into a constructor of another module", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
              "  case found |> box.Wrapped {",
              "    box.Wrapped(Error(_)) -> found",
              "    box.Wrapped(Ok(_)) -> found",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for a qualified constructor")
        }),
        it("passes a case on a pipe into a captured constructor", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn run(found: Result(Int, String)) -> Result(Int, String) {",
              "  case found |> Pair(_, 1) {",
              "    Pair(Error(_), _) -> found",
              "    Pair(Ok(_), _) -> found",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for a captured constructor")
        }),
        it("passes a qualified Error pattern, which may be another type", fn() {
          // Arrange
          let snapshot =
            create_kit_sample([
              "pub fn is_error() -> Bool {",
              "  case get_level() {",
              "    level.Error(_) -> True",
              "    _ -> False",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report for level.Error")
        }),
        it(
          "passes patterns of strings, numbers, lists and bits on a call",
          fn() {
            // Arrange
            // The walk enters each kind of pattern and finds no Error.
            let snapshot =
              create_kit_sample([
                "pub fn run() -> Int {",
                "  case read() {",
                "    <<_, rest:bits>> -> 0",
                "    _ -> 1",
                "  }",
                "  case read_text() {",
                "    \"a\" <> rest -> 1",
                "    \"b\" -> 2",
                "    _ -> 3",
                "  }",
                "  case read_number() {",
                "    1 -> 1",
                "    1.5 -> 2",
                "    number -> number",
                "  }",
                "  case read_list() {",
                "    [first, ..rest] -> first",
                "    [] -> 0",
                "  }",
                "}",
              ])

            // Act
            let problems =
              snapshot
              |> run_rule(no_error_discard())

            // Assert
            problems
            |> should
            |> have_problems([])
            |> or_fail_with("Expected no report for patterns with no Error")
          },
        ),
      ]),
      group("the limits of the claim", [
        it("leaves a catch-all alone when a pattern names Error", fn() {
          // Arrange
          // The claim covers _ only when no pattern names Error. This _ drops
          // the other reasons, and a reader must find that.
          let snapshot =
            create_kit_sample([
              "pub fn load_port(path: String) -> Int {",
              "  case load_settings(path) {",
              "    Ok(settings) -> settings.port",
              "    Error(FileMissing) -> 3000",
              "    _ -> 1",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the claim leaves this out")
        }),
        it("leaves a catch-all alone in a case on two subjects", fn() {
          // Arrange
          // With two subjects, a _ can stand for the subject that is not the call.
          let snapshot =
            create_kit_sample([
              "pub fn run(text: String, strict: Bool) -> Int {",
              "  case parse(text), strict {",
              "    Ok(number), _ -> number",
              "    _, _ -> 0",
              "  }",
              "}",
            ])

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected no report: the claim needs one subject")
        }),
        it("finds the one discard on a call in the kitchen sink", fn() {
          // Arrange
          // The kitchen sink has each kind of expression. Its constant case is on
          // no call, so only the case on load(assigned) counts.
          let snapshot = create_kit_sample(get_discard_lines())

          // Act
          let problems =
            snapshot
            |> run_rule(no_error_discard())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "Error(_) -> 0",
              message: discard_message,
            ),
          ])
          |> or_fail_with("Expected only the case on a call")
        }),
      ]),
    ]),
    // The rule Functions.NoFixedOption: no `Option` parameter gets the same kind of value from each call.
    group("Functions.NoFixedOption", [
      it("reports a parameter that each call gives None", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
            "",
            "pub fn send_reset(to: String) -> Nil {",
            "  to |> send_mail(None)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn send_mail",
            message: "each call of send_mail gives None for copy_to: remove the parameter",
          ),
        ])
        |> or_fail_with("Expected copy_to to be reported")
      }),
      it("reports a parameter that each call gives Some", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, copy_to: Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn send_mail",
            message: "each call of send_mail gives Some for copy_to: take the value without Option",
          ),
        ])
        |> or_fail_with("Expected a labelled Some to be reported")
      }),
      it("accepts calls that give both", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
            "",
            "pub fn send_team(to: String) -> Nil {",
            "  send_mail(to, Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an optional value to pass")
      }),
      it("accepts a call that gives a variable", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String, copy: Option(String)) -> Nil {",
            "  send_mail(to, copy)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an unknown value to pass")
      }),
      it("accepts a public function, which other modules call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
            "",
            "pub fn send_welcome(to: String) -> Nil {",
            "  send_mail(to, None)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a public function to pass")
      }),
      it("accepts a function that the module passes as a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_all(to: List(String)) -> Nil {",
            "  each(to, send_mail(_, None))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a capture to stop the rule")
      }),
      it("accepts a private function that nothing calls", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function with no call to pass")
      }),
      it("reports a call through a pipe into a capture", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  to |> send_mail(_, None)",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn send_mail",
            message: "each call of send_mail gives None for copy_to: remove the parameter",
          ),
        ])
        |> or_fail_with(
          "Expected the value of the pipe to fill the hole of the capture",
        )
      }),
      it("reports a shorthand label that gives None", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  let copy_to = None",
            "  send_mail(to, copy_to:)",
            "}",
            "",
            "fn send_mail(to: String, copy_to copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a shorthand label to give a variable, which is unknown",
        )
      }),
      it("accepts a pipe into an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn send_welcome(to: String) -> Nil {",
            "  to |> fn(name) { send_mail(name, None) }",
            "}",
            "",
            "pub fn send_team(to: String) -> Nil {",
            "  send_mail(to, Some(\"team\"))",
            "}",
            "",
            "fn send_mail(to: String, copy_to: Option(String)) -> Nil {",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_option())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the call in the anonymous function to count")
      }),
    ]),
    // The rule Functions.NoFixedText: no parameter that only picks a branch of a `case` gets a fixed text from each call.
    group("Functions.NoFixedText", [
      it(
        "reports a text that each call fixes and that only picks a branch",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn log_start() -> Int {",
              "  get_level(\"info\")",
              "}",
              "",
              "pub fn log_stop() -> Int {",
              "  get_level(\"error\")",
              "}",
              "",
              "fn get_level(name: String) -> Int {",
              "  case name {",
              "    \"info\" -> 1",
              "    _ -> 2",
              "  }",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_fixed_text())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn get_level",
              message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
            ),
          ])
          |> or_fail_with("Expected the fixed text to be reported")
        },
      ),
      it("accepts a fixed text that no case reads", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn greet() -> String {",
            "  add_greeting(\"Ada\")",
            "}",
            "",
            "fn add_greeting(name: String) -> String {",
            "  \"Hello \" <> name",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text that the function only joins to pass")
      }),
      it("accepts a call that gives a variable", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log(level: String) -> Int {",
            "  get_level(level)",
            "}",
            "",
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text from outside to pass")
      }),
      it("accepts a public function, which other modules call", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
            "",
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a public function to pass")
      }),
      it("reports a text that a pipe gives", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  \"info\" |> get_level",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn get_level",
            message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
          ),
        ])
        |> or_fail_with("Expected a text through a pipe to count")
      }),
      it("accepts a label for people that the function also writes", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn show_total(total: String) -> String {",
            "  render_line(\"Total\", total)",
            "}",
            "",
            "pub fn show_note(note: String) -> String {",
            "  render_line(\"\", note)",
            "}",
            "",
            "fn render_line(label: String, value: String) -> String {",
            "  case label {",
            "    \"\" -> value",
            "    _ -> label <> \": \" <> value",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a label for people to pass")
      }),
      it("accepts a text that a pattern binds", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn show_total(total: String) -> String {",
            "  render_line(\"Total\", total)",
            "}",
            "",
            "pub fn show_note(note: String) -> String {",
            "  render_line(\"\", note)",
            "}",
            "",
            "fn render_line(label: String, value: String) -> String {",
            "  case label {",
            "    \"\" -> value",
            "    text -> text <> \": \" <> value",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text that a pattern binds to pass")
      }),
      it("accepts a text that a pattern splits", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> String {",
            "  case name {",
            "    \"info\" -> \"1\"",
            "    \"e\" <> rest -> rest",
            "    _ -> \"2\"",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text that a pattern splits to pass")
      }),
      it("accepts a text that a guard reads", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ if name == \"error\" -> 2",
            "    _ -> 3",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text that a guard reads to pass")
      }),
      it("accepts a text that a shorthand argument passes on", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> count_level(name:)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text in a shorthand argument to pass")
      }),
      it("accepts a function with a definition for each target", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "@target(erlang)",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
            "",
            "@target(javascript)",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" -> 1",
            "    _ -> 3",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a function for each target to pass")
      }),
      it("reports a text that one of two subjects only compares", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\", True)",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\", False)",
            "}",
            "",
            "fn get_level(name: String, loud: Bool) -> Int {",
            "  case name, loud {",
            "    \"info\", True -> 1",
            "    \"info\", False -> 2",
            "    _, _ -> 3",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn get_level",
            message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
          ),
        ])
        |> or_fail_with(
          "Expected the text of a case with two subjects to be reported",
        )
      }),
      it("reports a text that alternatives compare", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> Int {",
            "  case name {",
            "    \"info\" | \"debug\" -> 1",
            "    _ -> 2",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn get_level",
            message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
          ),
        ])
        |> or_fail_with(
          "Expected a text that alternatives compare to be reported",
        )
      }),
      it(
        "accepts a text that a shorthand argument of a capture passes on",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn log_start() -> Int {",
              "  get_level(\"info\")",
              "}",
              "",
              "pub fn log_stop() -> Int {",
              "  get_level(\"error\")",
              "}",
              "",
              "fn get_level(name: String) -> List(Int) {",
              "  case name {",
              "    \"info\" -> [1]",
              "    _ -> map([1], count_level(name:, _))",
              "  }",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_fixed_text())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with("Expected a text in a capture to pass")
        },
      ),
      it("accepts a text that a record update passes on", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn log_start() -> Int {",
            "  get_level(\"info\")",
            "}",
            "",
            "pub fn log_stop() -> Int {",
            "  get_level(\"error\")",
            "}",
            "",
            "fn get_level(name: String) -> Level {",
            "  case name {",
            "    \"info\" -> base",
            "    _ -> Level(..base, name:)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_fixed_text())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a text in a record update to pass")
      }),
      it(
        "reports a text when other arguments of the function have labels",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn log_start() -> Int {",
              "  get_level(\"info\")",
              "}",
              "",
              "pub fn log_stop() -> Int {",
              "  get_level(\"error\")",
              "}",
              "",
              "fn get_level(name: String) -> Level {",
              "  case name {",
              "    \"info\" -> count_level(level: 1)",
              "    _ -> Level(..base, size: 2)",
              "  }",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_fixed_text())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn get_level",
              message: "each call of get_level gives a fixed text for name, and get_level uses it only to pick a branch of a case: make name a custom type",
            ),
          ])
          |> or_fail_with(
            "Expected other labelled arguments not to hide the text",
          )
        },
      ),
    ]),
    // The rule Lint.NoHiddenUnusedParameter: a private function that the module only calls has no `_` parameter.
    group("Lint.NoHiddenUnusedParameter", [
      it(
        "reports a hidden parameter of a function that the module only calls",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn get_total(order: Order) -> Int {",
              "  add_tax(order.total, 20)",
              "}",
              "",
              "fn add_tax(total: Int, _rate: Int) -> Int {",
              "  total",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_hidden_unused_parameter())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "fn add_tax",
              message: "_rate is never used, and each use of add_tax is a call: remove the parameter from add_tax and from each call",
            ),
          ])
          |> or_fail_with("Expected _rate to be reported")
        },
      ),
      it("reports a hidden parameter of a function that a pipe calls", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_total(order: Order) -> Int {",
            "  order.total |> add_tax(20)",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fn add_tax",
            message: "_rate is never used, and each use of add_tax is a call: remove the parameter from add_tax and from each call",
          ),
        ])
        |> or_fail_with("Expected a call through a pipe to count as a call")
      }),
      it("accepts a function that the module passes as a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_totals(orders: List(Int)) -> List(Int) {",
            "  fold(orders, [], add_total)",
            "}",
            "",
            "fn add_total(totals: List(Int), _total: Int) -> List(Int) {",
            "  totals",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected an interface to be able to need the parameter",
        )
      }),
      it("accepts a function that a capture uses", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_totals(orders: List(Int)) -> List(Int) {",
            "  map(orders, add_tax(_, 20))",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected a capture to count as a use that is not a call",
        )
      }),
      it("accepts a public function, which other modules can use", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a public function to pass")
      }),
      it("accepts a function that a constant names", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "const handler = add_tax",
            "",
            "pub fn get_total(order: Order) -> Int {",
            "  add_tax(order.total, 20)",
            "}",
            "",
            "fn add_tax(total: Int, _rate: Int) -> Int {",
            "  total",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a constant to be a use that is not a call")
      }),
      it("accepts an external function that the module only calls", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn save(key: String) -> Nil {",
            "  put_term(key, 1)",
            "}",
            "",
            "@external(erlang, \"persistent_term\", \"put\")",
            "fn put_term(key: String, _value: Int) -> Nil",
          ])

        // Act
        let problems = run_rule(sample, no_hidden_unused_parameter())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with(
          "Expected an external function to pass, as its other code needs the parameter",
        )
      }),
      it(
        "accepts a parameter that the definition for another target uses",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "pub fn show_time() -> String {",
              "  read_clock(\"UTC\")",
              "}",
              "",
              "@target(erlang)",
              "fn read_clock(zone: String) -> String {",
              "  zone",
              "}",
              "",
              "@target(javascript)",
              "fn read_clock(_zone: String) -> String {",
              "  \"now\"",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_hidden_unused_parameter())

          // Assert
          problems
          |> should
          |> have_problems([])
          |> or_fail_with(
            "Expected a parameter of a function for each target to pass",
          )
        },
      ),
    ]),
    // The rule Lint.NoKeptCapture: a capture goes straight to a function.
    group("Lint.NoKeptCapture", [
      it("reports a capture that a function returns", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn create_discount(percent: Int) -> fn(Order) -> Order {",
            "  discount_order(_, percent)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "discount_order(_, percent)",
            message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
          ),
        ])
        |> or_fail_with("Expected the returned capture to be reported")
      }),
      it("reports a capture that a let keeps", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn discount_orders(orders: List(Order), percent: Int) -> List(Order) {",
            "  let discount = discount_order(_, percent)",
            "  map(orders, discount)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "discount_order(_, percent)",
            message: "a let keeps this capture, so it is a closure: pass it straight to a function",
          ),
        ])
        |> or_fail_with("Expected the kept capture to be reported")
      }),
      it("reports a capture that a branch of a case returns", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn create_rule(percent: Int) -> fn(Order) -> Order {",
            "  case percent {",
            "    0 -> keep_order",
            "    _ -> discount_order(_, percent)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "discount_order(_, percent)",
            message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
          ),
        ])
        |> or_fail_with(
          "Expected the capture in the last branch to be reported",
        )
      }),
      it("accepts a capture that goes straight to a function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn discount_orders(orders: List(Order), percent: Int) -> List(Order) {",
            "  map(orders, discount_order(_, percent))",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a passed capture to pass")
      }),
      it("accepts a pipe into a capture as the last step", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn discount_first(order: Order, percent: Int) -> Order {",
            "  order |> discount_order(_, percent)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a pipe that calls the capture to pass")
      }),
      it("reports a capture that an anonymous function returns", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn create_rules(percents: List(Int)) -> List(fn(Order) -> Order) {",
            "  map(percents, fn(percent) { discount_order(_, percent) })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "discount_order(_, percent)",
            message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
          ),
        ])
        |> or_fail_with(
          "Expected the capture at the end of the anonymous function to be reported",
        )
      }),
      it("reports a capture at the end of a block", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn create_rule(percent: Int) -> fn(Order) -> Order {",
            "  {",
            "    let rate = percent * 2",
            "    discount_order(_, rate)",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "discount_order(_, rate)",
            message: "this capture is returned, so the caller gets a closure: return a value, or pass the capture straight to a function",
          ),
        ])
        |> or_fail_with(
          "Expected the capture at the end of the block to be reported",
        )
      }),
      it("accepts a function that ends with a let", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn count(items: List(Int)) -> Int {",
            "  let total = length(items)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_kept_capture())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a let at the end to give no capture")
      }),
    ]),
    // The rule Lint.NoLetAssert: the code has no `let assert`.
    group("Lint.NoLetAssert", [
      it("reports a value that must have one shape", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_first(items: List(Int)) -> Int {",
            "  let assert [first, ..] = items",
            "  first",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_let_assert())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "let assert",
            message: "let assert crashes when the value has another shape: use a case, and return a Result",
          ),
        ])
        |> or_fail_with("Expected the let assert to be reported")
      }),
      it("reports a let assert inside an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_firsts(lists: List(List(Int))) -> List(Int) {",
            "  map(lists, fn(items) {",
            "    let assert [first, ..] = items",
            "    first",
            "  })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_let_assert())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "let assert",
            message: "let assert crashes when the value has another shape: use a case, and return a Result",
          ),
        ])
        |> or_fail_with(
          "Expected the let assert in the anonymous function to be reported",
        )
      }),
      it("leaves a plain assert to its own rule", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn check_size(size: Int) -> Nil {",
            "  assert size > 0",
            "  let doubled = size * 2",
            "  Nil",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_let_assert())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected assert and let to pass")
      }),
    ]),
    // The Lint.NoNestedCase rule: a case inside a case is factored into a
    // helper. The fixtures here are the embarrassments: the plan's example,
    // the cases that sit in subjects and guards, the callback that must not
    // fire, and a kitchen sink that walks every expression variant.
    group("Lint.NoNestedCase", [
      it("reports a case inside a block in a clause body", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn grade(score: Int) -> String {",
            "  case score {",
            "    1 -> {",
            "      case score {",
            "        _ -> \"low\"",
            "      }",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "case score {\n        _ -> \"low\"",
            message: nested_message,
          ),
        ])
        |> or_fail_with("Expected the case in the block to count as nested")
      }),
      it("reports a nested case in a test module", fn() {
        // Arrange
        let snapshot =
          create_kit_sample_with(name: "grade_test", kind: Test, lines: [
            "pub fn grade_test() -> String {",
            "  case 1 {",
            "    1 -> case 2 {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case 2 {", message: nested_message),
        ])
        |> or_fail_with("Expected the rule to check test modules too")
      }),
      it("reports a case inside a clause body", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn grade(score: Int) -> String {",
            "  case score {",
            "    1 -> case score {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "case score {\n      _ -> \"low\"",
            message: nested_message,
          ),
        ])
        |> or_fail_with("Expected exactly one problem for the nested case")
      }),
      it("reports the inner case with the standard message", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn grade(score: Int) -> String {",
            "  case score {",
            "    1 -> case score {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "case score {\n      _ -> \"low\"",
            message: nested_message,
          ),
        ])
        |> or_fail_with("Expected the rule's standard message")
      }),
      it("reports the inner case's span", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn grade(score: Int) -> String {",
            "  case score {",
            "    1 -> case score {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> map(get_problems)
        |> should
        |> be_ok()
        |> problem_spans()
        |> be_equal([get_inner_case_span()])
        |> or_fail_with("Expected the inner case's span, byte 61 to 96")
      }),
      it("attaches the file, rule, and default severity to the problem", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn grade(score: Int) -> String {",
            "  case score {",
            "    1 -> case score {",
            "      _ -> \"low\"",
            "    }",
            "    _ -> \"high\"",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> map(get_problems)
        |> should
        |> be_equal(
          Ok([
            Problem(
              suggestion: None,
              part: None,
              path: "test.gleam",
              rule: "Lint.NoNestedCase",
              severity: severity.Error,
              span: get_inner_case_span(),
              line: 3,
              column: 10,
              message: nested_message,
              code: "    1 -> case score {",
            ),
          ]),
        )
        |> or_fail_with(
          "Expected the problem to carry file, rule, and severity",
        )
      }),
      it("reports a case in a clause guard", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn pick(input: Int) -> Int {",
            "  case input {",
            "    x if case x {",
            "      _ -> True",
            "    } -> x",
            "    _ -> 0",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case x {", message: nested_message),
        ])
        |> or_fail_with("Expected the guard case to be reported")
      }),
      it("reports a case in a case subject", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn pick(input: Int) -> Int {",
            "  case case input {",
            "    _ -> 1",
            "  } {",
            "    _ -> 2",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case input {", message: nested_message),
        ])
        |> or_fail_with("Expected the subject case to be reported")
      }),
      it("reports a case inside an anonymous function inside a clause", fn() {
        // Arrange
        // the depth of the walk does not reset at the anonymous
        // function boundary, so this is nested.
        let snapshot =
          create_kit_sample([
            "pub fn pick(input: Int) -> fn(Int) -> Int {",
            "  case input {",
            "    _ -> fn(x) {",
            "      case x {",
            "        _ -> 1",
            "      }",
            "    }",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case x {", message: nested_message),
        ])
        |> or_fail_with("Expected the callback case to be reported")
      }),
      it("reports a case nested in a constant", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub const nested = case 1 {",
            "  _ -> case 2 {",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case 2 {", message: nested_message),
        ])
        |> or_fail_with("Expected the constant case to be reported")
      }),
      it("passes sibling cases in different functions", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn first(input: Int) -> Int {",
            "  case input {",
            "    _ -> 1",
            "  }",
            "}",
            "",
            "pub fn second(input: Int) -> Int {",
            "  case input {",
            "    _ -> 2",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected sibling cases to pass")
      }),
      it("passes a case in a callback argument outside any clause", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn run(f: fn(Int) -> Int, value: Int) -> Int {",
            "  f(value)",
            "}",
            "",
            "pub fn pick(input: Int) -> Int {",
            "  run(fn(x) {",
            "    case x {",
            "      _ -> 1",
            "    }",
            "  }, input)",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the callback case to pass")
      }),
      it("passes a case in a list literal at the top of a function", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn pick(input: Int) -> List(Int) {",
            "  [case input {",
            "    _ -> 1",
            "  }]",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the list case to pass")
      }),
      it("passes a single top-level case", fn() {
        // Arrange
        let snapshot =
          create_kit_sample([
            "pub fn pick(input: Int) -> Int {",
            "  case input {",
            "    _ -> 1",
            "  }",
            "}",
          ])

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a single case to pass")
      }),
      it("reports every nesting in the kitchen sink and nothing else", fn() {
        // Arrange
        // one module that walks every statement kind and every
        // expression variant of the walker. Three cases sit inside cases:
        // the constant's inner case, the subject case, and the guard case.
        let snapshot = create_kit_sample(get_nested_case_lines())

        // Act
        let problems =
          snapshot
          |> run_rule(no_nested_case(max_depth: 1))

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(at: "case 2 {", message: nested_message),
          create_expected_problem(
            at: "case input {\n    _ -> 1\n  } {",
            message: nested_message,
          ),
          create_expected_problem(at: "case x {", message: nested_message),
        ])
        |> or_fail_with(
          "Expected three nested cases: the constant, the subject, the guard",
        )
      }),
    ]),
    // The rule Types.NoPairedOptions: no two `Option` fields are both set or both empty at each place that builds them.
    group("Types.NoPairedOptions", [
      it("reports two fields that each place sets together", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub opaque type Order {",
            "  Order(id: Int, paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_open(id: Int) -> Order {",
            "  Order(id: id, paid_on: None, receipt: None)",
            "}",
            "",
            "pub fn create_paid(id: Int, day: String) -> Order {",
            "  Order(id, Some(day), Some(\"receipt\"))",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "pub opaque type Order",
            message: "each place that builds Order sets both paid_on and receipt, or leaves both empty: put them together in one Option of a type of their own",
          ),
        ])
        |> or_fail_with("Expected the pair to be reported")
      }),
      it("accepts a place that sets one field and leaves the other empty", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_orders() -> List(Order) {",
            "  [Order(None, None), Order(Some(\"day\"), None)]",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a mixed place to pass")
      }),
      it("accepts a place that gives a variable", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_order(day: Option(String)) -> Order {",
            "  Order(day, None)",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected an unknown value to stop the rule")
      }),
      it("accepts a record update that sets one of the two", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
            "",
            "pub fn pay(order: Order) -> Order {",
            "  Order(..order, paid_on: Some(\"day\"))",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected the update to keep the other field unknown")
      }),
      it("accepts a public type, which users can build", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a public type to pass")
      }),
      it("accepts a constructor that the module passes as a value", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "type Order {",
            "  Order(paid_on: Option(String), receipt: Option(String))",
            "}",
            "",
            "pub fn create_empty() -> Order {",
            "  Order(None, None)",
            "}",
            "",
            "pub fn get_builder() -> fn(Option(String), Option(String)) -> Order {",
            "  Order",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_paired_options())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected a use that is not a call to stop the rule")
      }),
      it(
        "names the fields with a label when a constructor also has fields without one",
        fn() {
          // Arrange
          let sample =
            create_kit_sample_with(name: "shop", kind: Source, lines: [
              "type Order {",
              "  Order(Int, paid_on: Option(String), receipt: Option(String))",
              "}",
              "",
              "pub fn create_empty() -> Order {",
              "  Order(1, None, None)",
              "}",
              "",
              "pub fn create_paid() -> Order {",
              "  Order(2, paid_on: Some(\"day\"), receipt: Some(\"receipt\"))",
              "}",
            ])

          // Act
          let problems = run_rule(sample, no_paired_options())

          // Assert
          problems
          |> should
          |> have_problems([
            create_expected_problem(
              at: "type Order",
              message: "each place that builds Order sets both paid_on and receipt, or leaves both empty: put them together in one Option of a type of their own",
            ),
          ])
          |> or_fail_with(
            "Expected the fields with a label to be found after a field without one",
          )
        },
      ),
    ]),
    // The rule Lint.NoPanic: the code has no `panic`.
    group("Lint.NoPanic", [
      it("reports a panic in a branch of a case", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price(size: Int) -> Int {",
            "  case size {",
            "    1 -> 10",
            "    _ -> panic",
            "  }",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_panic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "panic",
            message: "panic stops the program: return a Result",
          ),
        ])
        |> or_fail_with("Expected the panic to be reported")
      }),
      it("reports a panic with a message", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price() -> Int {",
            "  panic as \"no price\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_panic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "panic as",
            message: "panic stops the program: return a Result",
          ),
        ])
        |> or_fail_with("Expected a panic with a message to be reported")
      }),
      it("reports a panic inside an anonymous function", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_prices(sizes: List(Int)) -> List(Int) {",
            "  map(sizes, fn(size) { panic })",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_panic())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "panic }",
            message: "panic stops the program: return a Result",
          ),
        ])
        |> or_fail_with(
          "Expected the panic in the anonymous function to be reported",
        )
      }),
      it("accepts the word panic in a name and in a text", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn handle_panic(panic_count: Int) -> String {",
            "  \"panic\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_panic())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the keyword to count")
      }),
    ]),
    // The rule Lint.NoTodo: the code has no `todo`.
    group("Lint.NoTodo", [
      it("reports a function that is not written yet", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price() -> Int {",
            "  todo",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_todo())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "todo",
            message: "todo crashes when the code runs: write the code, or leave the function out",
          ),
        ])
        |> or_fail_with("Expected the todo to be reported")
      }),
      it("reports a todo with a message", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn get_price() -> Int {",
            "  todo as \"later\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_todo())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "todo as",
            message: "todo crashes when the code runs: write the code, or leave the function out",
          ),
        ])
        |> or_fail_with("Expected a todo with a message to be reported")
      }),
      it("accepts the word todo in a name and in a text", fn() {
        // Arrange
        let sample =
          create_kit_sample_with(name: "shop", kind: Source, lines: [
            "pub fn count_todos(todo_list: List(String)) -> String {",
            "  \"todo\"",
            "}",
          ])

        // Act
        let problems = run_rule(sample, no_todo())

        // Assert
        problems
        |> should
        |> have_problems([])
        |> or_fail_with("Expected only the keyword to count")
      }),
    ]),
  ])
}
