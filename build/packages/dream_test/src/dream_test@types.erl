-module(dream_test@types).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([to_assertion_result/1, call/2, tree/3, full_name/2, status_from_failures/1, is_failure/1, teardown_hook_name/1, setup_hook_name/1, run_report/3, allow_no_tests/1, report_tests/1, report_hook_failures/1, report_reporter_crashes/1, failed_with_no_tests/1, failed/1]).
-export_type([status/0, test_kind/0, failure_payload/0, assertion_failure/0, assertion_result/0, match_result/1, test_result/0, test_info/0, suite_info/0, tree/1, node_/1, callback/2, suite_context/1, teardown_hook/0, setup_hook/0, hook_failure/0, reporter_crash/0, run_report/0]).
-moduledoc(~" Core types for dream_test.

 This module defines the data structures used throughout the framework.
 Most users won’t need to construct these values directly—`dream_test/unit`,
 `dream_test/runner`, and the reporter modules create them for you.

 You *will* want to read this module if you are:

 - writing custom matchers (you’ll work with `MatchResult(a)` and `AssertionFailure`)
 - building a custom reporter (you’ll consume `TestResult`)
 - filtering results in CI (you’ll inspect `TestResult.tags`, `TestResult.status`, etc.)

 ## Type Overview

 | Type               | Purpose                                          |
 |--------------------|--------------------------------------------------|
 | `Status`           | Test outcome (Passed, Failed, etc.)              |
 | `TestKind`         | Type of test (Unit, Gherkin)                     |
 | `TestResult`       | Complete result of running a test                |
 | `AssertionResult`  | Pass/fail result of an assertion chain           |
 | `MatchResult(a)`   | Intermediate result during assertion chaining    |
 | `AssertionFailure` | Details about a failed assertion                 |

 ## For Custom Matcher Authors

 If you're writing custom matchers, you'll work with `MatchResult(a)`:

 ### Write a custom matcher <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/types.{
   type MatchResult, AssertionFailure, CustomMatcherFailure, MatchFailed, MatchOk,
 }
 import gleam/int
 import gleam/option.{Some}

 pub fn be_even(result: MatchResult(Int)) -> MatchResult(Int) {
   case result {
     // If already failed, propagate the failure
     MatchFailed(failure) -> MatchFailed(failure)
     // Otherwise, check our condition
     MatchOk(value) -> check_even(value)
   }
 }

 fn check_even(value: Int) -> MatchResult(Int) {
   case value % 2 == 0 {
     True -> MatchOk(value)
     False ->
       MatchFailed(AssertionFailure(
         operator: \"be_even\",
         message: \"\",
         payload: Some(CustomMatcherFailure(
           actual: int.to_string(value),
           description: \"expected an even number\",
         )),
       ))
   }
 }
 ```
 =============================================================================
 Unified tree model (Tree/Node)
 =============================================================================

 Dream Test compiles all unit/context/gherkin tests into a single tree model
 that the executor runs.

 - `Tree(context)` holds the initial value and the top-level group:
   its name, tags and tests. The top level is always a group. A
   suite holds one or more trees.
 - `Node(context)` represents groups, tests, and lifecycle hooks.
").

-type status() :: passed | failed | skipped | pending | timed_out | setup_failed.

-type test_kind() :: unit | {gherkin_scenario, binary(), gleam@option:option(binary()), gleam@option:option(binary())}.

-type failure_payload() :: {equality_failure, binary(), binary()} | {boolean_failure, boolean(), boolean()} | {option_failure, binary(), boolean()} | {result_failure, binary(), boolean()} | {collection_failure, binary(), binary(), binary()} | {comparison_failure, binary(), binary(), binary()} | {string_match_failure, binary(), binary(), binary()} | {snapshot_failure, binary(), binary(), binary(), boolean()} | {custom_matcher_failure, binary(), binary()} | {step_failure, binary(), binary(), gleam@option:option(binary()), gleam@option:option(integer()), gleam@option:option(failure_payload())}.

-type assertion_failure() :: {assertion_failure, binary(), binary(), gleam@option:option(failure_payload())}.

-type assertion_result() :: assertion_ok | {assertion_failed, assertion_failure()} | assertion_skipped | assertion_pending.

-type match_result(FJH) :: {match_ok, FJH} | {match_failed, assertion_failure()}.

-type test_result() :: {test_result, binary(), list(binary()), status(), integer(), list(binary()), list(assertion_failure()), test_kind()}.

-type test_info() :: {test_info, binary(), list(binary()), list(binary()), test_kind(), gleam@option:option(binary())}.

-type suite_info() :: {suite_info, binary(), list(test_info()), gleam@option:option(binary())}.

-type tree(FJI) :: {tree, FJI, binary(), list(binary()), list(node_(FJI))}.

-type node_(FJJ) :: {group, binary(), list(binary()), list(node_(FJJ))} | {test, binary(), list(binary()), test_kind(), callback(FJJ, {ok, assertion_result()} | {error, binary()}), gleam@option:option(integer()), gleam@option:option(binary())} | {before_all, callback(FJJ, {ok, FJJ} | {error, binary()})} | {before_each, callback(FJJ, {ok, FJJ} | {error, binary()})} | {after_each, callback(FJJ, {ok, nil} | {error, binary()})} | {after_all, callback(FJJ, {ok, nil} | {error, binary()})}.

-type callback(FJK, FJL) :: {no_input, fun(() -> FJL)} | {with_input, fun((FJK) -> FJL)}.

-type suite_context(FJM) :: {fixed_context, FJM} | {context_from_setup, fun(() -> {ok, FJM} | {error, binary()}), fun((FJM) -> {ok, nil} | {error, binary()})}.

-type teardown_hook() :: after_each_test_hook | after_each_hook | after_all_hook | after_each_suite_hook | after_all_suites_hook | context_teardown_hook.

-type setup_hook() :: before_all_hook | before_each_suite_hook | before_all_suites_hook | context_setup_hook.

-type hook_failure() :: {teardown_failed, teardown_hook(), list(binary()), binary()} | {setup_stopped, setup_hook(), list(binary()), binary(), list(list(binary()))}.

-type reporter_crash() :: {reporter_crash, integer(), binary()}.

-opaque run_report() :: {run_report, list(test_result()), list(hook_failure()), list(reporter_crash()), boolean()}.

-spec to_assertion_result(match_result(any())) -> assertion_result().
-doc(~" Convert a MatchResult to an AssertionResult.

 This discards the value and returns just the pass/fail status.
 Used internally by `or_fail_with`.

 ## Parameters

 - `result`: the `MatchResult(a)` you want to collapse into pass/fail

 ## Returns

 - `MatchOk(_)` becomes `AssertionOk`
 - `MatchFailed(failure)` becomes `AssertionFailed(failure)`

 ## Example

 ### Convert MatchOk to AssertionOk <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/to_assertion_result.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn match_ok_becomes_assertion_ok() -> Result(AssertionResult, String) {
   types.to_assertion_result(types.MatchOk(1))
   |> should
   |> be_equal(types.AssertionOk)
   |> or_fail_with(\"expected MatchOk -> AssertionOk\")
 }
 ```
