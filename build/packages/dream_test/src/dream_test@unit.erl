-module(dream_test@unit).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([describe/2, group/2, it/2, skip/2, before_all/1, before_each/1, after_each/1, after_all/1, with_tags/2, pending/1]).
-moduledoc(~" Unit test DSL (no explicit context).

 This is the default DSL for most users: `describe` + `it` with **0‑argument**
 test bodies.

 - Tests are written as `it(\"does something\", fn() { ... })`
 - Hooks are also **0‑argument** functions (`before_each(fn() { ... })`)
 - Test bodies return `Result(AssertionResult, String)`, and hooks return
   `Result(Nil, String)`, so you can abort early with `Error(\"message\")`
   when prerequisites fail.

 This module builds a `dream_test/suite.TestSuite` under the hood.

 ## When should I use this module?

 - Use `dream_test/unit` for most unit tests.
 - Use `dream_test/unit_context` only when you want a **real context value**
   threaded through hooks and test bodies.

 ## Example

 ### Write a suite and run it <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/describe.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/string

 pub fn tests() -> TestSuite {
   describe(\"String utilities\", [
     it(\"trims whitespace\", fn() {
       \"  hello  \"
       |> string.trim()
       |> should
       |> be_equal(\"hello\")
       |> or_fail_with(\"Should remove surrounding whitespace\")
     }),
     it(\"finds substrings\", fn() {
       \"hello world\"
       |> string.contains(\"world\")
       |> should
       |> be_equal(True)
       |> or_fail_with(\"Should find 'world' in string\")
     }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```").

-spec describe(binary(), list(dream_test@types:node_(nil))) -> dream_test@suite:test_suite().
-doc(~" Create a top-level test suite.

 The returned value is what you pass to `runner.new([ ... ])`.

 ## Example

 ### Write a suite and run it <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/describe.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/string

 pub fn tests() -> TestSuite {
   describe(\"String utilities\", [
     it(\"trims whitespace\", fn() {
       \"  hello  \"
       |> string.trim()
       |> should
       |> be_equal(\"hello\")
       |> or_fail_with(\"Should remove surrounding whitespace\")
     }),
     it(\"finds substrings\", fn() {
       \"hello world\"
       |> string.contains(\"world\")
       |> should
       |> be_equal(True)
       |> or_fail_with(\"Should find 'world' in string\")
     }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `name`: the suite name (shown in reports)
 - `tests`: the suite contents (tests, groups, and hooks)

 ## Returns

 A `TestSuite` you can pass to `runner.new([ ... ])`.").
describe(Name, Tests) ->
    dream_test@suite:from_tree({tree, nil, Name, [], Tests}).

-spec group(binary(), list(dream_test@types:node_(nil))) -> dream_test@types:node_(nil).
-doc(~" Create a nested group inside a suite.

 Groups provide structure (and hook scoping). Hooks declared in an outer group
 apply to tests in inner groups.

 ## Example

 ### Group tests inside a suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/group.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, group, it}

 pub fn tests() -> TestSuite {
   describe(\"Calculator\", [
     group(\"addition\", [
       it(\"adds small numbers\", fn() {
         2 + 3
         |> should
         |> be_equal(5)
         |> or_fail_with(\"2 + 3 should equal 5\")
       }),
       it(\"adds negative numbers\", fn() {
         -2 + -3
         |> should
         |> be_equal(-5)
         |> or_fail_with(\"-2 + -3 should equal -5\")
       }),
     ]),
     group(\"division\", [
       it(\"integer division rounds toward zero\", fn() {
         7 / 2
         |> should
         |> be_equal(3)
         |> or_fail_with(\"7 / 2 should equal 3\")
       }),
     ]),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `name`: the group name (shown in reports and in `types.TestInfo.groups`)
 - `tests`: nested tests/groups/hooks under this group

 ## Returns

 A `UnitNode` you include in the tests of a parent `describe` or `group`.").
group(Name, Tests) ->
    {group, Name, [], Tests}.

-spec it(binary(), fun(() -> {ok, dream_test@types:assertion_result()} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Define a single test case.

 - The body is **0-arg** (`fn() { ... }`)
 - Return `Ok(...)` to indicate an assertion result
 - Return `Error(\"message\")` to abort the test with a message

 ## Example

 ### Write tests with it <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/describe.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/string

 pub fn tests() -> TestSuite {
   describe(\"String utilities\", [
     it(\"trims whitespace\", fn() {
       \"  hello  \"
       |> string.trim()
       |> should
       |> be_equal(\"hello\")
       |> or_fail_with(\"Should remove surrounding whitespace\")
     }),
     it(\"finds substrings\", fn() {
       \"hello world\"
       |> string.contains(\"world\")
       |> should
       |> be_equal(True)
       |> or_fail_with(\"Should find 'world' in string\")
     }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `name`: the test name (shown in reports)
 - `run`: a **0-argument** test body that returns `Result(AssertionResult, String)`

 ## Returns

 A `UnitNode` representing the test.").
it(Name, Run) ->
    {test, Name, [], unit, {no_input, Run}, none, none}.

-spec skipped_test_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
skipped_test_run() ->
    {ok, assertion_skipped}.

-spec skip(binary(), fun(() -> {ok, dream_test@types:assertion_result()} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Define a skipped test.

 `skip` has the same shape as `it` so you can easily switch a test between
 running and skipped without rewriting the test body.

 The provided test body is preserved for that purpose, but it is **not
 executed** while the test is skipped.

 ## Example

 ### Skip a test <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/skip.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it, skip}

 pub fn tests() -> TestSuite {
   describe(\"Skipping tests\", [
     it(\"runs normally\", fn() {
       2 + 3
       |> should
       |> be_equal(5)
       |> or_fail_with(\"2 + 3 should equal 5\")
     }),
     skip(\"not implemented yet\", fn() {
       // This test is skipped - the body is preserved but not executed
       100 + 200
       |> should
       |> be_equal(300)
       |> or_fail_with(\"Should add large numbers\")
     }),
     it(\"also runs normally\", fn() {
       0 + 0
       |> should
       |> be_equal(0)
       |> or_fail_with(\"0 + 0 should equal 0\")
     }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `name`: the test name
 - `run`: a **0-argument** function (accepted but never executed)

 ## Returns

 A `UnitNode` representing a skipped test (`AssertionSkipped`).").
skip(Name, Run) ->
    Node = it(Name, Run),
    case Node of
        {test, Name@1, Tags, Kind, _, Timeout_ms, Source} ->
            {test, Name@1, Tags, Kind, {no_input, fun skipped_test_run/0}, Timeout_ms, Source};

        Other ->
            Other
    end.

-spec before_all(fun(() -> {ok, nil} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Run once before any tests in the current suite/group.

 - Runs in the setup process of the group, so a resource that it starts
   (for example a pool that links to the caller, or an ETS table) lives
   for all the tests of the group. It gets the default timeout.
 - If it returns `Error(\"message\")` or crashes, all tests under this
   group become `SetupFailed`, and the `after_all` hooks still run.
 - It does not run for a group that has no test after filtering.

 ## Example

 ### Set up and tear down with hooks <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/before_all.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_empty, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{
   after_all, after_each, before_all, before_each, describe, it,
 }

 pub fn tests() -> TestSuite {
   describe(\"Database tests\", [
     before_all(fn() {
       // Start database once for all tests
       start_database()
     }),
     before_each(fn() {
       // Begin transaction before each test
       begin_transaction()
     }),
     it(\"creates a record\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     it(\"queries records\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     after_each(fn() {
       // Rollback transaction after each test
       rollback_transaction()
     }),
     after_all(fn() {
       // Stop database after all tests
       stop_database()
     }),
   ])
 }

 fn start_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn stop_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn begin_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn rollback_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `setup`: a **0-argument** function that returns `Ok(Nil)` on success or `Error(message)` on failure

 ## Returns

 A `UnitNode` representing a `before_all` hook.").
before_all(Setup) ->
    {before_all, {no_input, Setup}}.

-spec before_each(fun(() -> {ok, nil} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Run before each test in the current scope.

 - Runs in the process of the test, before the body, so a resource that
   it starts lives for the body and the `after_each` hooks. It gets the
   default timeout.
 - If it returns `Error(\"message\")`, that test becomes `SetupFailed` and the
   body does not run.

 ## Example

 ### Set up and tear down with hooks <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/before_all.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_empty, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{
   after_all, after_each, before_all, before_each, describe, it,
 }

 pub fn tests() -> TestSuite {
   describe(\"Database tests\", [
     before_all(fn() {
       // Start database once for all tests
       start_database()
     }),
     before_each(fn() {
       // Begin transaction before each test
       begin_transaction()
     }),
     it(\"creates a record\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     it(\"queries records\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     after_each(fn() {
       // Rollback transaction after each test
       rollback_transaction()
     }),
     after_all(fn() {
       // Stop database after all tests
       stop_database()
     }),
   ])
 }

 fn start_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn stop_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn begin_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn rollback_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `setup`: a **0-argument** function that returns `Ok(Nil)` on success or `Error(message)` on failure

 ## Returns

 A `UnitNode` representing a `before_each` hook.").
before_each(Setup) ->
    {before_each, {no_input, Setup}}.

-spec after_each(fun(() -> {ok, nil} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Run after each test in the current scope.

 This is useful for cleanup that must always run (even after assertion
 failures). Every `after_each` hook runs, also after one fails. If it
 returns `Error(\"message\")` or crashes, the status of the test does not
 change: the run report gets a `types.TeardownFailed` with hook
 `AfterEachHook`, and the run fails. It runs in the process of the test
 with the default timeout. If the body times out or the test process
 stops, it still runs, in a new process.

 ## Example

 ### Set up and tear down with hooks <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/before_all.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_empty, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{
   after_all, after_each, before_all, before_each, describe, it,
 }

 pub fn tests() -> TestSuite {
   describe(\"Database tests\", [
     before_all(fn() {
       // Start database once for all tests
       start_database()
     }),
     before_each(fn() {
       // Begin transaction before each test
       begin_transaction()
     }),
     it(\"creates a record\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     it(\"queries records\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     after_each(fn() {
       // Rollback transaction after each test
       rollback_transaction()
     }),
     after_all(fn() {
       // Stop database after all tests
       stop_database()
     }),
   ])
 }

 fn start_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn stop_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn begin_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn rollback_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `teardown`: a **0-argument** function that returns `Ok(Nil)` or `Error(message)`

 ## Returns

 A `UnitNode` representing an `after_each` hook.").
after_each(Teardown) ->
    {after_each, {no_input, Teardown}}.

-spec after_all(fun(() -> {ok, nil} | {error, binary()})) -> dream_test@types:node_(nil).
-doc(~" Run once after all tests in the current group.

 It runs in the setup process of the group, with the default timeout,
 so it can stop a resource that `before_all` started. It does not run for
 a group that has no test after filtering. Every `after_all` hook runs, also
 after one fails. If it returns `Error(\"message\")` or crashes, the run
 report gets a `types.TeardownFailed` with hook `AfterAllHook` and the
 group path in `path`, and the run fails. No test result is added.

 ## Example

 ### Set up and tear down with hooks <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/before_all.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_empty, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{
   after_all, after_each, before_all, before_each, describe, it,
 }

 pub fn tests() -> TestSuite {
   describe(\"Database tests\", [
     before_all(fn() {
       // Start database once for all tests
       start_database()
     }),
     before_each(fn() {
       // Begin transaction before each test
       begin_transaction()
     }),
     it(\"creates a record\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     it(\"queries records\", fn() {
       []
       |> should
       |> be_empty()
       |> or_fail_with(\"Placeholder test\")
     }),
     after_each(fn() {
       // Rollback transaction after each test
       rollback_transaction()
     }),
     after_all(fn() {
       // Stop database after all tests
       stop_database()
     }),
   ])
 }

 fn start_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn stop_database() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn begin_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 fn rollback_transaction() -> Result(Nil, String) {
   Ok(Nil)
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `teardown`: a **0-argument** function that returns `Ok(Nil)` or `Error(message)`

 ## Returns

 A `UnitNode` representing an `after_all` hook.").
after_all(Teardown) ->
    {after_all, {no_input, Teardown}}.

-spec with_tags(dream_test@types:node_(nil), list(binary())) -> dream_test@types:node_(nil).
-doc(~" Attach tags to a node.

 Tags propagate to descendant tests and are included in `TestResult.tags`.
 Use tags to filter executed tests (e.g. in CI) with `runner.filter_tests`.

 ## Example

 ### Tag tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/with_tags.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it, with_tags}

 pub fn tests() -> TestSuite {
   describe(\"Tagged tests\", [
     it(\"fast\", fn() { Ok(succeed()) })
       |> with_tags([\"unit\", \"fast\"]),
     it(\"slow\", fn() { Ok(succeed()) })
       |> with_tags([\"integration\", \"slow\"]),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `node`: a test or group node to tag (tags do not apply to hooks)
 - `tags`: tags to attach; group tags are inherited by descendant tests

 ## Returns

 The updated `UnitNode` with tags set.").
with_tags(Node, Tags) ->
    case Node of
        {group, Name, _, Tests} ->
            {group, Name, Tags, Tests};

        {test, Name@1, _, Kind, Run, Timeout_ms, Source} ->
            {test, Name@1, Tags, Kind, Run, Timeout_ms, Source};

        Other ->
            Other
    end.

-spec pending_test_run() -> {ok, dream_test@types:assertion_result()} | {error, binary()}.
pending_test_run() ->
    {ok, assertion_pending}.

-spec pending(binary()) -> dream_test@types:node_(nil).
-doc(~" Define a pending test: a test with a name and no body yet.

 Use it to write the skeleton of a suite first and fill in the tests
 later. A pending test has the status `Pending`. The reporters show it
 with `~` and count it as pending, and the run still passes, as with a
 skipped test.

 ## Parameters

 - `name`: the test name

 ## Returns

 A test whose status is `Pending` (`AssertionPending`).

 ## Example

 ### Add pending tests to a suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/unit/pending.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import dream_test/unit.{describe, it, pending}

 fn adds_an_item() -> Result(AssertionResult, String) {
   Ok(succeed())
 }

 pub fn cart_suite() -> TestSuite {
   describe(\"Cart\", [
     it(\"adds an item\", adds_an_item),
     pending(\"removes an item\"),
     pending(\"empties the cart\"),
   ])
 }
 ```").
pending(Name) ->
    {test, Name, [], unit, {no_input, fun pending_test_run/0}, none, none}.

