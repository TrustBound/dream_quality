-module(dream_test@sandbox).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([run_catching/2, format_exit_reason/1, kill_and_wait/1, run_isolated/3, default_config/0, with_crash_reports/1, run_in_setup_process/4, check_setup_process/1, stop_setup_process/1]).
-export_type([sandbox_config/0, sandbox_result/1, worker_message/1, setup_process/2, setup_process_result/2, setup_process_request/2, start_event/2, finish_event/1, watch/0]).
-moduledoc(~" Process isolation for test execution (sandboxing).

 This module provides the core mechanism for running a function in an
 isolated BEAM process with timeout support. It is used internally by the
 runner and is also useful directly in tests that need strong crash/timeout
 boundaries.

 ## What problem does this solve?

 Sometimes you want to run code that might:

 - `panic`
 - hang (never return)
 - take “too long” and should be timed out

 `run_isolated` runs the function in a separate BEAM process, so the caller
 stays healthy even if the function crashes.

 `run_in_setup_process` runs functions one after another in a setup process that
 stays alive between them, so a resource that one function starts lives
 for the next one. The runner uses one setup process for the setup and teardown hooks of
 each group, each suite and the whole run.

 ## Selective crash reports

 When a test process crashes (e.g. `panic as \"boom\"`), Erlang can print a
 crash report (`=CRASH REPORT==== ...`). This is useful when debugging, but
 noisy during normal runs.

 `SandboxConfig.show_crash_reports` lets you choose:

 - `False` (default): suppress crash reports and return `SandboxCrashed(...)`
 - `True`: allow crash reports to print, and still return `SandboxCrashed(...)`

 ## Example

 ### Run functions in an isolated process <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/run_isolated.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox.{
   SandboxCompleted, SandboxConfig, SandboxCrashed, SandboxTimedOut,
 }
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}

 fn double(number: Int) -> Int {
   number * 2
 }

 fn loop_forever(_input: Nil) -> Nil {
   loop_forever(Nil)
 }

 fn crash(message: String) -> Int {
   panic as message
 }

 pub fn tests() -> TestSuite {
   describe(\"Sandboxing\", [
     it(\"run_isolated returns SandboxCompleted(value) on success\", fn() {
       let config = SandboxConfig(timeout_ms: 100, show_crash_reports: False)
       let result = sandbox.run_isolated(config, double, 61)

       result
       |> should
       |> be_equal(SandboxCompleted(122))
       |> or_fail_with(\"expected SandboxCompleted(122)\")
     }),

     it(
       \"run_isolated returns SandboxTimedOut when the function is too slow\",
       fn() {
         let config = SandboxConfig(timeout_ms: 10, show_crash_reports: False)
         let result = sandbox.run_isolated(config, loop_forever, Nil)

         result
         |> should
         |> be_equal(SandboxTimedOut)
         |> or_fail_with(\"expected SandboxTimedOut\")
       },
     ),

     it(\"run_isolated returns SandboxCrashed when the function panics\", fn() {
       let config = SandboxConfig(timeout_ms: 100, show_crash_reports: False)
       let result = sandbox.run_isolated(config, crash, \"boom\")

       let did_crash = case result {
         SandboxCrashed(_) -> True
         _ -> False
       }

       did_crash
       |> should
       |> be_equal(True)
       |> or_fail_with(\"expected SandboxCrashed(...)\")
     }),
   ])
 }
 ```").

-type sandbox_config() :: {sandbox_config, integer(), boolean()}.

-type sandbox_result(HKK) :: {sandbox_completed, HKK} | sandbox_timed_out | {sandbox_crashed, binary()}.

-type worker_message(HKL) :: {test_completed, HKL} | {worker_down, binary()}.

-opaque setup_process(HKM, HKN) :: {setup_process, gleam@erlang@process:pid_(), gleam@erlang@process:monitor(), gleam@erlang@process:subject(setup_process_request(HKM, HKN))}.

-type setup_process_result(HKO, HKP) :: {setup_process_returned, setup_process(HKO, HKP), HKP} | {setup_process_caught, setup_process(HKO, HKP), binary()} | setup_process_timed_out | {setup_process_exited, binary()} | {setup_process_lost, binary()}.

-type setup_process_request(HKQ, HKR) :: {run_request, fun((HKQ) -> HKR), HKQ, gleam@erlang@process:subject(gleam@erlang@process:subject(setup_process_request(HKQ, HKR))), gleam@erlang@process:subject({ok, HKR} | {error, binary()})} | stop_request.

-type start_event(HKS, HKT) :: {function_started, gleam@erlang@process:subject(setup_process_request(HKS, HKT))} | {stopped_before_start, binary()}.

-type finish_event(HKU) :: {function_finished, {ok, HKU} | {error, binary()}} | {stopped_during_function, binary()}.

-type watch() :: {watch, gleam@erlang@process:pid_(), gleam@erlang@process:monitor(), gleam@erlang@process:monitor()}.

-spec run_catching(fun((HKV) -> HKW), HKV) -> {ok, HKW} | {error, binary()}.
-doc(~" Run a function with its input in the calling process, and turn a crash
 into an `Error`.

 Use this function for code that must run in the calling process, for
 example a hook that starts a resource which must live as long as the
 caller. A process that the function links to, and an ETS table that it
 makes, stay alive after the function returns.

 No new process starts, so no timeout applies: a function that never
 returns blocks the caller. A crash (`panic`, `erlang:error`, `throw` or
 `exit` in the calling process) becomes `Error` with the class and the
 reason. An exit signal that another process sends is not caught.

 ## Example

 ### Catch a crash in the calling process <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/run_catching.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}

 fn double(number: Int) -> Int {
   number * 2
 }

 pub fn tests() -> TestSuite {
   describe(\"run_catching\", [
     it(\"returns the value of a function that returns\", fn() {
       sandbox.run_catching(double, 61)
       |> should
       |> be_equal(Ok(122))
       |> or_fail_with(\"expected Ok(122)\")
     }),
   ])
 }
 ```

 ## Parameters

 - `run`: the function to run in the calling process
 - `input`: the argument that `run` gets

 ## Returns

 `Ok(value)` when `run` returns, or `Error(\"class:reason\")` when it
 crashes, for example `Error(\"error:boom\")`.").
run_catching(Run, Input) ->
    sandbox_ffi:run_catching(Run, Input).

-spec abnormal_reason_text(gleam@dynamic:dynamic_()) -> binary().
abnormal_reason_text(Reason) ->
    case Reason =:= gleam_erlang_ffi:identity(erlang:binary_to_atom(~"noproc")) of
        true ->
            ~"the process had already stopped";

        false ->
            gleam@string:inspect(Reason)
    end.

-spec format_exit_reason(gleam@erlang@process:exit_reason()) -> binary().
-doc(~" Render a process exit reason as text, the same way dream_test does.

 `run_isolated` puts this text in `SandboxCrashed` when a worker exits
 before it sends a result, and the parallel executor puts it in the
 failure message of a test whose worker stops. Use it in a custom runner,
 or with your own process monitors, to show a crash reason in the same
 form as dream_test.

 - `Normal` gives `\"normal\"`.
 - `Killed` gives `\"killed\"`.
 - `Abnormal(noproc)`, the reason that a monitor gives for a process that
   had already stopped when the monitor was made, gives
   `\"the process had already stopped\"`.
 - Any other `Abnormal(reason)` gives `string.inspect(reason)`.

 ## Example

 ### Format an abnormal exit reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/format_exit_reason.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}
 import gleam/dynamic
 import gleam/erlang/process

 pub fn tests() -> TestSuite {
   describe(\"Exit reasons\", [
     it(\"format_exit_reason shows an abnormal reason as Gleam text\", fn() {
       process.Abnormal(dynamic.string(\"boom\"))
       |> sandbox.format_exit_reason
       |> should
       |> be_equal(\"\\\"boom\\\"\")
       |> or_fail_with(\"expected the quoted reason\")
     }),
   ])
 }
 ```

 ## Parameters

 - `reason`: the exit reason from a `process.Down` message or an exit
   signal

 ## Returns

 The exit reason as text.").
format_exit_reason(Reason) ->
    case Reason of
        normal ->
            ~"normal";

        killed ->
            ~"killed";

        {abnormal, Dynamic_reason} ->
            abnormal_reason_text(Dynamic_reason)
    end.

-spec format_down_reason(gleam@erlang@process:down()) -> binary().
format_down_reason(Down) ->
    format_exit_reason(erlang:element(4, Down)).

-spec kill_and_wait(gleam@erlang@process:pid_()) -> nil.
-doc(~" Kill a process and wait until it has exited.

 `process.kill` only sends the kill signal. `kill_and_wait` returns when
 the process is gone: its ETS tables are deleted, its registered name is
 free, and the processes that link to it got the exit signal. Use it
 before code that needs what the killed process held, for example a
 teardown hook that makes a table with the same name.

 A process that has exited already is not an error.

 ## Example

 ### Kill a process and wait until it is gone <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/kill_and_wait.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}
 import gleam/erlang/process

 pub fn tests() -> TestSuite {
   describe(\"kill_and_wait\", [
     it(\"returns when the process is gone\", fn() {
       let pid = process.spawn_unlinked(process.sleep_forever)
       sandbox.kill_and_wait(pid)

       process.is_alive(pid)
       |> should
       |> be_equal(False)
       |> or_fail_with(\"expected the process to be gone\")
     }),
   ])
 }
 ```

 ## Parameters

 - `pid`: the process to kill

 ## Returns

 `Nil`, after the process has exited.").
kill_and_wait(Pid) ->
    Pid_monitor = gleam@erlang@process:monitor(Pid),
    gleam@erlang@process:kill(Pid),
    _ = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = gleam@erlang@process:select_specific_monitor(_pipe, Pid_monitor, fun format_down_reason/1),
        gleam_erlang_ffi:select(_pipe@1)
    end,
    nil.

-spec handle_timeout(gleam@erlang@process:pid_(), gleam@erlang@process:subject(worker_message(HME))) -> sandbox_result(HME).
-doc(~" Handle timeout by killing the worker, waiting until it has exited, and
 returning timeout result.

 The worker can send its result after the time-out and before the kill.
 That result is late, and the caller does not use it. It is removed from
 the caller's mailbox, so it does not stay there for good. The worker has
 exited when `kill_and_wait` returns, and a message from a process
 arrives before its exit, so a receive with no wait finds a late result.
 No test shows this: a result that arrives in the short time between the
 time-out and the kill depends on timing.").
handle_timeout(Worker_pid, Result_subject) ->
    kill_and_wait(Worker_pid),
    _ = gleam@erlang@process:'receive'(Result_subject, 0),
    sandbox_timed_out.

-spec handle_worker_message(worker_message(HMB)) -> sandbox_result(HMB).
-doc(~" Handle a message from the worker or monitor.").
handle_worker_message(Message) ->
    case Message of
        {test_completed, Result} ->
            {sandbox_completed, Result};

        {worker_down, Reason} ->
            {sandbox_crashed, Reason}
    end.

-spec wait_for_result(sandbox_config(), gleam@erlang@process:selector(worker_message(HLV)), gleam@erlang@process:subject(worker_message(HLV)), gleam@erlang@process:pid_(), gleam@erlang@process:monitor()) -> sandbox_result(HLV).
-doc(~" Wait for the worker to complete or timeout.").
wait_for_result(Config, Selector, Result_subject, Worker_pid, Worker_monitor) ->
    Result = case gleam_erlang_ffi:select(Selector, erlang:element(2, Config)) of
        {ok, Message} ->
            handle_worker_message(Message);

        {error, nil} ->
            handle_timeout(Worker_pid, Result_subject)
    end,
    gleam@erlang@process:demonitor_process(Worker_monitor),
    Result.

-spec map_down_to_message(gleam@erlang@process:down()) -> worker_message(any()).
-doc(~" Map a process down event to a WorkerMessage.").
map_down_to_message(Down) ->
    Reason = format_exit_reason(erlang:element(4, Down)),
    {worker_down, Reason}.

-spec build_result_selector(gleam@erlang@process:subject(worker_message(HLO)), gleam@erlang@process:monitor()) -> gleam@erlang@process:selector(worker_message(HLO)).
-doc(~" Build a selector that waits for either test completion or process down.

 Only the down message of this worker's monitor is selected, so down
 messages of other monitors of the calling process stay in its mailbox.
 The worker sends its result before it exits, so the result comes before
 the down message of a normal exit. The down message is needed in both
 modes: an exit signal (for example from a linked process that crashed)
 stops the worker before it can send anything.").
build_result_selector(Result_subject, Worker_monitor) ->
    _pipe = gleam_erlang_ffi:new_selector(),
    _pipe@1 = gleam@erlang@process:select(_pipe, Result_subject),
    gleam@erlang@process:select_specific_monitor(_pipe@1, Worker_monitor, fun map_down_to_message/1).

-spec caught_message({ok, HLK} | {error, binary()}) -> worker_message(HLK).
-doc(~" The worker message for the result of a caught run.").
caught_message(Result) ->
    case Result of
        {ok, Value} ->
            {test_completed, Value};

        {error, Reason} ->
            {worker_down, Reason}
    end.

-spec run_worker(gleam@erlang@process:subject(worker_message(HLG)), fun((HLJ) -> HLG), HLJ, boolean()) -> nil.
-doc(~" The body of the worker process: run the function and send its result.
 With crash reports off, a crash is caught and sent as `WorkerDown`.").
run_worker(Result_subject, Run, Input, Show_crash_reports) ->
    case Show_crash_reports of
        true ->
            gleam@erlang@process:send(Result_subject, {test_completed, Run(Input)});

        false ->
            gleam@erlang@process:send(Result_subject, caught_message(sandbox_ffi:run_catching(Run, Input)))
    end.

-spec spawn_worker(gleam@erlang@process:subject(worker_message(HLC)), fun((HLF) -> HLC), HLF, boolean()) -> gleam@erlang@process:pid_().
-doc(~" Spawn a worker process that runs the function and sends the result.").
spawn_worker(Result_subject, Run, Input, Show_crash_reports) ->
    proc_lib:spawn(fun() ->
        run_worker(Result_subject, Run, Input, Show_crash_reports)
    end).

-spec run_isolated(sandbox_config(), fun((HKZ) -> HLA), HKZ) -> sandbox_result(HLA).
-doc(~" Run a function with its input in an isolated process with timeout.

 The function runs in a separate BEAM process that is monitored, and gets
 `input` as its argument. Give the data that the function needs as
 `input`, so the function can be a named function.
 If the process completes normally, its result is returned.
 If the process crashes or times out, an appropriate SandboxResult is returned.

 ## Example

 ### Run a function in an isolated process <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/run_isolated.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox.{
   SandboxCompleted, SandboxConfig, SandboxCrashed, SandboxTimedOut,
 }
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}

 fn double(number: Int) -> Int {
   number * 2
 }

 fn loop_forever(_input: Nil) -> Nil {
   loop_forever(Nil)
 }

 fn crash(message: String) -> Int {
   panic as message
 }

 pub fn tests() -> TestSuite {
   describe(\"Sandboxing\", [
     it(\"run_isolated returns SandboxCompleted(value) on success\", fn() {
       let config = SandboxConfig(timeout_ms: 100, show_crash_reports: False)
       let result = sandbox.run_isolated(config, double, 61)

       result
       |> should
       |> be_equal(SandboxCompleted(122))
       |> or_fail_with(\"expected SandboxCompleted(122)\")
     }),

     it(
       \"run_isolated returns SandboxTimedOut when the function is too slow\",
       fn() {
         let config = SandboxConfig(timeout_ms: 10, show_crash_reports: False)
         let result = sandbox.run_isolated(config, loop_forever, Nil)

         result
         |> should
         |> be_equal(SandboxTimedOut)
         |> or_fail_with(\"expected SandboxTimedOut\")
       },
     ),

     it(\"run_isolated returns SandboxCrashed when the function panics\", fn() {
       let config = SandboxConfig(timeout_ms: 100, show_crash_reports: False)
       let result = sandbox.run_isolated(config, crash, \"boom\")

       let did_crash = case result {
         SandboxCrashed(_) -> True
         _ -> False
       }

       did_crash
       |> should
       |> be_equal(True)
       |> or_fail_with(\"expected SandboxCrashed(...)\")
     }),
   ])
 }
 ```

 ## Parameters

 - `config`: sandbox configuration (timeout + crash report behavior)
 - `run`: function to run in an isolated process
 - `input`: the argument that `run` gets

 ## Returns

 A `SandboxResult(a)` describing completion, timeout, or crash.").
run_isolated(Config, Run, Input) ->
    Result_subject = gleam@erlang@process:new_subject(),
    Worker_pid = spawn_worker(Result_subject, Run, Input, erlang:element(3, Config)),
    Worker_monitor = gleam@erlang@process:monitor(Worker_pid),
    Selector = build_result_selector(Result_subject, Worker_monitor),
    wait_for_result(Config, Selector, Result_subject, Worker_pid, Worker_monitor).

-spec default_config() -> sandbox_config().
-doc(~" Default configuration with a 5 second timeout.

 Uses `show_crash_reports: False`.

 ## Returns

 A `SandboxConfig` suitable for most tests.

 ## Parameters

 None.

 ## Example

 ### Use the default sandbox settings <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/default_config.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/sandbox.{type SandboxConfig}

 pub fn config_for_most_tests() -> SandboxConfig {
   sandbox.default_config()
 }
 ```").
default_config() ->
    {sandbox_config, 5000, false}.

-spec with_crash_reports(sandbox_config()) -> sandbox_config().
-doc(~" Convenience helper for enabling crash reports in the sandbox.

 This is useful when debugging failures locally.

 ## Example

 ### Turn on crash reports <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/with_crash_reports.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/sandbox.{type SandboxConfig}

 pub fn debugging_config() -> SandboxConfig {
   sandbox.default_config() |> sandbox.with_crash_reports()
 }
 ```

 ## Parameters

 - `config`: an existing `SandboxConfig`

 ## Returns

 A new `SandboxConfig` with `show_crash_reports: True`.").
with_crash_reports(Config) ->
    {sandbox_config, erlang:element(2, Config), true}.

-spec forget_setup_process(watch()) -> nil.
-doc(~" Remove both monitors of a call to a setup process that is gone, with their
 down messages.").
forget_setup_process(Watch) ->
    gleam@erlang@process:demonitor_process(erlang:element(3, Watch)),
    gleam@erlang@process:demonitor_process(erlang:element(4, Watch)).

-spec time_out_setup_process(watch()) -> setup_process_result(any(), any()).
-doc(~" Kill a setup process that did not answer in time, and wait until it has
 exited, so that what it held is free before the caller goes on.").
time_out_setup_process(Watch) ->
    kill_and_wait(erlang:element(2, Watch)),
    forget_setup_process(Watch),
    setup_process_timed_out.

-spec finished(setup_process(HNC, HND), {ok, HND} | {error, binary()}) -> setup_process_result(HNC, HND).
-doc(~" The result of a function that returned or crashed in a setup process that is
 still alive.").
finished(Setup_process, Result) ->
    case Result of
        {ok, Value} ->
            {setup_process_returned, Setup_process, Value};

        {error, Reason} ->
            {setup_process_caught, Setup_process, Reason}
    end.

-spec end_call(watch()) -> nil.
-doc(~" Remove the monitor of a call to a setup process that is still alive.").
end_call(Watch) ->
    gleam@erlang@process:demonitor_process(erlang:element(4, Watch)).

-spec stopped_during_function(gleam@erlang@process:down()) -> finish_event(any()).
stopped_during_function(Down) ->
    {stopped_during_function, format_exit_reason(erlang:element(4, Down))}.

-spec select_watch(gleam@erlang@process:selector(HMP), watch(), fun((gleam@erlang@process:down()) -> HMP)) -> gleam@erlang@process:selector(HMP).
-doc(~" Select the down message of both monitors of a call.").
select_watch(Selector, Watch, Mapping) ->
    _pipe = Selector,
    _pipe@1 = gleam@erlang@process:select_specific_monitor(_pipe, erlang:element(3, Watch), Mapping),
    gleam@erlang@process:select_specific_monitor(_pipe@1, erlang:element(4, Watch), Mapping).

-spec wait_for_function(watch(), gleam@erlang@process:subject(setup_process_request(HMS, HMT)), gleam@erlang@process:subject({ok, HMT} | {error, binary()}), integer()) -> setup_process_result(HMS, HMT).
-doc(~" Wait for the function that the setup process started, until `timeout_ms`.").
wait_for_function(Watch, Requests, Reply, Timeout_ms) ->
    Selector = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = gleam@erlang@process:select_map(_pipe, Reply, fun(_value) ->
            {function_finished, _value}
        end),
        select_watch(_pipe@1, Watch, fun stopped_during_function/1)
    end,
    case gleam_erlang_ffi:select(Selector, Timeout_ms) of
        {ok, {function_finished, Result}} ->
            end_call(Watch),
            finished({setup_process, erlang:element(2, Watch), erlang:element(3, Watch), Requests}, Result);

        {ok, {stopped_during_function, Reason}} ->
            forget_setup_process(Watch),
            {setup_process_exited, Reason};

        {error, nil} ->
            time_out_setup_process(Watch)
    end.

-spec stopped_before_start(gleam@erlang@process:down()) -> start_event(any(), any()).
stopped_before_start(Down) ->
    {stopped_before_start, format_exit_reason(erlang:element(4, Down))}.

-spec serve_setup_process(gleam@erlang@process:subject(setup_process_request(HOF, HOG)), setup_process_request(HOF, HOG)) -> nil.
-doc(~" Run each request in the setup process until a `StopRequest`. A crash of
 a function is caught, so the setup process stays alive. On a
 `StopRequest` the setup process exits with reason `shutdown`, so a
 process that links to it stops with it, also when it does not trap
 exits. A normal exit would not stop it.").
serve_setup_process(Requests, Request) ->
    case Request of
        {run_request, Run, Input, Started, Reply} ->
            gleam@erlang@process:send(Started, Requests),
            gleam@erlang@process:send(Reply, sandbox_ffi:run_catching(Run, Input)),
            serve_setup_process(Requests, gleam_erlang_ffi:'receive'(Requests));

        stop_request ->
            erlang:exit(erlang:binary_to_atom(~"shutdown"))
    end.

-spec start_setup_process(setup_process_request(any(), any())) -> nil.
-doc(~" The body of a setup process: make the subject for later requests, then
 serve the first request.").
start_setup_process(First) ->
    serve_setup_process(gleam@erlang@process:new_subject(), First).

-spec send_setup_process_request(gleam@option:option(setup_process(HNO, HNP)), setup_process_request(HNO, HNP)) -> watch().
-doc(~" Give the request to the setup process, or start a new setup process with it. Gives the
 monitors of the call.").
send_setup_process_request(Setup_process, Request) ->
    case Setup_process of
        {some, {setup_process, Pid, Setup_process_monitor, Requests}} ->
            Call_monitor = gleam@erlang@process:monitor(Pid),
            gleam@erlang@process:send(Requests, Request),
            {watch, Pid, Setup_process_monitor, Call_monitor};

        none ->
            Pid@1 = proc_lib:spawn(fun() ->
                start_setup_process(Request)
            end),
            {watch, Pid@1, gleam@erlang@process:monitor(Pid@1), gleam@erlang@process:monitor(Pid@1)}
    end.

-spec run_in_setup_process(gleam@option:option(setup_process(HMI, HMJ)), integer(), fun((HMI) -> HMJ), HMI) -> setup_process_result(HMI, HMJ).
-doc(~" Run a function with its input in a setup process, and wait for it with
 a timeout.

 With `None`, a new setup process starts and runs the function. With
 `Some(setup_process)`, that setup process runs the function, so the function sees what
 earlier functions started there. The caller monitors the setup process, so a
 crash of the setup process never stops the caller.

 ## Example

 ### Run a function in a new setup process <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/run_in_setup_process.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox.{SetupProcessReturned}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}
 import gleam/option.{None}

 fn double(number: Int) -> Int {
   number * 2
 }

 fn value(result: sandbox.SetupProcessResult(Int, Int)) -> Result(Int, Nil) {
   case result {
     SetupProcessReturned(setup_process: setup_process, value: value) -> {
       sandbox.stop_setup_process(setup_process)
       Ok(value)
     }
     _ -> Error(Nil)
   }
 }

 pub fn tests() -> TestSuite {
   describe(\"Setup processes\", [
     it(\"run_in_setup_process returns the value of the function\", fn() {
       sandbox.run_in_setup_process(None, 100, double, 21)
       |> value
       |> should
       |> be_equal(Ok(42))
       |> or_fail_with(\"expected Ok(42)\")
     }),
   ])
 }
 ```

 ## Parameters

 - `setup_process`: the setup process that runs the function, or `None` for a new setup process
 - `timeout_ms`: how long to wait before the setup process is killed
 - `run`: the function to run in the setup process
 - `input`: the argument that `run` gets

 ## Returns

 An `SetupProcessResult`: the value or caught crash with the setup process that is still
 alive, or the timeout or exit of the setup process.").
run_in_setup_process(Setup_process, Timeout_ms, Run, Input) ->
    Started = gleam@erlang@process:new_subject(),
    Reply = gleam@erlang@process:new_subject(),
    Request = {run_request, Run, Input, Started, Reply},
    Watch = send_setup_process_request(Setup_process, Request),
    Selector = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = gleam@erlang@process:select_map(_pipe, Started, fun(_value) ->
            {function_started, _value}
        end),
        select_watch(_pipe@1, Watch, fun stopped_before_start/1)
    end,
    case gleam_erlang_ffi:select(Selector, Timeout_ms) of
        {ok, {function_started, Requests}} ->
            wait_for_function(Watch, Requests, Reply, Timeout_ms);

        {ok, {stopped_before_start, Reason}} ->
            forget_setup_process(Watch),
            {setup_process_lost, Reason};

        {error, nil} ->
            time_out_setup_process(Watch)
    end.

-spec wait_for_exit(setup_process(any(), any())) -> binary().
-doc(~" Wait until a setup process has exited, and give its exit reason as text.").
wait_for_exit(Setup_process) ->
    Watch = {watch, erlang:element(2, Setup_process), erlang:element(3, Setup_process), gleam@erlang@process:monitor(erlang:element(2, Setup_process))},
    Reason = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = select_watch(_pipe, Watch, fun format_down_reason/1),
        gleam_erlang_ffi:select(_pipe@1)
    end,
    forget_setup_process(Watch),
    Reason.

-spec check_setup_process(setup_process(HOM, HON)) -> {ok, setup_process(HOM, HON)} | {error, binary()}.
-doc(~" Check that a setup process is still alive before the caller gives it more
 work.

 A setup process can stop between two functions, for example when a process
 that links to it crashes while its tests run. Use this
 function before the teardown hooks run, to report that exit and to
 run the teardown in a new setup process.

 ## Example

 ### Check that a setup process is alive <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/check_setup_process.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox.{SetupProcessReturned}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}
 import gleam/option.{None}

 fn double(number: Int) -> Int {
   number * 2
 }

 fn is_alive(setup_process: sandbox.SetupProcess(Int, Int)) -> Bool {
   case sandbox.check_setup_process(setup_process) {
     Ok(_setup_process) -> True
     Error(_reason) -> False
   }
 }

 fn still_alive(result: sandbox.SetupProcessResult(Int, Int)) -> Bool {
   case result {
     SetupProcessReturned(setup_process: setup_process, value: _) -> {
       let alive = is_alive(setup_process)
       sandbox.stop_setup_process(setup_process)
       alive
     }
     _ -> False
   }
 }

 pub fn tests() -> TestSuite {
   describe(\"Setup processes\", [
     it(\"check_setup_process gives back a setup process that is alive\", fn() {
       sandbox.run_in_setup_process(None, 100, double, 21)
       |> still_alive
       |> should
       |> be_equal(True)
       |> or_fail_with(\"expected the setup process to be alive\")
     }),
   ])
 }
 ```

 ## Parameters

 - `setup_process`: a setup process from `run_in_setup_process`

 ## Returns

 `Ok(setup_process)` when the setup process is alive, or `Error(reason)` with the exit
 reason as text when it stopped. The reason is
 `\"the process had already stopped\"` when the exit
 was told before or the caller is not the process that started the
 setup process (see `SetupProcess`). After `Error`, `run_in_setup_process` with the setup process gives
 `SetupProcessLost`, and `stop_setup_process` returns at once.").
check_setup_process(Setup_process) ->
    case erlang:is_process_alive(erlang:element(2, Setup_process)) of
        true ->
            {ok, Setup_process};

        false ->
            {error, wait_for_exit(Setup_process)}
    end.

-spec stop_setup_process(setup_process(any(), any())) -> nil.
-doc(~" Stop a setup process and wait until it has exited.

 The setup process exits with reason `shutdown`. An ETS table that it made
 is deleted, and a process that links to it, such as an actor or a
 supervisor, gets the exit signal and stops. When `stop_setup_process` returns,
 the setup process has exited, so a later setup can make a table with the same
 name. A setup process that stopped already is not an error, and any process can
 stop a setup process.

 ## Example

 ### Stop a setup process <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/sandbox/stop_setup_process.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/sandbox.{SetupProcessReturned}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit.{describe, it}
 import gleam/option.{None}

 fn double(number: Int) -> Int {
   number * 2
 }

 fn stop(result: sandbox.SetupProcessResult(Int, Int)) -> Bool {
   case result {
     SetupProcessReturned(setup_process: setup_process, value: _) -> {
       sandbox.stop_setup_process(setup_process)
       True
     }
     _ -> False
   }
 }

 pub fn tests() -> TestSuite {
   describe(\"Setup processes\", [
     it(\"stop_setup_process stops a setup process\", fn() {
       sandbox.run_in_setup_process(None, 100, double, 21)
       |> stop
       |> should
       |> be_equal(True)
       |> or_fail_with(\"expected the setup process to stop\")
     }),
   ])
 }
 ```

 ## Parameters

 - `setup_process`: a setup process from `run_in_setup_process`

 ## Returns

 `Nil`, after the setup process has exited.").
stop_setup_process(Setup_process) ->
    gleam@erlang@process:send(erlang:element(4, Setup_process), stop_request),
    _ = wait_for_exit(Setup_process),
    nil.

