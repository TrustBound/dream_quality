//// The rule Erlang.NoAnonymousFun reads each Erlang file. The tests give it
//// correct code that looks wrong first: types of functions, references,
//// strings, characters and comments.

import dream_quality/rules/erlang.{no_anonymous_fun}
import dream_quality/sample.{create_expected_problem, create_sample, run_rule}
import dream_test/matchers.{or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import matchers/have_problems.{have_problems}

pub fn tests() -> TestSuite {
  describe("anonymous functions in Erlang", [
    it("reports an anonymous function in a function body", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-module(shop_ffi).\n\nlabels(Orders) ->\n    lists:map(fun(Order) -> Order end, Orders).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun(Order)",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("reports an anonymous function with a name for itself", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "count(N) ->\n    Loop = fun Loop(0) -> done; Loop(M) -> Loop(M - 1) end,\n    Loop(N).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun Loop(0)",
          message: "this is an anonymous function with a name: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it(
      "reports an anonymous function whose name starts with an underscore",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "count(N) ->\n    F = fun _Loop(0) -> done end,\n    F(N).\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun _Loop(0)",
            message: "this is an anonymous function with a name: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function whose parenthesis is on the next line",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "labels(Orders) ->\n    lists:map(fun\n        (Order) -> Order end, Orders).\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function with a space before its parenthesis",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "labels(Orders) ->\n    lists:map(fun (Order) -> Order end, Orders).\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun (Order)",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it("reports each anonymous function of a file on its own line", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "first() ->\n    fun() -> 1 end.\nsecond() ->\n    fun() -> 2 end.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> 1",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
        create_expected_problem(
          at: "fun() -> 2",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it(
      "reports an anonymous function after a form that ends at the end of a comment line",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "-module(shop_ffi).% the module\nlabels() ->\n    fun() -> 1 end.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> 1",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function in a file with Windows line ends on its own line",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "-module(shop_ffi).\r\n\r\nlabels() ->\r\n    fun() -> 1 end.\r\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> 1",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it("reports an anonymous function after a dot of a number", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "rate() ->\n    X = 1.5,\n    fun() -> X end.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> X",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("reports an anonymous function after a field of a record", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "total(Order) ->\n    T = Order#order.total,\n    fun() -> T end.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> T",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("reports an anonymous function after a dot as a character", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "dot() ->\n    D = $.,\n    fun() -> D end.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> D",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("reports an anonymous function after a quote as a character", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "quote() ->\n    Q = $\", R = $',\n    fun() -> {Q, R} end.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> {Q, R}",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it(
      "reports an anonymous function after a percent sign as a character",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "percent() ->\n    P = $%,\n    fun() -> P end.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> P",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function after an escaped backslash as a character",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "slash() ->\n    S = $\\\\,\n    fun() -> S end.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> S",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function after a string with an escaped quote",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "text() ->\n    T = \"a \\\" b\",\n    fun() -> T end.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> T",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it("reports two anonymous functions on one line at their own columns", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "pair() ->\n    {fun() -> 1 end, fun() -> 2 end}.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> 1",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
        create_expected_problem(
          at: "fun() -> 2",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it(
      "reports an anonymous function at its column after letters outside ASCII",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "label() ->\n    {\"é€\", 'ü', fun() -> 1 end}.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> 1",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it(
      "reports an anonymous function after a string over two lines on its own line",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "text() ->\n    T = \"a\nb\",\n    fun() -> T end.\n",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> T",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it("reports an anonymous function after a spec over five lines", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-spec map_all(\n    fun((A) -> B),\n    [A]\n) ->\n    [B].\nmap_all(F, Items) ->\n    lists:map(fun(I) -> F(I) end, Items).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun(I)",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a reference to a function of the module", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels(Orders) ->\n    lists:map(fun format_label/1, Orders).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a reference to a function of another module", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels(Orders) ->\n    lists:map(fun lists:reverse/1, Orders).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a reference whose module and function are variables", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "call(M, F, A) ->\n    G = fun M:F/A,\n    G.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a reference whose module is a macro", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels(Orders) ->\n    lists:map(fun ?MODULE:format_label/1, Orders).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a type of a function in a spec", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-spec map_all(fun((A) -> B), [A]) -> [B].\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a type of a function in a type", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-type mapper() :: fun((integer()) -> integer()).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a type of a function in a callback", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-callback handle(fun(() -> ok)) -> ok.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a type of a function in a record", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-record(job, {run :: fun(() -> ok)}).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a function in a macro, which the rule does not read", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "-define(IDENTITY, fun(X) -> X end).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes the word in a comment", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "% use fun(X) -> X end here\nlabels() -> ok.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes the word in a string", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "text() ->\n    \"a \\\" fun(\".\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes the word as a quoted atom", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "call() ->\n    'fun'(1).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes an atom that ends with the word", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "call() ->\n    my_fun(1),\n    funny(2),\n    fun_call(3).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes an atom with a letter outside ASCII before the word", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "call() ->\n    éfun(1).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes the word in a string after a quote as a character", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "call() ->\n    Q = $\",\n    T = \"fun(\",\n    {Q, T}.\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a file that ends in a sigil", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "text() ->\n    ~b[fun(].\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a file that ends in a triple-quoted string", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "text() ->\n    \"\"\"\n    fun(\n    \"\"\".\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes an empty file", fn() {
      // Arrange
      let sample = create_sample(path: "src/shop_ffi.erl", source: "")

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it(
      "reports an anonymous function before a last dot with nothing after it",
      fn() {
        // Arrange
        let sample =
          create_sample(
            path: "src/shop_ffi.erl",
            source: "labels() ->\n    fun() -> 1 end.",
          )

        // Act
        let problems = run_rule(sample, no_anonymous_fun())

        // Assert
        problems
        |> should
        |> have_problems([
          create_expected_problem(
            at: "fun() -> 1",
            message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
          ),
        ])
        |> or_fail_with("Expected each anonymous function and nothing else")
      },
    ),
    it("reports an anonymous function in a file with no last dot", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels() ->\n    fun() -> 1 end",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([
        create_expected_problem(
          at: "fun() -> 1",
          message: "this is an anonymous function: write a named function, and pass it with fun name/arity",
        ),
      ])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a form that is only a dot", fn() {
      // Arrange
      let sample =
        create_sample(path: "src/shop_ffi.erl", source: ". \nlabels() -> ok.\n")

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a comment on the last line with no line end", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels() -> ok.\n% fun(",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes a string that does not end", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels() ->\n    \"fun(",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
    it("passes an atom after the word, which is no variable", fn() {
      // Arrange
      let sample =
        create_sample(
          path: "src/shop_ffi.erl",
          source: "labels() ->\n    fun format(1).\n",
        )

      // Act
      let problems = run_rule(sample, no_anonymous_fun())

      // Assert
      problems
      |> should
      |> have_problems([])
      |> or_fail_with("Expected each anonymous function and nothing else")
    }),
  ])
}
