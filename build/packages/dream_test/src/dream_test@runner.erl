-module(dream_test@runner).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/1, add_suites/2, add_suites_with_config/3, max_concurrency/2, default_timeout_ms/2, exit_on_failure/1, allow_no_tests/1, progress_reporter/2, results_reporters/2, output/2, coverage/2, coverage_from_environment/2, silent/1, filter_tests/2, with_arguments/2, before_each_test/2, after_each_test/2, before_each_suite/2, after_each_suite/2, before_all_suites/2, after_all_suites/2, run/1]).
-export_type([run_builder/0, suite_run/0, output/0, collected/0, suite_hook_call/1, suite_setup/1, suite_teardown/1, suite_scope_setup_process/1, suite_setup_result/1, suite_tests/0, coverage_state/0, coverage_request/0]).
-moduledoc(~" Test runner for dream_test.

 This module provides a **pipe-friendly builder API** for running suites and
 collecting `dream_test/types.TestResult` values.

 ## When should I use this?

 - Always: the runner is how you execute suites built with `dream_test/unit`,
   `dream_test/unit_context`, or `dream_test/gherkin/feature`.

 ## What does the runner do?

 - Runs the groups one after the other. Only the direct tests of one
   group run in parallel, at most `max_concurrency` at a time
 - Sandboxes tests and hooks (timeouts + crash isolation)
 - Optionally drives an event-based reporter

 ## Example

 ### Run suites with a progress bar and a BDD report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should, succeed}
 import dream_test/parallel
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn tests() -> TestSuite {
   describe(\"Example\", [
     it(\"works\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"math should work\")
     }),
   ])
 }

 pub fn db_tests() -> TestSuite {
   describe(\"Database\", [
     it(\"connects\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   let db_config =
     parallel.ParallelConfig(max_concurrency: 1, default_timeout_ms: 60_000)

   runner.new([])
   |> runner.add_suites([tests()])
   |> runner.add_suites_with_config(db_config, [db_tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```").

-opaque run_builder() :: {run_builder, list(suite_run()), dream_test@parallel:parallel_config(), gleam@option:option(fun((dream_test@types:test_info()) -> boolean())), gleam@option:option(list(binary())), boolean(), boolean(), gleam@option:option(dream_test@reporters@progress:progress_reporter()), list(dream_test@reporters@types:results_reporter()), gleam@option:option(output()), coverage_request(), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()})), list(fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()}))}.

-type suite_run() :: {suite_run, dream_test@suite:test_suite(), gleam@option:option(dream_test@parallel:parallel_config()), list(dream_test@types:test_info())}.

-type output() :: {output, fun((binary()) -> nil), fun((binary()) -> nil)}.

-type collected() :: {collected, list(dream_test@types:test_result()), list(dream_test@types:hook_failure())}.

-type suite_hook_call(QJV) :: {suite_hook_call, fun((QJV) -> {ok, nil} | {error, binary()}), QJV}.

-type suite_setup(QJW) :: {suite_setup, list(fun((QJW) -> {ok, nil} | {error, binary()})), QJW, list(binary()), integer()}.

-type suite_teardown(QJX) :: {suite_teardown, list(fun((QJX) -> {ok, nil} | {error, binary()})), QJX, list(binary()), integer(), dream_test@types:teardown_hook(), dream_test@types:setup_hook()}.

-type suite_scope_setup_process(QJY) :: {suite_setup_process_alive, dream_test@sandbox:setup_process(suite_hook_call(QJY), {ok, nil} | {error, binary()})} | {suite_setup_process_gone, binary(), list(list(binary()))}.

-type suite_setup_result(QJZ) :: {suite_setup_ran, gleam@option:option(suite_scope_setup_process(QJZ))} | {suite_setup_failed, gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QJZ), {ok, nil} | {error, binary()})), binary()}.

-type suite_tests() :: {suite_tests, dream_test@suite:test_suite(), dream_test@parallel:parallel_config(), dream_test@types:suite_info(), gleam@option:option(dream_test@reporters@progress:progress_reporter()), output(), integer(), integer(), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), gleam@option:option(fun((dream_test@types:test_info()) -> boolean()))}.

-type coverage_state() :: coverage_off | {coverage_running, dream_test@coverage:coverage_session(), dream_test@coverage:coverage_config()} | {coverage_start_failed, dream_test@coverage:coverage_error()}.

-type coverage_request() :: no_coverage | {always_coverage, dream_test@coverage:coverage_config()} | {coverage_from_environment, dream_test@coverage:coverage_config()}.

-spec suites_to_suite_runs_default(list(dream_test@suite:test_suite()), list(suite_run())) -> list(suite_run()).
suites_to_suite_runs_default(Suites, Acc_rev) ->
    case Suites of
        [] ->
            lists:reverse(Acc_rev);

        [Suite | Rest] ->
            suites_to_suite_runs_default(Rest, [{suite_run, Suite, none, dream_test@suite:tests(Suite)} | Acc_rev])
    end.

-spec new(list(dream_test@suite:test_suite())) -> run_builder().
-doc(~" Create a new runner builder for a list of suites.

 Every suite has the type `TestSuite`, whatever the context of its tests,
 so suites from `dream_test/unit`, `dream_test/unit_context` and Gherkin
 go in one list.

 ## Example

 ### Create a runner for one suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/minimal_test_runner.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Example\", [
     it(\"works\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"math should work\")
     }),
   ])
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `suites`: the test suites you want to run (often just `[tests()]`)

 ## Returns

 A `RunBuilder` you can pipe through configuration helpers and finally
 `runner.run()`.").
new(Suites) ->
    Config = dream_test@parallel:default_config(),
    {run_builder, suites_to_suite_runs_default(Suites, []), Config, none, none, false, false, none, [], none, no_coverage, [], [], [], [], [], []}.

-spec append_suite_runs_default(list(suite_run()), list(dream_test@suite:test_suite())) -> list(suite_run()).
append_suite_runs_default(Existing, Suites) ->
    lists:append(Existing, suites_to_suite_runs_default(Suites, [])).

-spec add_suites(run_builder(), list(dream_test@suite:test_suite())) -> run_builder().
-doc(~" Append suites to the run, using the builder’s current execution config.

 This is useful when you want to build up your suite list incrementally
 (especially when some suites need a different execution config).

 Suites added with `add_suites` will run using the runner’s current execution
 config (configured via `max_concurrency` / `default_timeout_ms`).

 ## Example

 ### Add two suites one after the other <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/add_suites.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn unit_suite() -> TestSuite {
   describe(\"Unit\", [
     it(\"adds\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn integration_suite() -> TestSuite {
   describe(\"Integration\", [
     it(\"connects\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn run_unit_and_integration_suites() -> RunReport {
   runner.new([])
   |> runner.add_suites([unit_suite()])
   |> runner.add_suites([integration_suite()])
   |> runner.run()
 }
 ```").
add_suites(Builder, Suites) ->
    Appended = append_suite_runs_default(erlang:element(2, Builder), Suites),
    {run_builder, Appended, erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec suites_to_suite_runs_with_override(dream_test@parallel:parallel_config(), list(dream_test@suite:test_suite()), list(suite_run())) -> list(suite_run()).
suites_to_suite_runs_with_override(Config, Suites, Acc_rev) ->
    case Suites of
        [] ->
            lists:reverse(Acc_rev);

        [Suite | Rest] ->
            suites_to_suite_runs_with_override(Config, Rest, [{suite_run, Suite, {some, Config}, dream_test@suite:tests(Suite)} | Acc_rev])
    end.

-spec append_suite_runs_with_override(list(suite_run()), dream_test@parallel:parallel_config(), list(dream_test@suite:test_suite())) -> list(suite_run()).
append_suite_runs_with_override(Existing, Config, Suites) ->
    lists:append(Existing, suites_to_suite_runs_with_override(Config, Suites, [])).

-spec add_suites_with_config(run_builder(), dream_test@parallel:parallel_config(), list(dream_test@suite:test_suite())) -> run_builder().
-doc(~" Append suites to the run, using an explicit execution config override.

 This lets you run suites with different concurrency/timeout policies in a
 single runner invocation (for example: DB suites sequential, unit suites
 parallel).

 The override applies only to the suites added by this call. Reporting, output,
 filtering, and exit behavior remain global runner settings.

 ## Example

 ### Run the database suite one test at a time <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/add_suites_with_config.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/parallel
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn unit_suite() -> TestSuite {
   describe(\"Unit\", [
     it(\"adds\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn db_suite() -> TestSuite {
   describe(\"Database\", [
     it(\"connects\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn run_database_suite_alone() -> RunReport {
   let db_config =
     parallel.ParallelConfig(max_concurrency: 1, default_timeout_ms: 60_000)

   runner.new([])
   |> runner.add_suites([unit_suite()])
   |> runner.add_suites_with_config(db_config, [db_suite()])
   |> runner.max_concurrency(50)
   |> runner.default_timeout_ms(5000)
   |> runner.run()
 }
 ```").
add_suites_with_config(Builder, Config, Suites) ->
    Appended = append_suite_runs_with_override(erlang:element(2, Builder), Config, Suites),
    {run_builder, Appended, erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec max_concurrency(run_builder(), integer()) -> run_builder().
-doc(~" Set the maximum number of tests that run at the same time.

 Only the direct tests of one group run in parallel. The groups run one
 after the other: first the direct tests of a group, then each child
 group in the written order. The suites also run one after the other.

 - `1` runs one test at a time.
 - A higher value lets more direct tests of one group run at the same
   time.
 - A value below 1 counts as 1.

 ## Example

 ### Run the tests one at a time <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/sequential_execution.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Sequential tests\", [
     it(\"first test\", fn() {
       // When tests share external resources, run them sequentially
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"Math works\")
     }),
     it(\"second test\", fn() {
       2 + 2
       |> should
       |> be_equal(4)
       |> or_fail_with(\"Math still works\")
     }),
   ])
 }

 pub fn main() {
   // Sequential execution for tests with shared state
   runner.new([tests()])
   |> runner.max_concurrency(1)
   |> runner.default_timeout_ms(30_000)
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the runner builder you’re configuring
 - `max`: the most direct tests of one group that run at the same time
   (use `1` to run one test at a time)

 ## Returns

 The updated `RunBuilder`.").
max_concurrency(Builder, Max) ->
    {parallel_config, _, Timeout} = erlang:element(3, Builder),
    {run_builder, erlang:element(2, Builder), {parallel_config, Max, Timeout}, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec default_timeout_ms(run_builder(), integer()) -> run_builder().
-doc(~" Set the default timeout (milliseconds) applied to tests without an explicit timeout.

 The timeout counts from the start of the test body. A body that runs
 longer is killed and reported as `TimedOut`, in parallel and in
 sequential runs. Each hook gets the same timeout on its own.

 ## Example

 ### Set the concurrency and the timeout <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/runner_config.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Runner config demo\", [
     it(\"runs with custom config\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"Math works\")
     }),
   ])
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.max_concurrency(8)
   |> runner.default_timeout_ms(10_000)
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the runner builder you’re configuring
 - `timeout_ms`: timeout in milliseconds applied to tests without an explicit timeout
   and to each hook. Give a value of at least 1. With 0, the tests and
   hooks get no time, so they almost always time out, and the result is
   not dependable. A value below 0 almost always stops the run with the
   Erlang error `timeout_value` when the run waits for a hook in a setup
   process, for example a `before_all` hook.

 ## Returns

 The updated `RunBuilder`.").
default_timeout_ms(Builder, Timeout_ms) ->
    {parallel_config, Max, _} = erlang:element(3, Builder),
    {run_builder, erlang:element(2, Builder), {parallel_config, Max, Timeout_ms}, erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec exit_on_failure(run_builder()) -> run_builder().
-doc(~" Exit the BEAM with status 1 if the run fails.

 The run fails in five cases (see \"Step 6: Decide the exit status\" in
 `docs/guides/runner-and-execution.md`):

 1. A test is `Failed`, `TimedOut` or `SetupFailed`.
 2. A teardown hook failed, also when every test passed.
 3. A setup stopped (`types.SetupStopped`).
 4. The `render` function of a `reporter_types.Custom` reporter crashed.
 5. Coverage failed.

 `types.failed` is `True` in the first four cases.

 Useful for CI pipelines.

 When the run fails, `runner.run` first writes all its output, the
 reports and the coverage files. Then it ends the program with exit
 status 1 and does not return, so no code after `runner.run` runs. A
 second `runner.run` in the same `main` does not start. This is the same
 on every Gleam version, for `gleam test` and for `gleam run`.

 To end the program, `runner.run` asks the BEAM to stop with status 1
 (`init:stop(1)`) and waits until the BEAM stops. The BEAM shuts down
 cleanly: the output is written, and applications stop.

 When the run passes, `runner.run` returns the report.

 ## Example

 ### Exit with status 1 when the run fails <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/minimal_test_runner.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Example\", [
     it(\"works\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"math should work\")
     }),
   ])
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the runner builder you’re configuring

 ## Returns

 The updated `RunBuilder`.").
exit_on_failure(Builder) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), true, erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec allow_no_tests(run_builder()) -> run_builder().
-doc(~" Allow a run that runs no test.

 By default, a run that runs no test fails: a filter that keeps no
 test, or `runner.new([])`. The BDD and Gherkin reporters then write a
 `No tests ran` line after the summary line, `types.failed` is `True`
 for the report, and with `exit_on_failure` the program ends with exit
 status 1. A test that is skipped or pending is a test that ran.

 With `allow_no_tests`, a run with no test passes: the reporters write
 no `No tests ran` line, and the exit status is 0. Use it when a run is
 empty on purpose, for example a filter that a CI job sets and that can
 select nothing.

 ## Example

 ### Allow a filter that can select nothing <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/allow_no_tests.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner.{type TestInfo}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/list

 pub fn only_migrations(info: TestInfo) -> Bool {
   list.contains(info.tags, \"migration\")
 }

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.filter_tests(only_migrations)
   |> runner.results_reporters([bdd.new()])
   |> runner.allow_no_tests()
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the runner builder you’re configuring

 ## Returns

 The updated `RunBuilder`.").
allow_no_tests(Builder) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), true, erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec progress_reporter(run_builder(), dream_test@reporters@progress:progress_reporter()) -> run_builder().
-doc(~" Attach a progress reporter (live output during the run).

 This reporter is driven by `TestFinished` events in completion order.
 It is intended for a single in-place progress bar UI.

 ## Example

 ### Attach a progress bar to the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/progress_reporter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.progress_reporter(progress.new())
   |> runner.run()
 }
 ```").
progress_reporter(Builder, Reporter) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), {some, Reporter}, erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec results_reporters(run_builder(), list(dream_test@reporters@types:results_reporter())) -> run_builder().
-doc(~" Attach results reporters (printed at the end, in the order provided).

 Each results reporter gets the run report once, after the run ends. Its
 tests are in traversal order, so the output is the same under parallel
 execution.

 ## Example

 ### Print two reports at the end of the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/results_reporters.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.results_reporters([bdd.new(), bdd.new() |> bdd.summary_only()])
   |> runner.run()
 }
 ```").
results_reporters(Builder, Reporters) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), Reporters, erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec output(run_builder(), output()) -> run_builder().
-doc(~" Configure output sinks for `runner.run()`.

 This is how you route reporter output (stdout vs stderr, capturing output in
 tests, etc).

 ## Example

 ### Send the output to stdout and stderr <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/output.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn tests() -> TestSuite {
   describe(\"Example\", [
     it(\"works\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.output(runner.Output(out: io.print, error: io.print_error))
   |> runner.run()
 }
 ```").
output(Builder, Output) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), {some, Output}, erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec coverage(run_builder(), dream_test@coverage:coverage_config()) -> run_builder().
-doc(~" Measure line coverage of the project's own `src` modules during the run.

 Before any test runs, the runner gives every module built from the source
 directory the native line counters of the BEAM (Erlang/OTP 27 or later
 with the JIT). After the results reporters,
 it prints a coverage table and writes an LCOV file. See
 `dream_test/coverage` for the settings.

 A coverage error (for example, a module without debug information) is
 written to the error output. With `exit_on_failure`, it also makes the run
 exit with status 1, so a broken coverage setup does not pass silently.

 ## Example

 ### Measure coverage in every run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/coverage.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn tests() -> TestSuite {
   describe(\"Example\", [
     it(\"works\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.results_reporters([bdd.new()])
   |> runner.coverage(coverage.new())
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```").
coverage(Builder, Config) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), {always_coverage, Config}, erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec coverage_from_environment(run_builder(), dream_test@coverage:coverage_config()) -> run_builder().
-doc(~" Measure line coverage only when the `DREAM_TEST_COVERAGE` environment
 variable turns it on.

 Use this to measure coverage in some runs (for example in CI) without a
 change to your test `main`. The runner reads the variable when
 `runner.run` starts:

 | `DREAM_TEST_COVERAGE` | Result                         |
 |-----------------------|--------------------------------|
 | `1` or `true`         | coverage runs with `config`    |
 | `0` or `false`        | no coverage                    |
 | not set               | no coverage                    |
 | any other value       | coverage error                 |

 The values are exact and lowercase. Any other value, an empty value
 included, is a coverage error (`coverage.InvalidEnvironmentValue`), so a
 mistyped value does not turn coverage off silently. The error is written
 to the error output, and with `exit_on_failure` the run exits with
 status 1.

 This call and `runner.coverage` set the same option, so the last call
 wins.

 ## Parameters

 - `builder`: the run to configure
 - `config`: the coverage settings to use when the variable turns
   coverage on

 ## Returns

 The builder with coverage that depends on the environment.

 ## Example

 ### Measure coverage when the environment asks for it <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/coverage_from_environment.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn tests() -> TestSuite {
   describe(\"Example\", [
     it(\"works\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.results_reporters([bdd.new()])
   |> runner.coverage_from_environment(coverage.new())
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 Then, in CI, set `DREAM_TEST_COVERAGE: \"1\"` in the `env` of the step
 that runs `gleam test`. A local `gleam test` runs without coverage, and
 `DREAM_TEST_COVERAGE=1 gleam test` runs with it.").
coverage_from_environment(Builder, Config) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), {coverage_from_environment, Config}, erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec discard_output(binary()) -> nil.
discard_output(_) ->
    nil.

-spec silent_output() -> output().
-doc(~" The output of a silent run: normal output is dropped, and errors still
 go to the standard error stream.").
silent_output() ->
    {output, fun discard_output/1, fun gleam_stdlib:print_error/1}.

-spec silent(run_builder()) -> run_builder().
-doc(~" Drop the normal output of the run, but keep the errors.

 A silent run writes nothing to the standard output: no progress, no
 results reports and no coverage report. `runner.run()` still returns the
 report.

 A silent run still writes three kinds of error to the standard error
 stream:

 - the error of a `--only` path that selects no test
 - the `Results reporter failed` error of a `reporter_types.Custom`
   reporter that crashed
 - a coverage error, for example a total below
   `coverage.minimum_percent`, or coverage that did not complete

 ## Example

 ### Run without output <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/silent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe, it}

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.silent()
   |> runner.run()
 }
 ```").
silent(Builder) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), {some, silent_output()}, erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec filter_tests(run_builder(), fun((dream_test@types:test_info()) -> boolean())) -> run_builder().
-doc(~" Filter which tests are executed.

 The predicate receives `TestInfo`: the test `name`, the names of its
 `groups` from the outermost group, its `tags`, its `kind` and its
 `source`. Tags include inherited group tags.

 Groups with no selected tests in their entire subtree are skipped entirely,
 including hooks.

 ## Example

 ### Run only the smoke tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/filter_tests.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should, succeed}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner.{type TestInfo}
 import dream_test/unit.{describe, it, with_tags}
 import gleam/list

 pub fn tests() {
   describe(\"Filtering tests\", [
     it(\"smoke\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"math should work\")
     })
       |> with_tags([\"smoke\"]),
     it(\"slow\", fn() { Ok(succeed()) })
       |> with_tags([\"slow\"]),
   ])
 }

 pub fn only_smoke(info: TestInfo) -> Bool {
   list.contains(info.tags, \"smoke\")
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.filter_tests(only_smoke)
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the runner builder you’re configuring
 - `predicate`: function that decides whether a test should run

 ## Returns

 The updated `RunBuilder`.").
filter_tests(Builder, Predicate) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), {some, Predicate}, erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec with_arguments(run_builder(), list(binary())) -> run_builder().
-doc(false).
with_arguments(Builder, Arguments) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), {some, Arguments}, erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec before_each_test(run_builder(), fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs before each test.

 The hook receives `types.TestInfo`. It runs in the process of the test,
 before the `before_each` hooks, with the default timeout.
 If it returns `Error(\"...\")`, times out or crashes, the test is marked
 `SetupFailed` and the test body does not run.

 ## Example

 ### Log the name of each test before it runs <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/before_each_test.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport, type TestInfo}
 import dream_test/unit.{describe, it}
 import gleam/io
 import gleam/string

 pub fn tests() -> TestSuite {
   describe(\"Example\", [
     it(\"works\", fn() { Ok(succeed()) }),
   ])
 }

 pub fn log_test(info: TestInfo) -> Result(Nil, String) {
   let name = string.join(types.full_name(info.groups, info.name), \" > \")
   io.println(\"starting \" <> name)
   Ok(Nil)
 }

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.before_each_test(log_test)
   |> runner.run()
 }
 ```").
before_each_test(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), lists:append(erlang:element(12, Builder), [Hook]), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec after_each_test(run_builder(), fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs after each test.

 The hook receives `types.TestInfo`. It runs in the process of the test,
 after the body and the `after_each` hooks, with the default timeout. If
 the body timed out or the test process stopped, it runs in a new process.
 Every `after_each_test` hook
 runs, also after one fails. If it returns `Error(\"...\")` or crashes, the
 status of the test does not change: the run report gets a
 `types.TeardownFailed` with hook `AfterEachTestHook`, and the run fails.

 ## Example

 ### Log each test after it runs <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/after_each_test.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/types.{type RunReport, type TestInfo}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.after_each_test(log_finished_test)
   |> runner.run()
 }

 fn log_finished_test(info: TestInfo) -> Result(Nil, String) {
   io.println(\"finished \" <> info.name)
   Ok(Nil)
 }
 ```").
after_each_test(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), lists:append(erlang:element(13, Builder), [Hook]), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec before_each_suite(run_builder(), fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs before each suite.

 The hook receives `types.SuiteInfo` for the suite about to run. It runs
 in the setup process of the suite, so a resource that it starts lives
 until the `after_each_suite` hooks of the suite end. It gets the default
 timeout of the suite.
 If it returns `Error(\"...\")`, times out or crashes, all tests in that suite are
 marked `SetupFailed`, the suite does not run, and `after_each_suite`
 still runs.

 The hook does not run for a suite that has no test after filtering.

 ## Example

 ### Log each suite before it runs <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/before_each_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/types.{type RunReport, type SuiteInfo}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.before_each_suite(log_suite_start)
   |> runner.run()
 }

 fn log_suite_start(info: SuiteInfo) -> Result(Nil, String) {
   io.println(\"starting suite \" <> info.name)
   Ok(Nil)
 }
 ```").
before_each_suite(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), lists:append(erlang:element(14, Builder), [Hook]), erlang:element(15, Builder), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec after_each_suite(run_builder(), fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs after each suite.

 The hook receives `types.SuiteInfo` for the suite that just ran. It runs
 in the setup process of the suite, with the default timeout of the
 suite. Every `after_each_suite` hook runs, also after one fails. If it
 returns `Error(\"...\")`, times out or crashes, the
 run report gets a `types.TeardownFailed` with hook `AfterEachSuiteHook`
 and the suite name in `path`, and the run fails.

 The hook does not run for a suite that has no test after filtering.

 ## Example

 ### Log each suite after it runs <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/after_each_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/types.{type RunReport, type SuiteInfo}
 import dream_test/unit.{describe, it}
 import gleam/io

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.after_each_suite(log_suite_end)
   |> runner.run()
 }

 fn log_suite_end(info: SuiteInfo) -> Result(Nil, String) {
   io.println(\"finished suite \" <> info.name)
   Ok(Nil)
 }
 ```").
after_each_suite(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), lists:append(erlang:element(15, Builder), [Hook]), erlang:element(16, Builder), erlang:element(17, Builder)}.

-spec before_all_suites(run_builder(), fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs before all suites.

 The hook receives the full list of `SuiteInfo` after filtering. It runs
 in the setup process of the run, so a resource that it starts (for
 example a pool that links to the caller) lives until `after_all_suites`
 stops it. It gets the default timeout.
 If it returns `Error(\"...\")`, times out or crashes, all selected tests are marked
 `SetupFailed`, no suite runs, and `after_all_suites` still runs.

 The hook does not run when the run has no test after filtering.

 ## Example

 ### Count the suites before the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/before_all_suites.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/types.{type RunReport, type SuiteInfo}
 import dream_test/unit.{describe, it}
 import gleam/int
 import gleam/io
 import gleam/list

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
     describe(\"Orders\", [
       it(\"lists no orders\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.before_all_suites(log_suite_count)
   |> runner.run()
 }

 fn log_suite_count(suites: List(SuiteInfo)) -> Result(Nil, String) {
   io.println(\"running \" <> int.to_string(list.length(suites)) <> \" suites\")
   Ok(Nil)
 }
 ```").
before_all_suites(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), lists:append(erlang:element(16, Builder), [Hook]), erlang:element(17, Builder)}.

-spec after_all_suites(run_builder(), fun((list(dream_test@types:suite_info())) -> {ok, nil} | {error, binary()})) -> run_builder().
-doc(~" Register a runner-level hook that runs after all suites.

 The hook receives the full list of `SuiteInfo` after filtering. It runs
 in the setup process of the run, with the default timeout. Every
 `after_all_suites` hook runs, also after one fails. If it returns
 `Error(\"...\")`, times out or crashes, the
 run report gets a `types.TeardownFailed` with hook `AfterAllSuitesHook`
 and `path: []`, and the run fails.

 The hook does not run when the run has no test after filtering.

 ## Example

 ### Count the suites after the run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/runner/after_all_suites.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/types.{type RunReport, type SuiteInfo}
 import dream_test/unit.{describe, it}
 import gleam/int
 import gleam/io
 import gleam/list

 pub fn main() -> RunReport {
   runner.new([
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ]),
     describe(\"Orders\", [
       it(\"lists no orders\", fn() { Ok(succeed()) }),
     ]),
   ])
   |> runner.after_all_suites(log_suites_run)
   |> runner.run()
 }

 fn log_suites_run(suites: List(SuiteInfo)) -> Result(Nil, String) {
   io.println(\"ran \" <> int.to_string(list.length(suites)) <> \" suites\")
   Ok(Nil)
 }
 ```").
after_all_suites(Builder, Hook) ->
    {run_builder, erlang:element(2, Builder), erlang:element(3, Builder), erlang:element(4, Builder), erlang:element(5, Builder), erlang:element(6, Builder), erlang:element(7, Builder), erlang:element(8, Builder), erlang:element(9, Builder), erlang:element(10, Builder), erlang:element(11, Builder), erlang:element(12, Builder), erlang:element(13, Builder), erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(16, Builder), lists:append(erlang:element(17, Builder), [Hook])}.

-spec default_output() -> output().
default_output() ->
    {output, fun gleam_stdlib:print/1, fun gleam_stdlib:print_error/1}.

-spec run_output(run_builder()) -> output().
run_output(Builder) ->
    case erlang:element(10, Builder) of
        {some, Output} ->
            Output;

        none ->
            default_output()
    end.

-spec maybe_exit_on_failure(boolean(), dream_test@types:run_report(), boolean()) -> nil.
maybe_exit_on_failure(Should_exit, Report, Coverage_succeeded) ->
    Should_stop = Should_exit andalso (dream_test@types:failed(Report) orelse not Coverage_succeeded),
    case Should_stop of
        true ->
            dream_test_runner_ffi:end_program(1);

        false ->
            nil
    end.

-spec is_failure(dream_test@types:test_result()) -> boolean().
is_failure(Result) ->
    dream_test@types:is_failure(erlang:element(4, Result)).

-spec is_passed(dream_test@types:test_result()) -> boolean().
is_passed(Result) ->
    erlang:element(4, Result) =:= passed.

-spec run_outcome(dream_test@types:run_report(), boolean()) -> dream_test@reporters@coverage:run_outcome().
run_outcome(Report, Exit_on_failure) ->
    Tests = dream_test@types:report_tests(Report),
    Counts = dream_test@reporters@summary:count(Report),
    {run_outcome, gleam@list:count(Tests, fun is_passed/1), gleam@list:count(Tests, fun is_failure/1), erlang:element(9, Counts), erlang:element(10, Counts), erlang:length(dream_test@types:report_reporter_crashes(Report)), dream_test@types:failed_with_no_tests(Report), Exit_on_failure}.

-spec write_coverage_error(dream_test@coverage:coverage_error(), output(), dream_test@reporters@coverage:run_outcome()) -> boolean().
write_coverage_error(Error, Output, Outcome) ->
    {output, _, Write_error} = Output,
    Write_error(dream_test@reporters@coverage:render_failure(Error, Outcome)),
    false.

-spec write_minimum_result({ok, nil} | {error, dream_test@coverage:coverage_error()}, output(), dream_test@reporters@coverage:run_outcome()) -> boolean().
write_minimum_result(Result, Output, Outcome) ->
    case Result of
        {ok, nil} ->
            true;

        {error, Error} ->
            write_coverage_error(Error, Output, Outcome)
    end.

-spec output_out(output()) -> fun((binary()) -> nil).
output_out(Output) ->
    {output, Out, _} = Output,
    Out.

-spec write_coverage_result({ok, dream_test@coverage@report:coverage_report()} | {error, dream_test@coverage:coverage_error()}, dream_test@coverage:coverage_config(), output(), dream_test@reporters@coverage:run_outcome()) -> boolean().
write_coverage_result(Result, Config, Output, Outcome) ->
    case Result of
        {ok, Report} ->
            (output_out(Output))(dream_test@reporters@coverage:render(Report, Config)),
            Total_met = write_minimum_result(dream_test@coverage:check_minimum(Config, Report), Output, Outcome),
            Each_file_met = write_minimum_result(dream_test@coverage:check_minimum_per_file(Config, Report), Output, Outcome),
            Total_met andalso Each_file_met;

        {error, Error} ->
            write_coverage_error(Error, Output, Outcome)
    end.

-spec finish_coverage(coverage_state(), output(), dream_test@reporters@coverage:run_outcome()) -> boolean().
-doc(~" Print the coverage table to the reporter output, or the coverage failure
 block to the error output (once, after the results reporters).
 Returns `False` on error.").
finish_coverage(State, Output, Outcome) ->
    case State of
        coverage_off ->
            true;

        {coverage_running, Session, Config} ->
            write_coverage_result(dream_test@coverage:finish(Session), Config, Output, Outcome);

        {coverage_start_failed, Error} ->
            write_coverage_error(Error, Output, Outcome)
    end.

-spec with_no_tests_allowed(dream_test@types:run_report(), boolean()) -> dream_test@types:run_report().
-doc(~" `report`, with a run of no test allowed when `allowed` is `True`.").
with_no_tests_allowed(Report, Allowed) ->
    case Allowed of
        true ->
            dream_test@types:allow_no_tests(Report);

        false ->
            Report
    end.

-spec one_line(binary()) -> binary().
-doc(~" The lines of `text`, each without the spaces at its start, joined with
 one space.").
one_line(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:split(_pipe, ~"\n"),
    _pipe@2 = gleam@list:map(_pipe@1, fun gleam@string:trim_start/1),
    gleam@string:join(_pipe@2, ~" ").

-spec shown_crash_reason(binary()) -> binary().
-doc(~" `reason`, or its first `shown_crash_reason_length` characters and a
 note that says where the full reason is.").
shown_crash_reason(Reason) ->
    case string:length(Reason) > 200 of
        true ->
            <<<<<<(gleam@string:slice(Reason, 0, 200))/binary, " ... (cut at "/utf8>>/binary, (erlang:integer_to_binary(200))/binary>>/binary, " characters, and types.report_reporter_crashes has the full reason)"/utf8>>;

        false ->
            Reason
    end.

-spec custom_reporter_crash(integer(), binary()) -> binary().
custom_reporter_crash(Position, Crash) ->
    <<<<<<<<<<<<<<<<"\nResults reporter failed\n"/utf8, "  The Custom results reporter at position "/utf8>>/binary, (erlang:integer_to_binary(Position))/binary>>/binary, " in runner.results_reporters crashed: "/utf8>>/binary, (shown_crash_reason(one_line(Crash)))/binary>>/binary, "\n"/utf8>>/binary, "  Reason: its render function crashed, so this reporter wrote no report.\n"/utf8>>/binary, "  Fix: make the render function return a String for every RunReport.\n"/utf8>>/binary, "\n"/utf8>>.

-spec write_custom_report({ok, binary()} | {error, binary()}, fun((binary()) -> nil), fun((binary()) -> nil), integer()) -> list(dream_test@types:reporter_crash()).
write_custom_report(Rendered, Write_out, Write_error, Position) ->
    case Rendered of
        {ok, Text} ->
            Write_out(Text),
            [];

        {error, Crash} ->
            Write_error(custom_reporter_crash(Position, Crash)),
            [{reporter_crash, Position, Crash}]
    end.

-spec write_results_reporter(dream_test@reporters@types:results_reporter(), dream_test@types:run_report(), output(), integer()) -> list(dream_test@types:reporter_crash()).
-doc(~" Write the report of one results reporter, and return its crash when
 its render function crashed, else `[]`.").
write_results_reporter(Reporter, Report, Output, Position) ->
    {output, Write_out, Write_error} = Output,
    case Reporter of
        {bdd, Config} ->
            Write_out(dream_test@reporters@bdd:render(Config, Report)),
            [];

        {json, Config@1} ->
            Write_out(dream_test@reporters@json:render(Config@1, Report)),
            [];

        {custom, Render} ->
            write_custom_report(sandbox_ffi:run_catching(Render, Report), Write_out, Write_error, Position)
    end.

-spec write_results_reporters_loop(list(dream_test@reporters@types:results_reporter()), dream_test@types:run_report(), output(), integer(), list(dream_test@types:reporter_crash())) -> list(dream_test@types:reporter_crash()).
write_results_reporters_loop(Reporters, Report, Output, Position, Crashes_in_reverse) ->
    case Reporters of
        [] ->
            lists:reverse(Crashes_in_reverse);

        [Reporter | Rest] ->
            write_results_reporters_loop(Rest, Report, Output, Position + 1, lists:append(write_results_reporter(Reporter, Report, Output, Position), Crashes_in_reverse))
    end.

-spec write_results_reporters(list(dream_test@reporters@types:results_reporter()), dream_test@types:run_report(), output()) -> list(dream_test@types:reporter_crash()).
-doc(~" Write the report of each results reporter in list order, and return
 the reporters that crashed. A crash does not stop the run: the runner
 writes a named error to the error output and goes on with the next
 reporter. Positions start at 1 and count every reporter in the list.").
write_results_reporters(Reporters, Report, Output) ->
    write_results_reporters_loop(Reporters, Report, Output, 1, []).

-spec write_progress_event(dream_test@reporters@progress:progress_reporter(), dream_test@reporters@progress:progress_event(), output()) -> nil.
write_progress_event(Reporter, Event, Output) ->
    (output_out(Output))(dream_test@reporters@progress:line(Reporter, Event)).

-spec all_suites_hooks(list(suite_run()), list(QTO)) -> list(QTO).
-doc(~" The hooks around all suites: none when no suite has a test to run.").
all_suites_hooks(Suite_runs, Hooks) ->
    case Suite_runs of
        [] ->
            [];

        _ ->
            Hooks
    end.

-spec call_suite_hook(suite_hook_call(any())) -> {ok, nil} | {error, binary()}.
call_suite_hook(Call) ->
    (erlang:element(2, Call))(erlang:element(3, Call)).

-spec suite_setup_stopped(suite_teardown(any()), binary(), list(list(binary()))) -> dream_test@types:hook_failure().
suite_setup_stopped(Teardown, Reason, Not_run) ->
    {setup_stopped, erlang:element(7, Teardown), erlang:element(4, Teardown), Reason, Not_run}.

-spec suite_scope_message(binary(), list(binary())) -> binary().
-doc(~" The text, then ` in <suite>` for a scope of one suite.").
suite_scope_message(Text, Scope) ->
    case Scope of
        [] ->
            Text;

        _ ->
            <<<<Text/binary, " in "/utf8>>/binary, (gleam@string:join(Scope, ~" > "))/binary>>
    end.

-spec suite_hook_crash_message(list(binary()), binary()) -> binary().
-doc(~" `hook crashed: <reason>` for a hook of the whole run, and
 `hook crashed in <suite>: <reason>` for a hook of one suite.").
suite_hook_crash_message(Scope, Reason) ->
    <<<<(suite_scope_message(~"hook crashed", Scope))/binary, ": "/utf8>>/binary, Reason/binary>>.

-spec add_hook_failure(suite_teardown(any()), binary(), list(dream_test@types:hook_failure())) -> list(dream_test@types:hook_failure()).
-doc(~" Put a failure of a teardown hook in front of `failures_rev`.").
add_hook_failure(Teardown, Message, Failures_rev) ->
    [{teardown_failed, erlang:element(6, Teardown), erlang:element(4, Teardown), Message} | Failures_rev].

-spec suite_hook_timeout_message(list(binary())) -> binary().
-doc(~" `hook timed out` for a hook of the whole run, and
 `hook timed out in <suite>` for a hook of one suite.").
suite_hook_timeout_message(Scope) ->
    suite_scope_message(~"hook timed out", Scope).

-spec suite_teardown_result(suite_teardown(QOO), fun((QOO) -> {ok, nil} | {error, binary()}), list(fun((QOO) -> {ok, nil} | {error, binary()})), dream_test@sandbox:setup_process_result(suite_hook_call(QOO), {ok, nil} | {error, binary()}), list(dream_test@types:hook_failure())) -> {gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QOO), {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())}.
suite_teardown_result(Teardown, Hook, Rest, Setup_process_result, Failures_rev) ->
    case Setup_process_result of
        {setup_process_returned, Setup_process, {ok, nil}} ->
            run_suite_teardown_hooks(Teardown, Rest, {some, Setup_process}, Failures_rev);

        {setup_process_returned, Setup_process@1, {error, Message}} ->
            run_suite_teardown_hooks(Teardown, Rest, {some, Setup_process@1}, add_hook_failure(Teardown, Message, Failures_rev));

        {setup_process_caught, Setup_process@2, Reason} ->
            run_suite_teardown_hooks(Teardown, Rest, {some, Setup_process@2}, add_hook_failure(Teardown, suite_hook_crash_message(erlang:element(4, Teardown), Reason), Failures_rev));

        setup_process_timed_out ->
            run_suite_teardown_hooks(Teardown, Rest, none, add_hook_failure(Teardown, suite_hook_timeout_message(erlang:element(4, Teardown)), Failures_rev));

        {setup_process_exited, Reason@1} ->
            run_suite_teardown_hooks(Teardown, Rest, none, add_hook_failure(Teardown, suite_hook_crash_message(erlang:element(4, Teardown), Reason@1), Failures_rev));

        {setup_process_lost, Reason@2} ->
            run_suite_teardown_hooks(Teardown, [Hook | Rest], none, [suite_setup_stopped(Teardown, Reason@2, []) | Failures_rev])
    end.

-spec run_suite_teardown_hooks(suite_teardown(QOD), list(fun((QOD) -> {ok, nil} | {error, binary()})), gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QOD), {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())) -> {gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QOD), {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())}.
-doc(~" Run every suite-level teardown hook, also after one fails, and give
 the failures newest first, in front of `failures_rev`. After a timeout
 or an exit of the setup process, the next hook runs in a new setup process. A setup process
 that stopped before a hook started means that the setup stopped: the
 hook runs again in a new setup process, so it never stays not run.").
run_suite_teardown_hooks(Teardown, Hooks, Setup_process, Failures_rev) ->
    case Hooks of
        [] ->
            {Setup_process, Failures_rev};

        [Hook | Rest] ->
            suite_teardown_result(Teardown, Hook, Rest, dream_test@sandbox:run_in_setup_process(Setup_process, erlang:element(5, Teardown), fun call_suite_hook/1, {suite_hook_call, Hook, erlang:element(3, Teardown)}), Failures_rev)
    end.

-spec run_suite_teardown(suite_teardown(QNN), gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QNN), {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())) -> list(dream_test@types:hook_failure()).
-doc(~" Run the teardown hooks, then stop the last setup process.").
run_suite_teardown(Teardown, Setup_process, Failures_rev) ->
    {Last_setup_process, Next_failures_rev} = run_suite_teardown_hooks(Teardown, erlang:element(2, Teardown), Setup_process, Failures_rev),
    _ = gleam@option:map(Last_setup_process, fun dream_test@sandbox:stop_setup_process/1),
    lists:reverse(Next_failures_rev).

-spec stop_checked_suite_setup_process(suite_teardown(QNT), {ok, dream_test@sandbox:setup_process(suite_hook_call(QNT), {ok, nil} | {error, binary()})} | {error, binary()}) -> list(dream_test@types:hook_failure()).
-doc(~" Stop the setup process of a scope with no teardown hook, or report that it
 stopped already.").
stop_checked_suite_setup_process(Teardown, Checked) ->
    case Checked of
        {ok, Setup_process} ->
            dream_test@sandbox:stop_setup_process(Setup_process),
            [];

        {error, Reason} ->
            [suite_setup_stopped(Teardown, Reason, [])]
    end.

-spec finish_suite_scope(suite_teardown(QNI), gleam@option:option(suite_scope_setup_process(QNI))) -> list(dream_test@types:hook_failure()).
-doc(~" End a suite-level scope: report a setup process that stopped while the suites
 ran, run every teardown hook (in the setup process while it is alive, else in
 a new setup process), then stop the setup process. Gives the failures in the order that
 they happened.").
finish_suite_scope(Teardown, Setup_process) ->
    case {Setup_process, erlang:element(2, Teardown)} of
        {none, _} ->
            run_suite_teardown(Teardown, none, []);

        {{some, {suite_setup_process_gone, Reason, Not_run}}, _} ->
            run_suite_teardown(Teardown, none, [suite_setup_stopped(Teardown, Reason, Not_run)]);

        {{some, {suite_setup_process_alive, Alive}}, []} ->
            stop_checked_suite_setup_process(Teardown, dream_test@sandbox:check_setup_process(Alive));

        {{some, {suite_setup_process_alive, Alive@1}}, _} ->
            run_suite_teardown(Teardown, {some, Alive@1}, [])
    end.

-spec alive_suite_setup_process(gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QMG), {ok, nil} | {error, binary()}))) -> gleam@option:option(suite_scope_setup_process(QMG)).
alive_suite_setup_process(Setup_process) ->
    case Setup_process of
        {some, Setup_process@1} ->
            {some, {suite_setup_process_alive, Setup_process@1}};

        none ->
            none
    end.

-spec emit_test_finished_progress(gleam@option:option(dream_test@reporters@progress:progress_reporter()), output(), integer(), integer(), dream_test@types:test_result()) -> integer().
emit_test_finished_progress(Progress_reporter, Output, Completed, Total, Result) ->
    Next_completed = Completed + 1,
    case Progress_reporter of
        none ->
            Next_completed;

        {some, Reporter} ->
            write_progress_event(Reporter, {test_finished_progress, Next_completed, Total, Result}, Output),
            Next_completed
    end.

-spec emit_test_finished_progress_results(gleam@option:option(dream_test@reporters@progress:progress_reporter()), output(), integer(), integer(), list(dream_test@types:test_result())) -> integer().
emit_test_finished_progress_results(Progress_reporter, Output, Completed, Total, Results) ->
    case Results of
        [] ->
            Completed;

        [Result | Rest] ->
            emit_test_finished_progress_results(Progress_reporter, Output, emit_test_finished_progress(Progress_reporter, Output, Completed, Total, Result), Total, Rest)
    end.

-spec hook_failure(binary(), binary()) -> dream_test@types:assertion_failure().
hook_failure(Operator, Message) ->
    {assertion_failure, Operator, Message, none}.

-spec setup_failed_result_for_test_info(dream_test@types:test_info(), binary(), binary()) -> dream_test@types:test_result().
setup_failed_result_for_test_info(Info, Operator, Message) ->
    {test_info, Name, Groups, Tags, Kind, _} = Info,
    {test_result, Name, Groups, setup_failed, 0, Tags, [hook_failure(Operator, Message)], Kind}.

-spec setup_failed_results_from_tests_rev(list(dream_test@types:test_info()), binary(), binary(), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
setup_failed_results_from_tests_rev(Tests, Operator, Message, Acc_rev) ->
    case Tests of
        [] ->
            Acc_rev;

        [Test_info | Rest] ->
            setup_failed_results_from_tests_rev(Rest, Operator, Message, [setup_failed_result_for_test_info(Test_info, Operator, Message) | Acc_rev])
    end.

-spec setup_failed_results_from_suites_rev(list(dream_test@types:suite_info()), binary(), binary(), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
setup_failed_results_from_suites_rev(Suites, Operator, Message, Acc_rev) ->
    case Suites of
        [] ->
            Acc_rev;

        [Suite | Rest] ->
            setup_failed_results_from_suites_rev(Rest, Operator, Message, setup_failed_results_from_tests_rev(erlang:element(3, Suite), Operator, Message, Acc_rev))
    end.

-spec setup_failed_results_from_suites(list(dream_test@types:suite_info()), binary(), binary()) -> list(dream_test@types:test_result()).
setup_failed_results_from_suites(Suites, Operator, Message) ->
    _pipe = setup_failed_results_from_suites_rev(Suites, Operator, Message, []),
    lists:reverse(_pipe).

-spec stopped_setup_process(dream_test@parallel:outer_setup(), dream_test@types:setup_hook()) -> {ok, suite_scope_setup_process(any())} | {error, nil}.
stopped_setup_process(Outer_setup, Setup) ->
    case Outer_setup of
        {setup_stopped, Stopped, _, Reason, Not_run} when Stopped =:= Setup ->
            {ok, {suite_setup_process_gone, Reason, Not_run}};

        _ ->
            {error, nil}
    end.

-spec stopped_setup_process_or_next({ok, suite_scope_setup_process(QSF)} | {error, nil}, list(dream_test@parallel:outer_setup()), dream_test@types:setup_hook()) -> {ok, suite_scope_setup_process(QSF)} | {error, nil}.
stopped_setup_process_or_next(Found, Rest, Setup) ->
    case Found of
        {ok, Gone} ->
            {ok, Gone};

        {error, nil} ->
            find_stopped_setup_process(Rest, Setup)
    end.

-spec find_stopped_setup_process(list(dream_test@parallel:outer_setup()), dream_test@types:setup_hook()) -> {ok, suite_scope_setup_process(any())} | {error, nil}.
-doc(~" The first of `outer_setups` that says the setup `setup` stopped, as
 a gone setup process.").
find_stopped_setup_process(Outer_setups, Setup) ->
    case Outer_setups of
        [] ->
            {error, nil};

        [Outer_setup | Rest] ->
            stopped_setup_process_or_next(stopped_setup_process(Outer_setup, Setup), Rest, Setup)
    end.

-spec stopped_suite_setup_process(gleam@option:option(suite_scope_setup_process(QRU)), dream_test@types:setup_hook(), list(dream_test@parallel:outer_setup())) -> gleam@option:option(suite_scope_setup_process(QRU)).
-doc(~" The setup process after the executor ran: gone when the executor saw the
 setup `setup` stopped. The check of the executor took the down message of
 the setup process, so its reason comes from `outer_setups`, with the tests that
 the executor did not run because of it.").
stopped_suite_setup_process(Setup_process, Setup, Outer_setups) ->
    case {Setup_process, find_stopped_setup_process(Outer_setups, Setup)} of
        {{some, _}, {ok, Gone}} ->
            {some, Gone};

        {_, _} ->
            Setup_process
    end.

-spec check_suite_setup_process(dream_test@sandbox:setup_process(suite_hook_call(any()), {ok, nil} | {error, binary()})) -> {ok, nil} | {error, binary()}.
check_suite_setup_process(Setup_process) ->
    _pipe = dream_test@sandbox:check_setup_process(Setup_process),
    gleam@result:replace(_pipe, nil).

-spec outer_setup(dream_test@types:setup_hook(), list(binary()), gleam@option:option(suite_scope_setup_process(any()))) -> list(dream_test@parallel:outer_setup()).
-doc(~" The suite-level setup of `setup_process` as the executor sees it: no setup
 when it has no setup process.").
outer_setup(Setup, Scope, Setup_process) ->
    case Setup_process of
        none ->
            [];

        {some, {suite_setup_process_alive, Alive}} ->
            [{setup_running, Setup, Scope, fun() ->
                check_suite_setup_process(Alive)
            end}];

        {some, {suite_setup_process_gone, Reason, Not_run}} ->
            [{setup_stopped, Setup, Scope, Reason, Not_run}]
    end.

-spec run_suite_tests(suite_tests(), list(dream_test@parallel:outer_setup())) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
-doc(~" Run the tests of one suite in the executor, inside `outer_setups`.").
run_suite_tests(Suite_run, Outer_setups) ->
    dream_test@suite:run(erlang:element(2, Suite_run), {run_input, erlang:element(3, Suite_run), erlang:element(11, Suite_run), erlang:element(5, Suite_run), output_out(erlang:element(6, Suite_run)), erlang:element(7, Suite_run), erlang:element(8, Suite_run), erlang:element(9, Suite_run), erlang:element(10, Suite_run), Outer_setups}).

-spec setup_failed_results_from_tests(list(dream_test@types:test_info()), binary(), binary()) -> list(dream_test@types:test_result()).
setup_failed_results_from_tests(Tests, Operator, Message) ->
    _pipe = setup_failed_results_from_tests_rev(Tests, Operator, Message, []),
    lists:reverse(_pipe).

-spec suite_setup_result(suite_setup(QNA), dream_test@sandbox:setup_process_result(suite_hook_call(QNA), {ok, nil} | {error, binary()})) -> suite_setup_result(QNA).
suite_setup_result(Rest, Setup_process_result) ->
    case Setup_process_result of
        {setup_process_returned, Setup_process, {ok, nil}} ->
            run_suite_level_hooks(Rest, {some, Setup_process});

        {setup_process_returned, Setup_process@1, {error, Message}} ->
            {suite_setup_failed, {some, Setup_process@1}, Message};

        {setup_process_caught, Setup_process@2, Reason} ->
            {suite_setup_failed, {some, Setup_process@2}, suite_hook_crash_message(erlang:element(4, Rest), Reason)};

        setup_process_timed_out ->
            {suite_setup_failed, none, suite_hook_timeout_message(erlang:element(4, Rest))};

        {setup_process_exited, Reason@1} ->
            {suite_setup_ran, {some, {suite_setup_process_gone, Reason@1, []}}};

        {setup_process_lost, Reason@1} ->
            {suite_setup_ran, {some, {suite_setup_process_gone, Reason@1, []}}}
    end.

-spec run_suite_level_hooks(suite_setup(QMV), gleam@option:option(dream_test@sandbox:setup_process(suite_hook_call(QMV), {ok, nil} | {error, binary()}))) -> suite_setup_result(QMV).
-doc(~" Run suite-level setup hooks in order, in the setup process of their
 scope, and stop at the first failure or when the setup process exits. The
 first hook starts the setup process, so a resource that a hook starts lives
 until the setup process stops after the teardown hooks. Each hook gets the
 timeout of the scope.

 A hook that returns `Error`, crashes or times out is a failure of the
 hook. A setup process that exits, while a hook runs or between two
 hooks, stops the setup.").
run_suite_level_hooks(Setup, Setup_process) ->
    case erlang:element(2, Setup) of
        [] ->
            {suite_setup_ran, alive_suite_setup_process(Setup_process)};

        [Hook | Rest] ->
            suite_setup_result({suite_setup, Rest, erlang:element(3, Setup), erlang:element(4, Setup), erlang:element(5, Setup)}, dream_test@sandbox:run_in_setup_process(Setup_process, erlang:element(5, Setup), fun call_suite_hook/1, {suite_hook_call, Hook, erlang:element(3, Setup)}))
    end.

-spec run_one_suite(suite_tests(), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))) -> {collected(), integer(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))}.
-doc(~" Run `before_each_suite`, then the tests of one suite, then
 `after_each_suite`. A failed `before_each_suite` hook gives
 `SetupFailed` to every test of the suite. The executor checks the setup process
 of the whole run and the setup process of the suite before each test starts.").
run_one_suite(Suite_run, Before_each_suite_hooks, After_each_suite_hooks, All_suites_setup_process) ->
    Suite_scope = [erlang:element(2, erlang:element(4, Suite_run))],
    Before_result = run_suite_level_hooks({suite_setup, Before_each_suite_hooks, erlang:element(4, Suite_run), Suite_scope, erlang:element(3, erlang:element(3, Suite_run))}, none),
    {Tests_collected, Completed_after_tests, All_setup_process, Suite_setup_process} = case Before_result of
        {suite_setup_failed, Setup_process, Message} ->
            Setup_failures = setup_failed_results_from_tests(erlang:element(3, erlang:element(4, Suite_run)), ~"before_each_suite", Message),
            {{collected, Setup_failures, []}, emit_test_finished_progress_results(erlang:element(5, Suite_run), erlang:element(6, Suite_run), erlang:element(8, Suite_run), erlang:element(7, Suite_run), Setup_failures), All_suites_setup_process, alive_suite_setup_process(Setup_process)};

        {suite_setup_ran, Suite_setup_process@1} ->
            Result = run_suite_tests(Suite_run, lists:append(outer_setup(before_all_suites_hook, [], All_suites_setup_process), outer_setup(before_each_suite_hook, Suite_scope, Suite_setup_process@1))),
            {{collected, erlang:element(2, Result), erlang:element(3, Result)}, erlang:element(4, Result), stopped_suite_setup_process(All_suites_setup_process, before_all_suites_hook, erlang:element(6, Result)), stopped_suite_setup_process(Suite_setup_process@1, before_each_suite_hook, erlang:element(6, Result))}
    end,
    After_each_failures = finish_suite_scope({suite_teardown, After_each_suite_hooks, erlang:element(4, Suite_run), Suite_scope, erlang:element(3, erlang:element(3, Suite_run)), after_each_suite_hook, before_each_suite_hook}, Suite_setup_process),
    {{collected, erlang:element(2, Tests_collected), lists:append(erlang:element(3, Tests_collected), After_each_failures)}, Completed_after_tests, All_setup_process}.

-spec run_suite_after_run_setup_stopped(suite_tests(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))) -> {collected(), integer(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))}.
-doc(~" Run a suite after the setup process of the whole run stopped. No suite-level
 hook runs, and the executor gives `SetupFailed` to each test.").
run_suite_after_run_setup_stopped(Suite_run, All_suites_setup_process) ->
    Result = run_suite_tests(Suite_run, outer_setup(before_all_suites_hook, [], All_suites_setup_process)),
    {{collected, erlang:element(2, Result), erlang:element(3, Result)}, erlang:element(4, Result), stopped_suite_setup_process(All_suites_setup_process, before_all_suites_hook, erlang:element(6, Result))}.

-spec run_suite_in_run(suite_tests(), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))) -> {collected(), integer(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))}.
-doc(~" Run one suite in the scope of the whole run. After the setup process of the
 run stopped, no suite-level hook runs.").
run_suite_in_run(Suite_run, Before_each_suite_hooks, After_each_suite_hooks, All_suites_setup_process) ->
    case All_suites_setup_process of
        {some, {suite_setup_process_gone, _, _}} ->
            run_suite_after_run_setup_stopped(Suite_run, All_suites_setup_process);

        _ ->
            run_one_suite(Suite_run, Before_each_suite_hooks, After_each_suite_hooks, All_suites_setup_process)
    end.

-spec suite_run_config(dream_test@parallel:parallel_config(), gleam@option:option(dream_test@parallel:parallel_config())) -> dream_test@parallel:parallel_config().
suite_run_config(Default_config, Override) ->
    case Override of
        none ->
            Default_config;

        {some, Config} ->
            Config
    end.

-spec checked_suite_setup_process({ok, dream_test@sandbox:setup_process(suite_hook_call(QMQ), {ok, nil} | {error, binary()})} | {error, binary()}) -> suite_scope_setup_process(QMQ).
checked_suite_setup_process(Checked) ->
    case Checked of
        {ok, Alive} ->
            {suite_setup_process_alive, Alive};

        {error, Reason} ->
            {suite_setup_process_gone, Reason, []}
    end.

-spec refresh_suite_setup_process(gleam@option:option(suite_scope_setup_process(QML))) -> gleam@option:option(suite_scope_setup_process(QML)).
-doc(~" Look again at a setup process that was alive. The check takes the down
 message of a stopped setup process, so its reason is kept in `SuiteSetupProcessGone`.").
refresh_suite_setup_process(Setup_process) ->
    case Setup_process of
        {some, {suite_setup_process_alive, Alive}} ->
            {some, checked_suite_setup_process(dream_test@sandbox:check_setup_process(Alive))};

        _ ->
            Setup_process
    end.

-spec run_suites_with_hooks(list({suite_run(), dream_test@types:suite_info()}), dream_test@parallel:parallel_config(), gleam@option:option(dream_test@reporters@progress:progress_reporter()), output(), integer(), integer(), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:suite_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), gleam@option:option(fun((dream_test@types:test_info()) -> boolean())), collected(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))) -> {collected(), integer(), gleam@option:option(suite_scope_setup_process(list(dream_test@types:suite_info())))}.
run_suites_with_hooks(Suite_runs, Default_config, Progress_reporter, Output, Total, Completed, Before_each_suite_hooks, After_each_suite_hooks, Runner_before_each_test, Runner_after_each_test, Keep, Collected, All_suites_setup_process) ->
    Checked_setup_process = refresh_suite_setup_process(All_suites_setup_process),
    case Suite_runs of
        [] ->
            {Collected, Completed, Checked_setup_process};

        [{{suite_run, Suite, Override, _}, Suite_info} | Rest] ->
            Suite_run = {suite_tests, Suite, suite_run_config(Default_config, Override), Suite_info, Progress_reporter, Output, Total, Completed, Runner_before_each_test, Runner_after_each_test, Keep},
            {Suite_collected, Completed_after_suite, Setup_process_after_suite} = run_suite_in_run(Suite_run, Before_each_suite_hooks, After_each_suite_hooks, Checked_setup_process),
            run_suites_with_hooks(Rest, Default_config, Progress_reporter, Output, Total, Completed_after_suite, Before_each_suite_hooks, After_each_suite_hooks, Runner_before_each_test, Runner_after_each_test, Keep, {collected, lists:append(erlang:element(2, Collected), erlang:element(2, Suite_collected)), lists:append(erlang:element(3, Collected), erlang:element(3, Suite_collected))}, Setup_process_after_suite)
    end.

-spec coverage_state_from_start({ok, dream_test@coverage:coverage_session()} | {error, dream_test@coverage:coverage_error()}, dream_test@coverage:coverage_config()) -> coverage_state().
coverage_state_from_start(Result, Config) ->
    case Result of
        {ok, Session} ->
            {coverage_running, Session, Config};

        {error, Error} ->
            {coverage_start_failed, Error}
    end.

-spec start_coverage_with(dream_test@coverage:coverage_config()) -> coverage_state().
start_coverage_with(Config) ->
    coverage_state_from_start(dream_test@coverage:start(Config), Config).

-spec start_coverage_from_environment({ok, binary()} | {error, nil}, dream_test@coverage:coverage_config()) -> coverage_state().
start_coverage_from_environment(Value, Config) ->
    case Value of
        {error, nil} ->
            coverage_off;

        {ok, ~"1"} ->
            start_coverage_with(Config);

        {ok, ~"true"} ->
            start_coverage_with(Config);

        {ok, ~"0"} ->
            coverage_off;

        {ok, ~"false"} ->
            coverage_off;

        {ok, Other} ->
            {coverage_start_failed, {invalid_environment_value, ~"DREAM_TEST_COVERAGE", Other}}
    end.

-spec start_coverage(coverage_request()) -> coverage_state().
start_coverage(Request) ->
    case Request of
        no_coverage ->
            coverage_off;

        {always_coverage, Config} ->
            start_coverage_with(Config);

        {coverage_from_environment, Config@1} ->
            start_coverage_from_environment(dream_test_coverage_ffi:environment_variable(~"DREAM_TEST_COVERAGE"), Config@1)
    end.

-spec suite_info_of_pair({suite_run(), dream_test@types:suite_info()}) -> dream_test@types:suite_info().
suite_info_of_pair(Pair) ->
    erlang:element(2, Pair).

-spec all_sources_match(binary(), list(dream_test@types:test_info())) -> boolean().
all_sources_match(Value, Rest) ->
    case Rest of
        [] ->
            true;

        [{test_info, _, _, _, _, Source} | Next] ->
            case Source of
                {some, S} ->
                    case S =:= Value of
                        true ->
                            all_sources_match(Value, Next);

                        false ->
                            false
                    end;

                none ->
                    false
            end
    end.

-spec suite_source_from_tests_with_first(gleam@option:option(binary()), list(dream_test@types:test_info())) -> gleam@option:option(binary()).
suite_source_from_tests_with_first(First, Rest) ->
    case First of
        none ->
            none;

        {some, Value} ->
            case all_sources_match(Value, Rest) of
                true ->
                    {some, Value};

                false ->
                    none
            end
    end.

-spec suite_source_from_tests(list(dream_test@types:test_info())) -> gleam@option:option(binary()).
suite_source_from_tests(Tests) ->
    case Tests of
        [] ->
            none;

        [{test_info, _, _, _, _, Source} | Rest] ->
            suite_source_from_tests_with_first(Source, Rest)
    end.

-spec suite_info_from_suite_run(suite_run()) -> dream_test@types:suite_info().
suite_info_from_suite_run(Suite_run) ->
    Source = suite_source_from_tests(erlang:element(4, Suite_run)),
    {suite_info, dream_test@suite:name(erlang:element(2, Suite_run)), erlang:element(4, Suite_run), Source}.

-spec suite_runs_with_infos(list(suite_run()), list({suite_run(), dream_test@types:suite_info()})) -> list({suite_run(), dream_test@types:suite_info()}).
-doc(~" Each suite run with the `SuiteInfo` of its suite, so the hooks of a
 suite always get the info of the suite that runs.").
suite_runs_with_infos(Suite_runs, Acc_rev) ->
    case Suite_runs of
        [] ->
            lists:reverse(Acc_rev);

        [Suite_run | Rest] ->
            suite_runs_with_infos(Rest, [{Suite_run, suite_info_from_suite_run(Suite_run)} | Acc_rev])
    end.

-spec add_test_count(integer(), suite_run()) -> integer().
add_test_count(Count, Suite_run) ->
    Count + erlang:length(erlang:element(4, Suite_run)).

-spec count_total_tests(list(suite_run())) -> integer().
count_total_tests(Suite_runs) ->
    gleam@list:fold(Suite_runs, 0, fun add_test_count/2).

-spec keep_every_test(dream_test@types:test_info()) -> boolean().
keep_every_test(_) ->
    true.

-spec add_kept_suite_run(suite_run(), list(dream_test@types:test_info()), list(suite_run())) -> list(suite_run()).
-doc(~" Add the suite run with the tests `kept`, when there is at least one.").
add_kept_suite_run(Suite_run, Kept, Kept_rev) ->
    case Kept of
        [] ->
            Kept_rev;

        _ ->
            [{suite_run, erlang:element(2, Suite_run), erlang:element(3, Suite_run), Kept} | Kept_rev]
    end.

-spec filter_suite_runs(list(suite_run()), fun((dream_test@types:test_info()) -> boolean()), list(suite_run())) -> list(suite_run()).
filter_suite_runs(Suite_runs, Keep, Kept_rev) ->
    case Suite_runs of
        [] ->
            lists:reverse(Kept_rev);

        [Suite_run | Rest] ->
            filter_suite_runs(Rest, Keep, add_kept_suite_run(Suite_run, gleam@list:filter(erlang:element(4, Suite_run), Keep), Kept_rev))
    end.

-spec apply_test_filter(list(suite_run()), gleam@option:option(fun((dream_test@types:test_info()) -> boolean()))) -> list(suite_run()).
-doc(~" The suite runs that keep at least one test, each with only the tests
 that the filter keeps. A suite with no test to run is left out, with or
 without a filter, so its suite hooks do not run.").
apply_test_filter(Suite_runs, Predicate) ->
    filter_suite_runs(Suite_runs, gleam@option:unwrap(Predicate, fun keep_every_test/1), []).

-spec test_info_names(dream_test@types:test_info()) -> list(binary()).
test_info_names(Info) ->
    dream_test@types:full_name(erlang:element(3, Info), erlang:element(2, Info)).

-spec keeps_selected(gleam@option:option(fun((dream_test@types:test_info()) -> boolean())), list(dream_test@internal@only:only_path()), dream_test@types:test_info()) -> boolean().
keeps_selected(Filter, Paths, Info) ->
    dream_test@internal@only:selects(Paths, test_info_names(Info)) andalso (gleam@option:unwrap(Filter, fun keep_every_test/1))(Info).

-spec selection_filter(gleam@option:option(fun((dream_test@types:test_info()) -> boolean())), list(dream_test@internal@only:only_path())) -> gleam@option:option(fun((dream_test@types:test_info()) -> boolean())).
-doc(~" The filter of the run: the filter of `filter_tests`, and the `--only`
 paths when there are any. A test runs only when both keep it.").
selection_filter(Filter, Paths) ->
    case Paths of
        [] ->
            Filter;

        _ ->
            {some, fun(Info) ->
                keeps_selected(Filter, Paths, Info)
            end}
    end.

-spec run_selected(run_builder(), list(dream_test@internal@only:only_path())) -> dream_test@types:run_report().
run_selected(Builder, Paths) ->
    Keep = selection_filter(erlang:element(4, Builder), Paths),
    Selected_runs = apply_test_filter(erlang:element(2, Builder), Keep),
    Total = count_total_tests(Selected_runs),
    Suite_runs_with_infos = suite_runs_with_infos(Selected_runs, []),
    Suite_infos = gleam@list:map(Suite_runs_with_infos, fun suite_info_of_pair/1),
    Output = run_output(Builder),
    Coverage_state = start_coverage(erlang:element(11, Builder)),
    Completed0 = 0,
    Progress_reporter0 = erlang:element(8, Builder),
    Completed1 = case Progress_reporter0 of
        none ->
            Completed0;

        {some, Progress_reporter} ->
            write_progress_event(Progress_reporter, {run_started_progress, Total}, Output),
            Completed0
    end,
    All_suites_timeout_ms = erlang:element(3, erlang:element(3, Builder)),
    Before_all_result = run_suite_level_hooks({suite_setup, all_suites_hooks(Selected_runs, erlang:element(16, Builder)), Suite_infos, [], All_suites_timeout_ms}, none),
    {Collected, Completed2, All_suites_setup_process_after_run} = case Before_all_result of
        {suite_setup_ran, All_suites_setup_process} ->
            run_suites_with_hooks(Suite_runs_with_infos, erlang:element(3, Builder), Progress_reporter0, Output, Total, Completed1, erlang:element(14, Builder), erlang:element(15, Builder), erlang:element(12, Builder), erlang:element(13, Builder), Keep, {collected, [], []}, All_suites_setup_process);

        {suite_setup_failed, All_suites_setup_process@1, Message} ->
            Setup_failures = setup_failed_results_from_suites(Suite_infos, ~"before_all_suites", Message),
            Completed_after_failures = emit_test_finished_progress_results(Progress_reporter0, Output, Completed1, Total, Setup_failures),
            {{collected, Setup_failures, []}, Completed_after_failures, alive_suite_setup_process(All_suites_setup_process@1)}
    end,
    After_all_failures = finish_suite_scope({suite_teardown, all_suites_hooks(Selected_runs, erlang:element(17, Builder)), Suite_infos, [], All_suites_timeout_ms, after_all_suites_hook, before_all_suites_hook}, All_suites_setup_process_after_run),
    Hook_failures = lists:append(erlang:element(3, Collected), After_all_failures),
    Report = begin
        _pipe = dream_test@types:run_report(erlang:element(2, Collected), Hook_failures, []),
        with_no_tests_allowed(_pipe, erlang:element(7, Builder))
    end,
    Counts = dream_test@reporters@summary:count(Report),
    case Progress_reporter0 of
        none ->
            nil;

        {some, Progress_reporter@1} ->
            write_progress_event(Progress_reporter@1, {run_finished_progress, Completed2, Total, erlang:element(9, Counts), erlang:element(10, Counts)}, Output)
    end,
    Report@1 = begin
        _pipe@1 = dream_test@types:run_report(erlang:element(2, Collected), Hook_failures, write_results_reporters(erlang:element(9, Builder), Report, Output)),
        with_no_tests_allowed(_pipe@1, erlang:element(7, Builder))
    end,
    Coverage_succeeded = finish_coverage(Coverage_state, Output, run_outcome(Report@1, erlang:element(6, Builder))),
    maybe_exit_on_failure(erlang:element(6, Builder), Report@1, Coverage_succeeded),
    Report@1.

-spec run_or_stop(run_builder(), boolean(), {ok, list(dream_test@internal@only:only_path())} | {error, binary()}) -> dream_test@types:run_report().
-doc(~" Run the selected tests, or, for a wrong `--only`, write the error and
 end the program with exit status 1 before any test or hook runs.").
run_or_stop(Builder, Outermost, Checked) ->
    case Checked of
        {ok, Paths} ->
            Report = run_selected(Builder, Paths),
            dream_test_runner_ffi:finish_outermost_run(Outermost),
            Report;

        {error, Text} ->
            {output, _, Write_error} = run_output(Builder),
            Write_error(Text),
            dream_test_runner_ffi:finish_outermost_run(Outermost),
            dream_test_runner_ffi:end_program(1)
    end.

-spec suite_run_test_names(suite_run()) -> list(list(binary())).
suite_run_test_names(Suite_run) ->
    gleam@list:map(erlang:element(4, Suite_run), fun test_info_names/1).

-spec all_test_names(list(suite_run())) -> list(list(binary())).
-doc(~" The names of each test of the suite runs, before any filter.").
all_test_names(Suite_runs) ->
    gleam@list:flat_map(Suite_runs, fun suite_run_test_names/1).

-spec run_arguments(gleam@option:option(list(binary())), boolean()) -> list(binary()).
-doc(~" The arguments of the run: the given ones, the command line of the BEAM
 for the outermost run, or none.").
run_arguments(Arguments, Outermost) ->
    case {Arguments, Outermost} of
        {{some, Given}, _} ->
            Given;

        {none, true} ->
            dream_test_runner_ffi:command_line_arguments();

        {none, false} ->
            []
    end.

-spec takes_command_line(gleam@option:option(list(binary()))) -> boolean().
-doc(~" Whether this run reads the command line of the BEAM: only when no
 arguments were given to the builder, and no other run is in progress.
 A run inside a test of another run does not read it.").
takes_command_line(Arguments) ->
    case Arguments of
        {some, _} ->
            false;

        none ->
            dream_test_runner_ffi:start_outermost_run()
    end.

-spec run(run_builder()) -> dream_test@types:run_report().
-doc(~" Run all suites and return a `types.RunReport`.

 If a progress reporter is attached, the runner will emit progress output during
 the run. Results reporters print at the end of the run.

 With `exit_on_failure`, a failed run does not return: it writes all its
 output and then ends the program with exit status 1.

 The runner reads `--only \"<path>\"` from the command line:
 `gleam test -- --only \"Suite/group/test\"` runs only that test, and the
 path of a group or a suite runs all the tests in it. `--only` can come
 more than one time, and a test must also pass `filter_tests`. A path
 that selects no test, or a wrong `--only`, writes an error to the error
 output and ends the program with exit status 1 before any test runs.
 Only the outermost run reads the command line.

 A run that runs no test fails: a filter that keeps no test, or no
 suites. The BDD and Gherkin reporters write a `No tests ran` line after
 the summary line. Use `allow_no_tests` when a run can be empty on
 purpose.

 If the `render` function of a `reporter_types.Custom` reporter crashes,
 the runner writes a `Results reporter failed` error to the error output
 and goes on with the next reporter and with coverage. The error names
 the position of the reporter in the list of `results_reporters`. The
 first reporter is at position 1, and every reporter in the list counts.
 The returned report has the crash (see `types.report_reporter_crashes`),
 so `types.failed` is `True` for it. The reporters themselves get the
 report without the crashes. With `exit_on_failure`, the crash
 also ends the program with exit status 1.

 ## Example

 ### Run the suites and report the results <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/runner/minimal_test_runner.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/reporters/bdd
 import dream_test/reporters/progress
 import dream_test/runner
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Example\", [
     it(\"works\", fn() {
       1 + 1
       |> should
       |> be_equal(2)
       |> or_fail_with(\"math should work\")
     }),
   ])
 }

 pub fn main() {
   runner.new([tests()])
   |> runner.progress_reporter(progress.new())
   |> runner.results_reporters([bdd.new()])
   |> runner.exit_on_failure()
   |> runner.run()
 }
 ```

 ## Parameters

 - `builder`: the fully configured runner builder

 ## Returns

 A `types.RunReport`: the `TestResult` of each test, in deterministic
 order, and the teardown hooks that failed. Read it with
 `types.report_tests` and `types.report_hook_failures`, and check it
 with `types.failed`. With `exit_on_failure`, the BEAM stops with status 1
 when `types.failed(report)` is `True` (a run with no test, without
 `allow_no_tests`, is one), when a `reporter_types.Custom`
 reporter crashes, or when coverage fails (a total or a file below a
 minimum, or coverage that did not complete).").
run(Builder) ->
    Outermost = takes_command_line(erlang:element(5, Builder)),
    Checked = dream_test@internal@only:checked_paths(run_arguments(erlang:element(5, Builder), Outermost), all_test_names(erlang:element(2, Builder))),
    run_or_stop(Builder, Outermost, Checked).