").
to_assertion_result(Result) ->
    case Result of
        {match_ok, _} ->
            assertion_ok;

        {match_failed, Failure} ->
            {assertion_failed, Failure}
    end.

-spec call(callback(FJP, FJQ), FJP) -> FJQ.
-doc(~" Call a `Callback` with an input.

 ## Parameters

 - `callback`: the test body or hook
 - `input`: the value that a `WithInput` callback gets. A `NoInput`
   callback does not get it.

 ## Returns

 What the callback returns.

 ## Example

 ### Call a WithInput callback <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/call.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 fn double(number: Int) -> Int {
   number * 2
 }

 pub fn with_input_gets_the_input() -> Result(AssertionResult, String) {
   types.call(types.WithInput(double), 21)
   |> should
   |> be_equal(42)
   |> or_fail_with(\"a WithInput callback should get the input\")
 }
 ```").
call(Callback, Input) ->
    case Callback of
        {no_input, Run} ->
            Run();

        {with_input, Run@1} ->
            Run@1(Input)
    end.

-spec tree(binary(), FJT, list(node_(FJT))) -> tree(FJT).
-doc(~" Construct a tree with a single top-level group.

 This is primarily a low-level helper; most users should start from
 `dream_test/unit.describe` or `dream_test/unit_context.describe`.

 ## Parameters

 - `name`: name of the top-level group
 - `initial`: the initial context value stored in the `Tree`
 - `tests`: the tests, groups and hooks under the top-level group

 ## Returns

 A `Tree(context)` with the name, no tags, and the tests.

 ## Example

 ### Build a tree with no tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/tree_function.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/types.{type Tree}

 pub fn empty_math_tree() -> Tree(Int) {
   types.tree(name: \"math\", initial: 0, tests: [])
 }
 ```").
tree(Name, Initial, Tests) ->
    {tree, Initial, Name, [], Tests}.

-spec full_name(list(binary()), binary()) -> list(binary()).
-doc(~" The complete name of a test: its group names, then its own name.

 `TestResult` and `TestInfo` keep the group names and the test name in
 two fields, so a full name always has the test name as its last item
 and is never empty. Use `full_name` when you need the full name as one
 list, for example to show it, to make an identifier, or to compare two
 tests. The JSON reporter writes this list as `full_name`.

 ## Parameters

 - `groups`: the names of the groups around the test, from the outermost
   group in (the `groups` field)
 - `name`: the test's own name (the `name` field)

 ## Returns

 The group names followed by the test name.

 ## Example

 ### Make the full name of a test <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/full_name.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn groups_then_test_name() -> Result(AssertionResult, String) {
   types.full_name([\"Cart\", \"totals\"], \"adds tax\")
   |> should
   |> be_equal([\"Cart\", \"totals\", \"adds tax\"])
   |> or_fail_with(\"expected the group names, then the test name\")
 }
 ```").
full_name(Groups, Name) ->
    lists:append(Groups, [Name]).

-spec status_from_failures(list(assertion_failure())) -> status().
-doc(~" Derive a Status from a list of failures.

 Returns `Passed` if there are no failures, `Failed` otherwise.

 This helper is used when a test body (or hook) accumulates a list of
 `AssertionFailure`s and needs to compute a summary status.

 ## Parameters

 - `failures`: assertion failures accumulated while running a test

 ## Returns

 - `Passed` when `failures` is empty
 - `Failed` otherwise

 ## Example

 ### Get Passed for no failures <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/status_from_failures.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn no_failures_means_passed() -> Result(AssertionResult, String) {
   types.status_from_failures([])
   |> should
   |> be_equal(types.Passed)
   |> or_fail_with(\"expected Passed for empty failures\")
 }
 ```
").
status_from_failures(Failures) ->
    case Failures of
        [] ->
            passed;

        _ ->
            failed
    end.

-spec is_failure(status()) -> boolean().
-doc(~" Whether a status means that the test failed: `Failed`, `SetupFailed` or
 `TimedOut`.

 `failed`, the failure lists of the BDD reporter and the `failed` count
 that the runner gives the coverage reporter use this check.
 The summary line counts each status apart: its `<count> failed` is the
 status `Failed` only. `failed` also counts teardown failures, stopped
 setups and crashed results reporters.

 ## Parameters

 - `status`: the status of a test

 ## Returns

 `True` for `Failed`, `SetupFailed` and `TimedOut`, `False` for `Passed`,
 `Skipped` and `Pending`.

 ## Example

 ### Check that SetupFailed is a failure <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/is_failure.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn setup_failed_is_a_failure() -> Result(AssertionResult, String) {
   types.is_failure(types.SetupFailed)
   |> should
   |> be_equal(True)
   |> or_fail_with(\"SetupFailed should be a failure\")
 }
 ```").
is_failure(Status) ->
    case Status of
        failed ->
            true;

        setup_failed ->
            true;

        timed_out ->
            true;

        passed ->
            false;

        skipped ->
            false;

        pending ->
            false
    end.

-spec teardown_hook_name(teardown_hook()) -> binary().
-doc(~" The name of a teardown hook, as reporters show it.

 ## Parameters

 - `hook`: the teardown hook

 ## Returns

 The name of the builder function of the hook, for example
 `\"after_all\"` for `AfterAllHook`.

 ## Example

 ### Get the builder name of a teardown hook <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/teardown_hook_name.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn after_each_suite_builder_name() -> Result(AssertionResult, String) {
   types.teardown_hook_name(types.AfterEachSuiteHook)
   |> should
   |> be_equal(\"after_each_suite\")
   |> or_fail_with(\"expected the builder name\")
 }
 ```").
teardown_hook_name(Hook) ->
    case Hook of
        after_each_test_hook ->
            ~"after_each_test";

        after_each_hook ->
            ~"after_each";

        after_all_hook ->
            ~"after_all";

        after_each_suite_hook ->
            ~"after_each_suite";

        after_all_suites_hook ->
            ~"after_all_suites";

        context_teardown_hook ->
            ~"context teardown"
    end.

-spec setup_hook_name(setup_hook()) -> binary().
-doc(~" The name of a setup hook, as reporters show it.

 ## Parameters

 - `hook`: the setup hook

 ## Returns

 The name of the builder function of the hook, for example
 `\"before_all\"` for `BeforeAllHook`.

 ## Example

 ### Get the builder name of a setup hook <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/setup_hook_name.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn before_all_suites_builder_name() -> Result(AssertionResult, String) {
   types.setup_hook_name(types.BeforeAllSuitesHook)
   |> should
   |> be_equal(\"before_all_suites\")
   |> or_fail_with(\"expected the builder name\")
 }
 ```").
setup_hook_name(Hook) ->
    case Hook of
        before_all_hook ->
            ~"before_all";

        before_each_suite_hook ->
            ~"before_each_suite";

        before_all_suites_hook ->
            ~"before_all_suites";

        context_setup_hook ->
            ~"context setup"
    end.

-spec run_report(list(test_result()), list(hook_failure()), list(reporter_crash())) -> run_report().
-doc(~" Make a `RunReport`.

 The runner makes the report of a run. Make one yourself to test a
 reporter, or in a custom runner.

 ## Parameters

 - `tests`: the result of each test, in the order of the run
 - `hook_failures`: the teardown hooks that failed and the setups
   that stopped, in the order that they happened
 - `reporter_crashes`: the results reporters that crashed, in list order.
   Give `[]` when no reporter crashed, or when no reporter ran yet.

 ## Returns

 A `RunReport` with these tests, hook failures and crashed results
 reporters. A report with no test result has failed, until you give it
 to `allow_no_tests`.

 ## Example

 ### Make an empty run report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/run_report.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn empty_run_fails() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.failed
   |> should
   |> be_equal(True)
   |> or_fail_with(\"a run with no test should fail\")
 }
 ```").
run_report(Tests, Hook_failures, Reporter_crashes) ->
    {run_report, Tests, Hook_failures, Reporter_crashes, false}.

-spec allow_no_tests(run_report()) -> run_report().
-doc(~" Allow a run with no test result: `failed` and `failed_with_no_tests`
 then do not count it as a failure, and the reporters show no
 `No tests ran` line.

 `runner.allow_no_tests` calls it on the report of the run. Call it
 yourself in a custom runner.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 The same report, with a run of no test allowed.

 ## Example

 ### Allow an empty run report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/allow_no_tests.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn allowed_empty_run_passes() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.allow_no_tests
   |> types.failed
   |> should
   |> be_equal(False)
   |> or_fail_with(\"an allowed empty run should not fail\")
 }
 ```").
allow_no_tests(Report) ->
    {run_report, erlang:element(2, Report), erlang:element(3, Report), erlang:element(4, Report), true}.

-spec report_tests(run_report()) -> list(test_result()).
-doc(~" The result of each test of a run, in the order of the run.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 The test results. Hook failures are not test results.

 ## Example

 ### Read the tests of a run report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/report_tests.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn empty_run_has_no_tests() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.report_tests
   |> should
   |> be_equal([])
   |> or_fail_with(\"an empty run should have no tests\")
 }
 ```").
report_tests(Report) ->
    erlang:element(2, Report).

-spec report_hook_failures(run_report()) -> list(hook_failure()).
-doc(~" The hook failures of a run: the teardown hooks that failed and the
 setups that stopped, in the order that they happened.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 The hook failures, or `[]` when no teardown hook failed and no setup
 stopped.

 ## Example

 ### Read the hook failures of a run report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/report_hook_failures.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn empty_run_has_no_hook_failures() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.report_hook_failures
   |> should
   |> be_equal([])
   |> or_fail_with(\"an empty run should have no hook failures\")
 }
 ```").
report_hook_failures(Report) ->
    erlang:element(3, Report).

-spec report_reporter_crashes(run_report()) -> list(reporter_crash()).
-doc(~" The results reporters whose render function crashed in a run, in list
 order.

 Use it when your code picks its own exit status from the report, or
 writes the crash somewhere else.

 Only the report that `runner.run` returns has the crashes. The results
 reporters get the report before any reporter ran, so a reporter later
 in the list does not see the crash of a reporter before it.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 The crashes, or `[]` when no results reporter crashed.

 ## Example

 ### Read the crashed reporters of a run report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/report_reporter_crashes.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn empty_run_has_no_crashed_reporters() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.report_reporter_crashes
   |> should
   |> be_equal([])
   |> or_fail_with(\"an empty run should have no crashed reporters\")
 }
 ```").
report_reporter_crashes(Report) ->
    erlang:element(4, Report).

-spec failed_with_no_tests(run_report()) -> boolean().
-doc(~" Whether a run failed because it ran no test: the report has no test
 result, and `allow_no_tests` was not called on it.

 A test that is `Skipped` or `Pending` is a test result: the run
 selected it. So a run where every test is skipped or pending did not
 fail this way. A filter that keeps no test, and `runner.new([])`, give
 a run with no test result.

 The BDD and Gherkin reporters show a `No tests ran` line after the
 summary line when this is `True` (see `summary.format`).

 ## Parameters

 - `report`: the report of a run

 ## Returns

 `True` when the report has no test result and does not allow that.

 ## Example

 ### Fail a run that ran no test <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/failed_with_no_tests.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn empty_run_failed_with_no_tests() -> Result(AssertionResult, String) {
   types.run_report(tests: [], hook_failures: [], reporter_crashes: [])
   |> types.failed_with_no_tests
   |> should
   |> be_equal(True)
   |> or_fail_with(\"a run with no test should fail with no tests\")
 }
 ```").
failed_with_no_tests(Report) ->
    gleam@list:is_empty(erlang:element(2, Report)) andalso not erlang:element(5, Report).

-spec has_failure_status(test_result()) -> boolean().
has_failure_status(Result) ->
    is_failure(erlang:element(4, Result)).

-spec failed(run_report()) -> boolean().
-doc(~" Whether a run failed: a test has a failure status (see `is_failure`), a
 teardown hook failed, a results reporter crashed, or the run ran no
 test (see `failed_with_no_tests`).

 `runner.exit_on_failure` ends the program with status 1 when this is
 `True`.

 ## Parameters

 - `report`: the report of a run

 ## Returns

 `True` when a test is `Failed`, `SetupFailed` or `TimedOut`, when the
 report has a teardown failure, when it has a crashed results
 reporter, or when `failed_with_no_tests` is `True`.

 ## Example

 ### Fail a run with a teardown failure <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/types/failed.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn teardown_failure_fails_the_run() -> Result(AssertionResult, String) {
   types.run_report(
     tests: [],
     hook_failures: [
       types.TeardownFailed(
         hook: types.AfterAllSuitesHook,
         path: [],
         message: \"could not stop the pool\",
       ),
     ],
     reporter_crashes: [],
   )
   |> types.failed
   |> should
   |> be_equal(True)
   |> or_fail_with(\"a teardown failure should fail the run\")
 }
 ```").
failed(Report) ->
    ((not gleam@list:is_empty(erlang:element(3, Report)) orelse not gleam@list:is_empty(erlang:element(4, Report))) orelse gleam@list:any(erlang:element(2, Report), fun has_failure_status/1)) orelse failed_with_no_tests(Report).

