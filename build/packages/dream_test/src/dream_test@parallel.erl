-module(dream_test@parallel).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([default_config/0, run_tree_parallel/2, run_tree/1, run_tree_parallel_with_reporter/1]).
-export_type([parallel_config/0, run_tree_parallel_with_reporter_config/1, run_tree_config/1, outer_setup/0, run_tree_parallel_with_reporter_result/0, execute_node_config/1, collected/0, test_outcome/0, progress_output/0, indexed_result/0, test_case/1, test_step/1, test_state/1, test_job/1, running_worker/1, killed_step/1, ended_step/1, worker_message/1, step_end/0, group_run/1, loop_state/1, group_hook_call/1, scope_setup_process/1, scope_hooks/0, setup_processes/1, stop/0, stopped_setup/1, stop_place/1, found/2, group_hooks/1, before_all_result/1, group_scope/0, after_all_step/1, runner_hook_call/0, hook_call/2, test_body/1]).
-moduledoc(~" Unified Tree/Node execution engine (parallel tests, sequential groups).

 This module executes a typed tree, a `types.Tree(context)`. A
 `dream_test/suite.TestSuite` keeps one or more such trees inside it, and the runner
 runs it with this module.

 NOTE: This module is intentionally event-agnostic; `runner` composes it
 with reporters for live output.

 Most users should not call this module directly—prefer `dream_test/runner`.
 This module is public so advanced users can embed the executor in other
 tooling (custom runners, IDE integrations, etc.).

 ## Example

 ### Run a tree and count the results <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/utils/parallel_direct.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{have_length, or_fail_with, should, succeed}
 import dream_test/parallel
 import dream_test/types
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Parallel executor\", [
     it(\"can run a tree and return a report of the results\", fn() {
       let tree =
         types.tree(\"Suite\", Nil, [
           it(\"a\", fn() { Ok(succeed()) }),
           it(\"b\", fn() { Ok(succeed()) }),
         ])

       parallel.run_tree_parallel(parallel.default_config(), tree)
       |> types.report_tests
       |> should
       |> have_length(2)
       |> or_fail_with(\"expected two results\")
     }),
   ])
 }
 ```").

-type parallel_config() :: {parallel_config, integer(), integer()}.

-type run_tree_parallel_with_reporter_config(HWO) :: {run_tree_parallel_with_reporter_config, parallel_config(), dream_test@types:tree(HWO), gleam@option:option(dream_test@reporters@progress:progress_reporter()), fun((binary()) -> nil), integer(), integer(), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(outer_setup())}.

-type run_tree_config(HWP) :: {run_tree_config, parallel_config(), list(binary()), binary(), list(binary()), list(dream_test@types:node_(HWP)), dream_test@types:suite_context(HWP), gleam@option:option(dream_test@reporters@progress:progress_reporter()), fun((binary()) -> nil), integer(), integer(), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(outer_setup())}.

-type outer_setup() :: {setup_running, dream_test@types:setup_hook(), list(binary()), fun(() -> {ok, nil} | {error, binary()})} | {setup_stopped, dream_test@types:setup_hook(), list(binary()), binary(), list(list(binary()))}.

-type run_tree_parallel_with_reporter_result() :: {run_tree_parallel_with_reporter_result, list(dream_test@types:test_result()), list(dream_test@types:hook_failure()), integer(), gleam@option:option(dream_test@reporters@progress:progress_reporter()), list(outer_setup())}.

-type execute_node_config(HWQ) :: {execute_node_config, parallel_config(), list(binary()), list(binary()), HWQ, list(dream_test@types:callback(HWQ, {ok, HWQ} | {error, binary()})), list(dream_test@types:callback(HWQ, {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), dream_test@types:node_(HWQ), gleam@option:option(progress_output()), integer(), integer(), collected(), setup_processes(HWQ)}.

-type collected() :: {collected, list(dream_test@types:test_result()), list(dream_test@types:hook_failure())}.

-type test_outcome() :: {test_outcome, dream_test@types:test_result(), list(dream_test@types:hook_failure())}.

-type progress_output() :: {progress_output, dream_test@reporters@progress:progress_reporter(), fun((binary()) -> nil)}.

-type indexed_result() :: {indexed_result, integer(), test_outcome()}.

-type test_case(HWR) :: {test_case, binary(), list(binary()), dream_test@types:test_kind(), dream_test@types:callback(HWR, {ok, dream_test@types:assertion_result()} | {error, binary()}), gleam@option:option(integer()), gleam@option:option(binary())}.

-type test_step(HWS) :: {runner_before_each_step, fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})} | {before_each_step, dream_test@types:callback(HWS, {ok, HWS} | {error, binary()})} | body_step | {after_each_step, dream_test@types:callback(HWS, {ok, nil} | {error, binary()})} | {runner_after_each_step, fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})}.

-type test_state(HWT) :: {test_state, HWT, dream_test@types:status(), list(dream_test@types:assertion_failure()), list(dream_test@types:hook_failure()), integer()}.

-type test_job(HWU) :: {test_job, gleam@erlang@process:subject(worker_message(HWU)), integer(), list(binary()), dream_test@types:test_info(), test_case(HWU), test_step(HWU), list(test_step(HWU)), test_state(HWU), integer()}.

-type running_worker(HWV) :: {running_worker, test_job(HWV), gleam@erlang@process:pid_(), gleam@erlang@process:monitor(), test_step(HWV), list(test_step(HWV)), test_state(HWV), integer(), gleam@option:option(killed_step(HWV))}.

-type killed_step(HWW) :: {killed_step, test_step(HWW), list(test_step(HWW))}.

-type ended_step(HWX) :: {ended_step, test_step(HWX), test_state(HWX), list(test_step(HWX)), step_end()}.

-type worker_message(HWY) :: {step_started, gleam@erlang@process:pid_(), test_step(HWY), list(test_step(HWY)), test_state(HWY), integer()} | {worker_finished, gleam@erlang@process:pid_(), test_outcome()} | {worker_down, gleam@erlang@process:down()}.

-type step_end() :: step_timed_out | {step_exited, binary()}.

-type group_run(HWZ) :: {group_run, parallel_config(), gleam@erlang@process:subject(worker_message(HWZ)), list(binary()), list(binary()), HWZ, list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(dream_test@types:callback(HWZ, {ok, HWZ} | {error, binary()})), list(dream_test@types:callback(HWZ, {ok, nil} | {error, binary()})), gleam@option:option(progress_output()), integer(), integer()}.

-type loop_state(HXA) :: {loop_state, list({integer(), test_case(HXA)}), list(running_worker(HXA)), list(indexed_result()), list(test_outcome()), integer(), integer(), setup_processes(HXA)}.

-type group_hook_call(HXB) :: {start_call, fun(() -> {ok, HXB} | {error, binary()})} | {setup_call, dream_test@types:callback(HXB, {ok, HXB} | {error, binary()}), HXB} | {teardown_call, dream_test@types:callback(HXB, {ok, nil} | {error, binary()}), HXB}.

-type scope_setup_process(HXC) :: {setup_process_alive, list(binary()), dream_test@sandbox:setup_process(group_hook_call(HXC), {ok, HXC} | {error, binary()}), dream_test@types:setup_hook()} | {setup_process_gone, list(binary()), binary(), list(list(binary())), dream_test@types:setup_hook()}.

-type scope_hooks() :: {scope_hooks, dream_test@types:setup_hook(), dream_test@types:teardown_hook(), binary(), binary()}.

-type setup_processes(HXD) :: {setup_processes, list(outer_setup()), list(scope_setup_process(HXD))}.

-type stop() :: {stop, dream_test@types:setup_hook(), list(binary()), binary(), list(list(binary()))}.

-type stopped_setup(HXE) :: {stopped_setup, dream_test@types:assertion_failure(), setup_processes(HXE), stop_place(HXE)}.

-type stop_place(HXF) :: {outer_stop_place, found(outer_setup(), stop())} | {group_stop_place, found(scope_setup_process(HXF), stop())}.

-type found(HXG, HXH) :: {found, list(HXG), HXH, list(HXG)}.

-type group_hooks(HXI) :: {group_hooks, list(dream_test@types:callback(HXI, {ok, HXI} | {error, binary()})), list(dream_test@types:callback(HXI, {ok, HXI} | {error, binary()})), list(dream_test@types:callback(HXI, {ok, nil} | {error, binary()})), list(dream_test@types:callback(HXI, {ok, nil} | {error, binary()}))}.

-type before_all_result(HXJ) :: {before_all_ran, gleam@option:option(scope_setup_process(HXJ)), HXJ} | {before_all_failed, gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(HXJ), {ok, HXJ} | {error, binary()})), HXJ, dream_test@types:assertion_failure()}.

-type group_scope() :: {group_scope, list(binary()), scope_hooks()}.

-type after_all_step(HXK) :: {after_all_step, parallel_config(), group_scope(), HXK, dream_test@types:callback(HXK, {ok, nil} | {error, binary()}), list(dream_test@types:callback(HXK, {ok, nil} | {error, binary()}))}.

-type runner_hook_call() :: {runner_hook_call, fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()}), dream_test@types:test_info()}.

-type hook_call(HXL, HXM) :: {hook_call, dream_test@types:callback(HXL, HXM), HXL}.

-type test_body(HXN) :: {test_body, dream_test@types:callback(HXN, {ok, dream_test@types:assertion_result()} | {error, binary()}), HXN}.

-spec progress_output(gleam@option:option(dream_test@reporters@progress:progress_reporter()), fun((binary()) -> nil)) -> gleam@option:option(progress_output()).
-doc(~" The progress output of a run that has a progress reporter.").
progress_output(Progress_reporter, Write) ->
    case Progress_reporter of
        {some, Reporter} ->
            {some, {progress_output, Reporter, Write}};

        none ->
            none
    end.

-spec scope_hooks(dream_test@types:setup_hook()) -> scope_hooks().
-doc(~" The names for the scope whose setup is `setup`.").
scope_hooks(Setup) ->
    case Setup of
        context_setup_hook ->
            {scope_hooks, context_setup_hook, context_teardown_hook, ~"the context setup", ~"the context teardown"};

        before_all_hook ->
            {scope_hooks, before_all_hook, after_all_hook, ~"hook", ~"hook"};

        before_each_suite_hook ->
            {scope_hooks, before_all_hook, after_all_hook, ~"hook", ~"hook"};

        before_all_suites_hook ->
            {scope_hooks, before_all_hook, after_all_hook, ~"hook", ~"hook"}
    end.

-spec default_config() -> parallel_config().
-doc(~" Default executor configuration.

 Prefer configuring these values via `dream_test/runner` unless you are using
 the executor directly.

 ## Example

 ### Run a tree with the default config <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/utils/parallel_direct.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{have_length, or_fail_with, should, succeed}
 import dream_test/parallel
 import dream_test/types
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Parallel executor\", [
     it(\"can run a tree and return a report of the results\", fn() {
       let tree =
         types.tree(\"Suite\", Nil, [
           it(\"a\", fn() { Ok(succeed()) }),
           it(\"b\", fn() { Ok(succeed()) }),
         ])

       parallel.run_tree_parallel(parallel.default_config(), tree)
       |> types.report_tests
       |> should
       |> have_length(2)
       |> or_fail_with(\"expected two results\")
     }),
   ])
 }
 ```

 ## Parameters

 None.

 ## Returns

 A `ParallelConfig` with sensible defaults.").
default_config() ->
    {parallel_config, 4, 5000}.

-spec add_collected(collected(), collected()) -> collected().
-doc(~" Put `newer` in front of `older`. Both lists are newest first.").
add_collected(Newer, Older) ->
    {collected, lists:append(erlang:element(2, Newer), erlang:element(2, Older)), lists:append(erlang:element(3, Newer), erlang:element(3, Older))}.

-spec before_all_scope(list(binary())) -> group_scope().
-doc(~" The scope of a group with `before_all` and `after_all` hooks.").
before_all_scope(Groups) ->
    {group_scope, Groups, scope_hooks(before_all_hook)}.

-spec run_group_hook(group_hook_call(IDP)) -> {ok, IDP} | {error, binary()}.
-doc(~" Run a group hook in the setup process of the group. A teardown hook
 gives back the context that it got, so both kinds of hook have one
 result type.").
run_group_hook(Call) ->
    case Call of
        {start_call, Setup} ->
            Setup();

        {setup_call, Hook, Context} ->
            dream_test@types:call(Hook, Context);

        {teardown_call, Hook@1, Context@1} ->
            _pipe = dream_test@types:call(Hook@1, Context@1),
            gleam@result:replace(_pipe, Context@1)
    end.

-spec group_setup_stopped(group_scope(), binary(), list(list(binary()))) -> dream_test@types:hook_failure().
group_setup_stopped(Scope, Reason, Not_run) ->
    {setup_stopped, erlang:element(2, erlang:element(3, Scope)), erlang:element(2, Scope), Reason, Not_run}.

-spec scope_crash_message(binary(), list(binary()), binary()) -> binary().
-doc(~" `<text> crashed in <groups>: <reason>`, for example
 `the context setup crashed in Server: error:boom`.").
scope_crash_message(Text, Scope, Reason) ->
    <<<<<<<<Text/binary, " crashed in "/utf8>>/binary, (gleam@string:join(Scope, ~" > "))/binary>>/binary, ": "/utf8>>/binary, Reason/binary>>.

-spec add_hook_failure(group_scope(), binary(), list(dream_test@types:hook_failure())) -> list(dream_test@types:hook_failure()).
-doc(~" Put a failure of the teardown of a group scope in front of
 `failures_rev`.").
add_hook_failure(Scope, Message, Failures_rev) ->
    [{teardown_failed, erlang:element(3, erlang:element(3, Scope)), erlang:element(2, Scope), Message} | Failures_rev].

-spec scope_timeout_message(binary(), list(binary())) -> binary().
-doc(~" `<text> timed out in <groups>`.").
scope_timeout_message(Text, Scope) ->
    <<<<Text/binary, " timed out in "/utf8>>/binary, (gleam@string:join(Scope, ~" > "))/binary>>.

-spec after_all_result(after_all_step(IGD), dream_test@sandbox:setup_process_result(group_hook_call(IGD), {ok, IGD} | {error, binary()}), list(dream_test@types:hook_failure())) -> {gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(IGD), {ok, IGD} | {error, binary()})), list(dream_test@types:hook_failure())}.
-doc(~" Record the result of an `after_all` hook and run the hooks after it.
 A setup process that stopped before the hook started means that the setup
 stopped: the hook runs again in a new setup process, so it never stays not run.").
after_all_result(Step, Setup_process_result, Failures_rev) ->
    {after_all_step, Config, Scope, Context, Hook, Rest} = Step,
    case Setup_process_result of
        {setup_process_returned, Setup_process, {ok, _}} ->
            run_after_all_chain(Config, Scope, {some, Setup_process}, Context, Rest, Failures_rev);

        {setup_process_returned, Setup_process@1, {error, Message}} ->
            run_after_all_chain(Config, Scope, {some, Setup_process@1}, Context, Rest, add_hook_failure(Scope, Message, Failures_rev));

        {setup_process_caught, Setup_process@2, Reason} ->
            run_after_all_chain(Config, Scope, {some, Setup_process@2}, Context, Rest, add_hook_failure(Scope, scope_crash_message(erlang:element(5, erlang:element(3, Scope)), erlang:element(2, Scope), Reason), Failures_rev));

        setup_process_timed_out ->
            run_after_all_chain(Config, Scope, none, Context, Rest, add_hook_failure(Scope, scope_timeout_message(erlang:element(5, erlang:element(3, Scope)), erlang:element(2, Scope)), Failures_rev));

        {setup_process_exited, Reason@1} ->
            run_after_all_chain(Config, Scope, none, Context, Rest, add_hook_failure(Scope, scope_crash_message(erlang:element(5, erlang:element(3, Scope)), erlang:element(2, Scope), Reason@1), Failures_rev));

        {setup_process_lost, Reason@2} ->
            run_after_all_chain(Config, Scope, none, Context, [Hook | Rest], [group_setup_stopped(Scope, Reason@2, []) | Failures_rev])
    end.

-spec run_after_all_chain(parallel_config(), group_scope(), gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(IFR), {ok, IFR} | {error, binary()})), IFR, list(dream_test@types:callback(IFR, {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())) -> {gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(IFR), {ok, IFR} | {error, binary()})), list(dream_test@types:hook_failure())}.
-doc(~" Run every `after_all` hook of a group, also after one fails, and give
 the failures newest first, in front of `failures_rev`. Each hook gets
 the default timeout. After a timeout or an exit of the setup process, the next
 hook runs in a new setup process.").
run_after_all_chain(Config, Scope, Setup_process, Context, Hooks, Failures_rev) ->
    case Hooks of
        [] ->
            {Setup_process, Failures_rev};

        [Hook | Rest] ->
            after_all_result({after_all_step, Config, Scope, Context, Hook, Rest}, dream_test@sandbox:run_in_setup_process(Setup_process, erlang:element(3, Config), fun run_group_hook/1, {teardown_call, Hook, Context}), Failures_rev)
    end.

-spec run_after_all_hooks(parallel_config(), group_scope(), gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(IFA), {ok, IFA} | {error, binary()})), IFA, list(dream_test@types:callback(IFA, {ok, nil} | {error, binary()})), list(dream_test@types:hook_failure())) -> list(dream_test@types:hook_failure()).
-doc(~" Run the `after_all` hooks, then stop the last setup process.").
run_after_all_hooks(Config, Scope, Setup_process, Context, Hooks, Failures_rev) ->
    {Last_setup_process, Next_failures_rev} = run_after_all_chain(Config, Scope, Setup_process, Context, Hooks, Failures_rev),
    _ = gleam@option:map(Last_setup_process, fun dream_test@sandbox:stop_setup_process/1),
    Next_failures_rev.

-spec stop_checked_setup_process(group_scope(), {ok, dream_test@sandbox:setup_process(group_hook_call(IFK), {ok, IFK} | {error, binary()})} | {error, binary()}) -> list(dream_test@types:hook_failure()).
-doc(~" Stop the setup process of a scope with no `after_all` hook, or report that it
 stopped already.").
stop_checked_setup_process(Scope, Checked) ->
    case Checked of
        {ok, Setup_process} ->
            dream_test@sandbox:stop_setup_process(Setup_process),
            [];

        {error, Reason} ->
            [group_setup_stopped(Scope, Reason, [])]
    end.

-spec finish_group_scope(parallel_config(), group_scope(), gleam@option:option(scope_setup_process(IEQ)), IEQ, list(dream_test@types:callback(IEQ, {ok, nil} | {error, binary()}))) -> list(dream_test@types:hook_failure()).
-doc(~" End the scope of a group: report a setup process that stopped while the tests
 ran, run every `after_all` hook (in the setup process while it is alive, else
 in a new setup process), then stop the setup process. Gives the hook failures
 newest first.").
finish_group_scope(Config, Scope, Setup_process, Context, Hooks) ->
    case {Setup_process, Hooks} of
        {none, _} ->
            run_after_all_hooks(Config, Scope, none, Context, Hooks, []);

        {{some, {setup_process_gone, _, Reason, Not_run, _}}, _} ->
            run_after_all_hooks(Config, Scope, none, Context, Hooks, [group_setup_stopped(Scope, Reason, Not_run)]);

        {{some, {setup_process_alive, _, Alive, _}}, []} ->
            stop_checked_setup_process(Scope, dream_test@sandbox:check_setup_process(Alive));

        {{some, {setup_process_alive, _, Alive@1, _}}, _} ->
            run_after_all_hooks(Config, Scope, {some, Alive@1}, Context, Hooks, [])
    end.

-spec outcome_hook_failures_rev(test_outcome()) -> list(dream_test@types:hook_failure()).
outcome_hook_failures_rev(Outcome) ->
    lists:reverse(erlang:element(3, Outcome)).

-spec outcome_result(test_outcome()) -> dream_test@types:test_result().
outcome_result(Outcome) ->
    erlang:element(2, Outcome).

-spec collected_from_outcomes_rev(list(test_outcome())) -> collected().
-doc(~" The results and hook failures of test outcomes that are newest
 first.").
collected_from_outcomes_rev(Outcomes_rev) ->
    {collected, gleam@list:map(Outcomes_rev, fun outcome_result/1), gleam@list:flat_map(Outcomes_rev, fun outcome_hook_failures_rev/1)}.

-spec result_full_name(dream_test@types:test_result()) -> list(binary()).
result_full_name(Result) ->
    dream_test@types:full_name(erlang:element(3, Result), erlang:element(2, Result)).

-spec full_names(list(dream_test@types:test_result())) -> list(list(binary())).
-doc(~" The full name of each result, in order.").
full_names(Results) ->
    gleam@list:map(Results, fun result_full_name/1).

-spec rebuild(found(IBK, any()), IBK) -> list(IBK).
-doc(~" The list of `found` with `replacement` in place of the item found.").
rebuild(Found, Replacement) ->
    lists:append(lists:reverse(erlang:element(2, Found)), [Replacement | erlang:element(4, Found)]).

-spec record_not_run(stopped_setup(IAJ), list(list(binary()))) -> setup_processes(IAJ).
-doc(~" The setup processes with `names` added to the tests that the stopped setup did
 not run.").
record_not_run(Stopped, Names) ->
    case erlang:element(4, Stopped) of
        {outer_stop_place, Found} ->
            _record = erlang:element(3, Stopped),
            {setup_processes, rebuild(Found, {setup_stopped, erlang:element(2, erlang:element(3, Found)), erlang:element(3, erlang:element(3, Found)), erlang:element(4, erlang:element(3, Found)), lists:append(erlang:element(5, erlang:element(3, Found)), Names)}), erlang:element(3, _record)};

        {group_stop_place, Found@1} ->
            _record@1 = erlang:element(3, Stopped),
            {setup_processes, erlang:element(2, _record@1), rebuild(Found@1, {setup_process_gone, erlang:element(3, erlang:element(3, Found@1)), erlang:element(4, erlang:element(3, Found@1)), lists:append(erlang:element(5, erlang:element(3, Found@1)), Names), erlang:element(2, erlang:element(3, Found@1))})}
    end.

-spec emit_test_finished_progress(gleam@option:option(progress_output()), integer(), integer(), dream_test@types:test_result()) -> integer().
emit_test_finished_progress(Progress_output, Completed, Total, Result) ->
    Next_completed = Completed + 1,
    case Progress_output of
        none ->
            Next_completed;

        {some, {progress_output, Reporter, Write}} ->
            Write(dream_test@reporters@progress:line(Reporter, {test_finished_progress, Next_completed, Total, Result})),
            Next_completed
    end.

-spec emit_test_finished_progress_results(gleam@option:option(progress_output()), integer(), integer(), list(dream_test@types:test_result())) -> integer().
emit_test_finished_progress_results(Progress_output, Completed, Total, Results) ->
    case Results of
        [] ->
            Completed;

        [Result | Rest] ->
            Next_completed = emit_test_finished_progress(Progress_output, Completed, Total, Result),
            emit_test_finished_progress_results(Progress_output, Next_completed, Total, Rest)
    end.

-spec fail_test_nodes(list(binary()), list(binary()), list(test_case(any())), list(dream_test@types:assertion_failure()), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
fail_test_nodes(Scope, Inherited_tags, Test_cases, Failures, Acc_rev) ->
    case Test_cases of
        [] ->
            Acc_rev;

        [Test_case | Rest] ->
            Result = {test_result, erlang:element(2, Test_case), Scope, setup_failed, 0, lists:append(Inherited_tags, erlang:element(3, Test_case)), Failures, erlang:element(4, Test_case)},
            fail_test_nodes(Scope, Inherited_tags, Rest, Failures, [Result | Acc_rev])
    end.

-spec collect_tests(list(dream_test@types:node_(IDC)), group_hooks(IDC), list(test_case(IDC)), list(dream_test@types:node_(IDC))) -> {group_hooks(IDC), list(test_case(IDC)), list(dream_test@types:node_(IDC))}.
collect_tests(Tests, Hooks, Tests_rev, Groups_rev) ->
    case Tests of
        [] ->
            {Hooks, lists:reverse(Tests_rev), lists:reverse(Groups_rev)};

        [Child | Rest] ->
            case Child of
                {before_all, Run} ->
                    collect_tests(Rest, {group_hooks, lists:append(erlang:element(2, Hooks), [Run]), erlang:element(3, Hooks), erlang:element(4, Hooks), erlang:element(5, Hooks)}, Tests_rev, Groups_rev);

                {before_each, Run@1} ->
                    collect_tests(Rest, {group_hooks, erlang:element(2, Hooks), lists:append(erlang:element(3, Hooks), [Run@1]), erlang:element(4, Hooks), erlang:element(5, Hooks)}, Tests_rev, Groups_rev);

                {after_each, Run@2} ->
                    collect_tests(Rest, {group_hooks, erlang:element(2, Hooks), erlang:element(3, Hooks), lists:append(erlang:element(4, Hooks), [Run@2]), erlang:element(5, Hooks)}, Tests_rev, Groups_rev);

                {after_all, Run@3} ->
                    collect_tests(Rest, {group_hooks, erlang:element(2, Hooks), erlang:element(3, Hooks), erlang:element(4, Hooks), lists:append(erlang:element(5, Hooks), [Run@3])}, Tests_rev, Groups_rev);

                {test, Name, Tags, Kind, Run@4, Timeout_ms, Source} ->
                    collect_tests(Rest, Hooks, [{test_case, Name, Tags, Kind, Run@4, Timeout_ms, Source} | Tests_rev], Groups_rev);

                {group, _, _, _} ->
                    collect_tests(Rest, Hooks, Tests_rev, [Child | Groups_rev])
            end
    end.

-spec fail_tests_due_to_before_all(list(binary()), list(binary()), list(test_case(ICE)), list(dream_test@types:node_(ICE)), list(dream_test@types:assertion_failure()), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
fail_tests_due_to_before_all(Scope, Inherited_tags, Tests, Groups, Failures, Acc_rev) ->
    After_tests = fail_test_nodes(Scope, Inherited_tags, Tests, Failures, Acc_rev),
    fail_group_nodes(Scope, Inherited_tags, Groups, Failures, After_tests).

-spec fail_group_nodes(list(binary()), list(binary()), list(dream_test@types:node_(any())), list(dream_test@types:assertion_failure()), list(dream_test@types:test_result())) -> list(dream_test@types:test_result()).
fail_group_nodes(Scope, Inherited_tags, Nodes, Failures, Acc_rev) ->
    case Nodes of
        [] ->
            Acc_rev;

        [{group, Name, Tags, Group_tests} | Rest] ->
            Group_scope = lists:append(Scope, [Name]),
            Combined_tags = lists:append(Inherited_tags, Tags),
            Empty_hooks = {group_hooks, [], [], [], []},
            {_, Tests, Groups} = collect_tests(Group_tests, Empty_hooks, [], []),
            Next = fail_tests_due_to_before_all(Group_scope, Combined_tags, Tests, Groups, Failures, Acc_rev),
            fail_group_nodes(Scope, Inherited_tags, Rest, Failures, Next);

        [_ | Rest@1] ->
            fail_group_nodes(Scope, Inherited_tags, Rest@1, Failures, Acc_rev)
    end.

-spec fail_after_stop(list(binary()), list(binary()), dream_test@types:node_(IHT), stopped_setup(IHT), gleam@option:option(progress_output()), integer(), integer(), collected()) -> {collected(), integer(), setup_processes(IHT)}.
-doc(~" Each test of `node` is `SetupFailed` because the setup `stopped`
 stopped, and that setup records them as not run. No hook of `node`
 runs.").
fail_after_stop(Scope, Inherited_tags, Node, Stopped, Progress_output, Completed, Total, Collected) ->
    Results_rev = fail_group_nodes(Scope, Inherited_tags, [Node], [erlang:element(2, Stopped)], []),
    Results = lists:reverse(Results_rev),
    {add_collected({collected, Results_rev, []}, Collected), emit_test_finished_progress_results(Progress_output, Completed, Total, Results), record_not_run(Stopped, full_names(Results))}.

-spec quoted_scope(list(binary())) -> binary().
-doc(~" ` in \"<groups>\"` for a scope, with its names joined by ` > `, or `\"\"`
 for the whole run.").
quoted_scope(Scope) ->
    case Scope of
        [] ->
            ~"";

        _ ->
            <<<<" in \""/utf8, (gleam@string:join(Scope, ~" > "))/binary>>/binary, "\""/utf8>>
    end.

-spec stopped_setup_text(stop()) -> binary().
-doc(~" `the context setup of \"<tree>\" stopped` for the context setup of a tree,
 and `the setup from <setup hook> in \"<groups>\" stopped` for a hook.").
stopped_setup_text(Stop) ->
    case erlang:element(2, Stop) of
        context_setup_hook ->
            <<<<"the context setup of \""/utf8, (gleam@string:join(erlang:element(3, Stop), ~" > "))/binary>>/binary, "\" stopped"/utf8>>;

        before_all_hook ->
            <<<<<<"the setup from "/utf8, (dream_test@types:setup_hook_name(erlang:element(2, Stop)))/binary>>/binary, (quoted_scope(erlang:element(3, Stop)))/binary>>/binary, " stopped"/utf8>>;

        before_each_suite_hook ->
            <<<<<<"the setup from "/utf8, (dream_test@types:setup_hook_name(erlang:element(2, Stop)))/binary>>/binary, (quoted_scope(erlang:element(3, Stop)))/binary>>/binary, " stopped"/utf8>>;

        before_all_suites_hook ->
            <<<<<<"the setup from "/utf8, (dream_test@types:setup_hook_name(erlang:element(2, Stop)))/binary>>/binary, (quoted_scope(erlang:element(3, Stop)))/binary>>/binary, " stopped"/utf8>>
    end.

-spec not_run_failure(stop()) -> dream_test@types:assertion_failure().
-doc(~" The failure of a test that was not run because `stop` stopped:
 `not run: the setup from <setup hook> in \"<groups>\" stopped (<reason>)`,
 without `in \"<groups>\"` for the whole run, or
 `not run: the context setup of \"<tree>\" stopped (<reason>)` for the
 context setup of a tree. The operator is the name of the setup hook.").
not_run_failure(Stop) ->
    {assertion_failure, dream_test@types:setup_hook_name(erlang:element(2, Stop)), <<<<<<<<"not run: "/utf8, (stopped_setup_text(Stop))/binary>>/binary, " ("/utf8>>/binary, (erlang:element(4, Stop))/binary>>/binary, ")"/utf8>>, none}.

-spec group_stop(scope_setup_process(any())) -> {ok, stop()} | {error, nil}.
group_stop(Setup_process) ->
    case Setup_process of
        {setup_process_gone, Scope, Reason, Not_run, Setup} ->
            {ok, {stop, Setup, Scope, Reason, Not_run}};

        {setup_process_alive, _, _, _} ->
            {error, nil}
    end.

-spec found_or_next({ok, IAY} | {error, nil}, IBB, list(IBB), fun((IBB) -> {ok, IAY} | {error, nil}), list(IBB)) -> {ok, found(IBB, IAY)} | {error, nil}.
found_or_next(Picked, Item, Rest, Pick, Before_rev) ->
    case Picked of
        {ok, Value} ->
            {ok, {found, Before_rev, Value, Rest}};

        {error, nil} ->
            find_first(Rest, Pick, [Item | Before_rev])
    end.

-spec find_first(list(IAO), fun((IAO) -> {ok, IAQ} | {error, nil}), list(IAO)) -> {ok, found(IAO, IAQ)} | {error, nil}.
-doc(~" The first item of `items` that `pick` gives `Ok` for.").
find_first(Items, Pick, Before_rev) ->
    case Items of
        [] ->
            {error, nil};

        [Item | Rest] ->
            found_or_next(Pick(Item), Item, Rest, Pick, Before_rev)
    end.

-spec outer_stop(outer_setup()) -> {ok, stop()} | {error, nil}.
outer_stop(Setup) ->
    case Setup of
        {setup_stopped, Setup@1, Scope, Reason, Not_run} ->
            {ok, {stop, Setup@1, Scope, Reason, Not_run}};

        {setup_running, _, _, _} ->
            {error, nil}
    end.

-spec stopped_setup(setup_processes(IAF)) -> gleam@option:option(stopped_setup(IAF)).
stopped_setup(Setup_processes) ->
    case {find_first(erlang:element(2, Setup_processes), fun outer_stop/1, []), find_first(erlang:element(3, Setup_processes), fun group_stop/1, [])} of
        {{ok, Found}, _} ->
            {some, {stopped_setup, not_run_failure(erlang:element(3, Found)), Setup_processes, {outer_stop_place, Found}}};

        {{error, nil}, {ok, Found@1}} ->
            {some, {stopped_setup, not_run_failure(erlang:element(3, Found@1)), Setup_processes, {group_stop_place, Found@1}}};

        {{error, nil}, {error, nil}} ->
            none
    end.

-spec checked_setup_process(list(binary()), dream_test@sandbox:setup_process(group_hook_call(HZZ), {ok, HZZ} | {error, binary()}), dream_test@types:setup_hook(), {ok, dream_test@sandbox:setup_process(group_hook_call(HZZ), {ok, HZZ} | {error, binary()})} | {error, binary()}) -> scope_setup_process(HZZ).
checked_setup_process(Scope, Setup_process, Setup, Checked) ->
    case Checked of
        {ok, _} ->
            {setup_process_alive, Scope, Setup_process, Setup};

        {error, Reason} ->
            {setup_process_gone, Scope, Reason, [], Setup}
    end.

-spec refresh_setup_process(scope_setup_process(HZV)) -> scope_setup_process(HZV).
refresh_setup_process(Setup_process) ->
    case Setup_process of
        {setup_process_alive, Scope, Alive, Setup} ->
            checked_setup_process(Scope, Alive, Setup, dream_test@sandbox:check_setup_process(Alive));

        {setup_process_gone, _, _, _, _} ->
            Setup_process
    end.

-spec checked_outer_setup(outer_setup(), dream_test@types:setup_hook(), list(binary()), {ok, nil} | {error, binary()}) -> outer_setup().
checked_outer_setup(Scope, Setup, Names, Checked) ->
    case Checked of
        {ok, nil} ->
            Scope;

        {error, Reason} ->
            {setup_stopped, Setup, Names, Reason, []}
    end.

-spec refresh_outer_setup(outer_setup()) -> outer_setup().
refresh_outer_setup(Scope) ->
    case Scope of
        {setup_running, Setup, Names, Check} ->
            checked_outer_setup(Scope, Setup, Names, Check());

        {setup_stopped, _, _, _, _} ->
            Scope
    end.

-spec refresh_setup_processes(setup_processes(HZP)) -> setup_processes(HZP).
-doc(~" Look again at each setup process that was alive. The check takes the down
 message of a stopped setup process, so its reason is kept in `SetupProcessGone` and
 `SetupStopped`.").
refresh_setup_processes(Setup_processes) ->
    {setup_processes, gleam@list:map(erlang:element(2, Setup_processes), fun refresh_outer_setup/1), gleam@list:map(erlang:element(3, Setup_processes), fun refresh_setup_process/1)}.

-spec index_tests(list(test_case(IIF)), integer(), list({integer(), test_case(IIF)})) -> list({integer(), test_case(IIF)}).
index_tests(Test_cases, Next_index, Acc_rev) ->
    case Test_cases of
        [] ->
            lists:reverse(Acc_rev);

        [Test_case | Rest] ->
            index_tests(Rest, Next_index + 1, [{Next_index, Test_case} | Acc_rev])
    end.

-spec expire_workers(list(running_worker(ILV)), integer(), list(running_worker(ILV))) -> list(running_worker(ILV)).
-doc(~" Kill each process whose step is past its deadline, and keep the step
 that ran at the kill as the step that timed out. The process stays in
 the list until the loop reads its down message. The messages that it
 sent before the kill come before that down message, so the loop reads
 each of them first: a process that sent its outcome just before the
 kill keeps that outcome. Its teardown steps start after the down
 message, when what it held is free. A process that does not stop by
 its new deadline is killed again, and the first kill stays.").
expire_workers(Running, Now, Kept_rev) ->
    case Running of
        [] ->
            lists:reverse(Kept_rev);

        [Worker | Rest] when erlang:element(8, Worker) =< Now ->
            gleam@erlang@process:kill(erlang:element(3, Worker)),
            expire_workers(Rest, Now, [{running_worker, erlang:element(2, Worker), erlang:element(3, Worker), erlang:element(4, Worker), erlang:element(5, Worker), erlang:element(6, Worker), erlang:element(7, Worker), Now + erlang:element(10, erlang:element(2, Worker)), gleam@option:'or'(erlang:element(9, Worker), {some, {killed_step, erlang:element(5, Worker), erlang:element(6, Worker)}})} | Kept_rev]);

        [Worker@1 | Rest@1] ->
            expire_workers(Rest@1, Now, [Worker@1 | Kept_rev])
    end.

-spec indexed_result_value(indexed_result()) -> dream_test@types:test_result().
indexed_result_value(Indexed_result) ->
    erlang:element(2, erlang:element(3, Indexed_result)).

-spec add_results(group_run(IML), loop_state(IML), list(indexed_result())) -> loop_state(IML).
-doc(~" Emit progress for new results and keep them until their turn.").
add_results(Group, State, Results) ->
    {loop_state, erlang:element(2, State), erlang:element(3, State), lists:append(Results, erlang:element(4, State)), erlang:element(5, State), erlang:element(6, State), emit_test_finished_progress_results(erlang:element(11, Group), erlang:element(7, State), erlang:element(12, Group), gleam@list:map(Results, fun indexed_result_value/1)), erlang:element(8, State)}.

-spec steps_after_kill(killed_step(ILQ), running_worker(ILQ)) -> list(test_step(ILQ)).
-doc(~" The steps that did not finish after a kill: the steps after the killed
 step, without those that finished.

 The killed step timed out, so it is never in the list. Each step that
 the process started after the kill means that the step before it
 finished. Thus, when no step or one step started after the kill, no
 step after the killed step finished, and all of them remain. When the
 process started a later step before the kill reached it, that step did
 not finish, so it is the first of the steps: a teardown step that the
 killed process started runs again in a new process.

 This uses counts and not a `case` on \"did a step start after the kill\",
 because no test can put a message between the deadline and the kill.
 A `case` arm for that race would be a line that no test runs.").
steps_after_kill(Killed, Worker) ->
    Steps_started_after_kill = erlang:length(erlang:element(3, Killed)) - erlang:length(erlang:element(6, Worker)),
    Later_steps_finished = gleam@int:max(Steps_started_after_kill - 1, 0),
    gleam@list:drop(erlang:element(3, Killed), Later_steps_finished).

-spec ended_step(running_worker(ILN), gleam@erlang@process:down()) -> ended_step(ILN).
-doc(~" The step in which a process stopped. After a kill at a deadline, it is
 the step that ran at the kill, and it timed out. Else it is the current
 step, and the exit reason says why it stopped.

 After a kill, the state is the newest state that the process sent. When
 no step started after the kill, it is the state when the killed step
 started. When the killed step finished and a later step started before
 the kill reached the process, it holds the context and the teardown
 failures of the steps that finished, so the teardown steps that run
 again get that context.").
ended_step(Worker, Down) ->
    case erlang:element(9, Worker) of
        {some, Killed} ->
            {ended_step, erlang:element(2, Killed), erlang:element(7, Worker), steps_after_kill(Killed, Worker), step_timed_out};

        none ->
            {ended_step, erlang:element(5, Worker), erlang:element(7, Worker), erlang:element(6, Worker), {step_exited, dream_test@sandbox:format_exit_reason(erlang:element(4, Down))}}
    end.

-spec step_timeout(test_job(IJW), test_step(IJW)) -> integer().
-doc(~" The timeout of a step: the timeout of the test for the body, and the
 default timeout for a hook.").
step_timeout(Job, Step) ->
    case Step of
        body_step ->
            gleam@option:unwrap(erlang:element(6, erlang:element(6, Job)), erlang:element(10, Job));

        _ ->
            erlang:element(10, Job)
    end.

-spec test_outcome(test_job(IPJ), test_state(IPJ)) -> test_outcome().
-doc(~" The outcome of a test from its state after its last step.").
test_outcome(Job, State) ->
    {test_outcome, {test_result, erlang:element(2, erlang:element(6, Job)), erlang:element(4, Job), erlang:element(3, State), dream_test@timing:now_ms() - erlang:element(6, State), erlang:element(4, erlang:element(5, Job)), lists:reverse(erlang:element(4, State)), erlang:element(4, erlang:element(6, Job))}, lists:reverse(erlang:element(5, State))}.

-spec call_runner_hook(runner_hook_call()) -> {ok, nil} | {error, binary()}.
call_runner_hook(Call) ->
    (erlang:element(2, Call))(erlang:element(3, Call)).

-spec hook_crash_message(list(binary()), binary()) -> binary().
hook_crash_message(Scope, Reason) ->
    scope_crash_message(~"hook", Scope, Reason).

-spec teardown_failed(test_job(IPF), test_state(IPF), dream_test@types:teardown_hook(), binary()) -> test_state(IPF).
teardown_failed(Job, State, Hook, Message) ->
    {test_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), [{teardown_failed, Hook, dream_test@types:full_name(erlang:element(4, Job), erlang:element(2, erlang:element(6, Job))), Message} | erlang:element(5, State)], erlang:element(6, State)}.

-spec teardown_step_result(test_job(IOK), test_state(IOK), dream_test@types:teardown_hook(), {ok, {ok, nil} | {error, binary()}} | {error, binary()}) -> test_state(IOK).
teardown_step_result(Job, State, Hook, Caught) ->
    case Caught of
        {ok, {ok, nil}} ->
            State;

        {ok, {error, Message}} ->
            teardown_failed(Job, State, Hook, Message);

        {error, Reason} ->
            teardown_failed(Job, State, Hook, hook_crash_message(erlang:element(4, Job), Reason))
    end.

-spec call_hook(hook_call(any(), IPP)) -> IPP.
call_hook(Call) ->
    dream_test@types:call(erlang:element(2, Call), erlang:element(3, Call)).

-spec hook_failure(binary(), binary()) -> dream_test@types:assertion_failure().
hook_failure(Operator, Message) ->
    {assertion_failure, Operator, Message, none}.

-spec run_test_body(test_body(any())) -> dream_test@types:assertion_result().
-doc(~" Run a test body with its context. An `Error` from the body is a failed
 assertion with the operator `error`.").
run_test_body(Body) ->
    case dream_test@types:call(erlang:element(2, Body), erlang:element(3, Body)) of
        {ok, Result} ->
            Result;

        {error, Message} ->
            {assertion_failed, hook_failure(~"error", Message)}
    end.

-spec body_ended(test_state(IPC), dream_test@types:status(), dream_test@types:assertion_failure()) -> test_state(IPC).
body_ended(State, Status, Failure) ->
    {test_state, erlang:element(2, State), Status, [Failure | erlang:element(4, State)], erlang:element(5, State), erlang:element(6, State)}.

-spec body_result(test_state(IOF), {ok, dream_test@types:assertion_result()} | {error, binary()}) -> test_state(IOF).
body_result(State, Caught) ->
    case Caught of
        {ok, assertion_ok} ->
            State;

        {ok, {assertion_failed, Failure}} ->
            body_ended(State, failed, Failure);

        {ok, assertion_skipped} ->
            {test_state, erlang:element(2, State), skipped, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State)};

        {ok, assertion_pending} ->
            {test_state, erlang:element(2, State), pending, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State)};

        {error, Reason} ->
            body_ended(State, failed, hook_failure(~"crash", Reason))
    end.

-spec setup_failed(test_state(IOZ), binary(), binary()) -> test_state(IOZ).
setup_failed(State, Operator, Message) ->
    {test_state, erlang:element(2, State), setup_failed, [hook_failure(Operator, Message) | erlang:element(4, State)], erlang:element(5, State), erlang:element(6, State)}.

-spec setup_step_result(test_job(INP), test_state(INP), binary(), {ok, {ok, INP} | {error, binary()}} | {error, binary()}) -> test_state(INP).
setup_step_result(Job, State, Operator, Caught) ->
    case Caught of
        {ok, {ok, Next}} ->
            {test_state, Next, erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State)};

        {ok, {error, Message}} ->
            setup_failed(State, Operator, Message);

        {error, Reason} ->
            setup_failed(State, Operator, hook_crash_message(erlang:element(4, Job), Reason))
    end.

-spec runner_setup_step_result(test_job(INX), test_state(INX), {ok, {ok, nil} | {error, binary()}} | {error, binary()}) -> test_state(INX).
-doc(~" The result of a runner `before_each_test` hook. It gets only the
 `TestInfo`, so the context stays as it is.").
runner_setup_step_result(Job, State, Caught) ->
    case Caught of
        {ok, {ok, nil}} ->
            State;

        {ok, {error, Message}} ->
            setup_failed(State, ~"before_each_test", Message);

        {error, Reason} ->
            setup_failed(State, ~"before_each_test", hook_crash_message(erlang:element(4, Job), Reason))
    end.

-spec run_step(test_job(INK), test_step(INK), test_state(INK)) -> test_state(INK).
-doc(~" Run one step in the test process. A crash of the step is caught.").
run_step(Job, Step, State) ->
    case Step of
        {runner_before_each_step, Hook} ->
            runner_setup_step_result(Job, State, sandbox_ffi:run_catching(fun call_runner_hook/1, {runner_hook_call, Hook, erlang:element(5, Job)}));

        {before_each_step, Hook@1} ->
            setup_step_result(Job, State, ~"before_each", sandbox_ffi:run_catching(fun call_hook/1, {hook_call, Hook@1, erlang:element(2, State)}));

        body_step ->
            body_result(State, sandbox_ffi:run_catching(fun run_test_body/1, {test_body, erlang:element(5, erlang:element(6, Job)), erlang:element(2, State)}));

        {after_each_step, Hook@2} ->
            teardown_step_result(Job, State, after_each_hook, sandbox_ffi:run_catching(fun call_hook/1, {hook_call, Hook@2, erlang:element(2, State)}));

        {runner_after_each_step, Hook@3} ->
            teardown_step_result(Job, State, after_each_test_hook, sandbox_ffi:run_catching(fun call_runner_hook/1, {runner_hook_call, Hook@3, erlang:element(5, Job)}))
    end.

-spec is_teardown_step(test_step(any())) -> boolean().
is_teardown_step(Step) ->
    case Step of
        {after_each_step, _} ->
            true;

        {runner_after_each_step, _} ->
            true;

        {runner_before_each_step, _} ->
            false;

        {before_each_step, _} ->
            false;

        body_step ->
            false
    end.

-spec run_step_when_due(test_job(INB), test_step(INB), list(test_step(INB)), test_state(INB)) -> test_state(INB).
-doc(~" Run a step when it is due: a teardown step always, a setup step and
 the body only while nothing failed.").
run_step_when_due(Job, Step, Later_steps, State) ->
    case is_teardown_step(Step) orelse (erlang:element(3, State) =:= passed) of
        false ->
            State;

        true ->
            gleam@erlang@process:send(erlang:element(2, Job), {step_started, erlang:self(), Step, Later_steps, State, dream_test@timing:now_ms()}),
            run_step(Job, Step, State)
    end.

-spec run_steps(test_job(IMV), list(test_step(IMV)), test_state(IMV)) -> test_state(IMV).
run_steps(Job, Steps, State) ->
    case Steps of
        [] ->
            State;

        [Step | Later_steps] ->
            run_steps(Job, Later_steps, run_step_when_due(Job, Step, Later_steps, State))
    end.

-spec run_test_process(test_job(any())) -> nil.
-doc(~" The body of a test process: run the steps of the job, then send the
 outcome. Before each step that runs, the process tells the loop the
 step and the state, so the loop can end the test if the process stops.
 The body of a test process: run the steps, send the outcome, then exit
 with reason `shutdown`. A process that links to the test process and
 does not trap exits, such as an actor that the test started, stops with
 it, whether the test passed, failed or crashed. A normal exit would not
 stop it.").
run_test_process(Job) ->
    State = run_steps(Job, [erlang:element(7, Job) | erlang:element(8, Job)], erlang:element(9, Job)),
    gleam@erlang@process:send(erlang:element(2, Job), {worker_finished, erlang:self(), test_outcome(Job, State)}),
    erlang:exit(erlang:binary_to_atom(~"shutdown")).

-spec spawn_test_process(test_job(IJT), integer()) -> running_worker(IJT).
-doc(~" Start a process for a job and monitor it. The deadline of its first
 step counts from `now`.").
spawn_test_process(Job, Now) ->
    Pid = proc_lib:spawn(fun() ->
        run_test_process(Job)
    end),
    {running_worker, Job, Pid, gleam@erlang@process:monitor(Pid), erlang:element(7, Job), erlang:element(8, Job), erlang:element(9, Job), Now + step_timeout(Job, erlang:element(7, Job)), none}.

-spec hook_timeout_message(list(binary())) -> binary().
hook_timeout_message(Scope) ->
    scope_timeout_message(~"hook", Scope).

-spec step_end_message(test_job(any()), step_end()) -> binary().
-doc(~" The message for a hook step that did not finish, in the same words as
 for a hook that timed out or crashed before.").
step_end_message(Job, End) ->
    case End of
        step_timed_out ->
            hook_timeout_message(erlang:element(4, Job));

        {step_exited, Reason} ->
            hook_crash_message(erlang:element(4, Job), Reason)
    end.

-spec fail_step(test_job(IOS), test_step(IOS), test_state(IOS), step_end()) -> test_state(IOS).
-doc(~" The state after a step that did not finish in its process: it ran past
 its deadline, or the process stopped.").
fail_step(Job, Step, State, End) ->
    case {Step, End} of
        {{runner_before_each_step, _}, _} ->
            setup_failed(State, ~"before_each_test", step_end_message(Job, End));

        {{before_each_step, _}, _} ->
            setup_failed(State, ~"before_each", step_end_message(Job, End));

        {body_step, step_timed_out} ->
            body_ended(State, timed_out, hook_failure(~"timeout", ~"test timed out"));

        {body_step, {step_exited, Reason}} ->
            body_ended(State, failed, hook_failure(~"crash", <<<<<<"worker crashed in "/utf8, (gleam@string:join(erlang:element(4, Job), ~" > "))/binary>>/binary, ": "/utf8>>/binary, Reason/binary>>));

        {{after_each_step, _}, _} ->
            teardown_failed(Job, State, after_each_hook, step_end_message(Job, End));

        {{runner_after_each_step, _}, _} ->
            teardown_failed(Job, State, after_each_test_hook, step_end_message(Job, End))
    end.

-spec after_step_end(test_job(IMC), ended_step(IMC), list(running_worker(IMC)), list(indexed_result())) -> {list(running_worker(IMC)), list(indexed_result())}.
-doc(~" After a step did not finish: record the failure of the step, then run
 the teardown steps that did not finish yet in a new process, with the
 context that they would get after the body. With no such step, the
 test has its outcome.").
after_step_end(Job, Ended, Kept_rev, Results) ->
    State = fail_step(Job, erlang:element(2, Ended), erlang:element(3, Ended), erlang:element(5, Ended)),
    case gleam@list:filter(erlang:element(4, Ended), fun is_teardown_step/1) of
        [] ->
            {Kept_rev, [{indexed_result, erlang:element(3, Job), test_outcome(Job, State)} | Results]};

        [First | Rest] ->
            Next_job = {test_job, erlang:element(2, Job), erlang:element(3, Job), erlang:element(4, Job), erlang:element(5, Job), erlang:element(6, Job), First, Rest, State, erlang:element(10, Job)},
            {[spawn_test_process(Next_job, dream_test@timing:now_ms()) | Kept_rev], Results}
    end.

-spec remove_down_worker(list(running_worker(ILE)), gleam@erlang@process:down(), list(running_worker(ILE)), list(indexed_result())) -> {list(running_worker(ILE)), list(indexed_result())}.
-doc(~" Handle the process of a monitor that sent a down message: the process
 stopped in its current step.").
remove_down_worker(Running, Down, Kept_rev, Results) ->
    case Running of
        [] ->
            {lists:reverse(Kept_rev), Results};

        [Worker | Rest] when erlang:element(4, Worker) =:= erlang:element(2, Down) ->
            {Next_kept_rev, Next_results} = after_step_end(erlang:element(2, Worker), ended_step(Worker, Down), Kept_rev, Results),
            remove_down_worker(Rest, Down, Next_kept_rev, Next_results);

        [Worker@1 | Rest@1] ->
            remove_down_worker(Rest@1, Down, [Worker@1 | Kept_rev], Results)
    end.

-spec remove_finished_worker(list(running_worker(IKV)), gleam@erlang@process:pid_(), test_outcome(), list(running_worker(IKV)), list(indexed_result())) -> {list(running_worker(IKV)), list(indexed_result())}.
-doc(~" Remove the process that sent its outcome. A process sends its outcome
 before it exits, so the outcome comes before the down message;
 `demonitor_process` also removes a down message that is already in the
 mailbox.").
remove_finished_worker(Running, Pid, Outcome, Kept_rev, Results) ->
    case Running of
        [] ->
            {lists:reverse(Kept_rev), Results};

        [Worker | Rest] when erlang:element(3, Worker) =:= Pid ->
            gleam@erlang@process:demonitor_process(erlang:element(4, Worker)),
            remove_finished_worker(Rest, Pid, Outcome, Kept_rev, [{indexed_result, erlang:element(3, erlang:element(2, Worker)), Outcome} | Results]);

        [Worker@1 | Rest@1] ->
            remove_finished_worker(Rest@1, Pid, Outcome, [Worker@1 | Kept_rev], Results)
    end.

-spec record_step(list(running_worker(IKN)), worker_message(IKN), list(running_worker(IKN))) -> list(running_worker(IKN)).
-doc(~" Record the step that a process started: its state and the deadline of
 the step, from the time that the process gave.").
record_step(Running, Message, Kept_rev) ->
    case {Running, Message} of
        {[], _} ->
            lists:reverse(Kept_rev);

        {[Worker | Rest], {step_started, Pid, Step, Later_steps, State, Started_ms}} when erlang:element(3, Worker) =:= Pid ->
            record_step(Rest, Message, [{running_worker, erlang:element(2, Worker), erlang:element(3, Worker), erlang:element(4, Worker), Step, Later_steps, State, Started_ms + step_timeout(erlang:element(2, Worker), Step), erlang:element(9, Worker)} | Kept_rev]);

        {[Worker@1 | Rest@1], _} ->
            record_step(Rest@1, Message, [Worker@1 | Kept_rev])
    end.

-spec select_worker_monitors(gleam@erlang@process:selector(worker_message(IKG)), list(running_worker(IKG))) -> gleam@erlang@process:selector(worker_message(IKG)).
-doc(~" Select the down message of each running process. Only these monitors
 are selected, so other down messages of the calling process stay in
 its mailbox.").
select_worker_monitors(Selector, Running) ->
    case Running of
        [] ->
            Selector;

        [Worker | Rest] ->
            _pipe = Selector,
            _pipe@1 = gleam@erlang@process:select_specific_monitor(_pipe, erlang:element(4, Worker), fun(_value) ->
                {worker_down, _value}
            end),
            select_worker_monitors(_pipe@1, Rest)
    end.

-spec earliest_deadline(integer(), running_worker(any())) -> integer().
earliest_deadline(Deadline, Worker) ->
    gleam@int:min(Deadline, erlang:element(8, Worker)).

-spec wait_for_event(group_run(IJZ), loop_state(IJZ), running_worker(IJZ)) -> loop_state(IJZ).
-doc(~" Wait for the next message from a test process, until the earliest
 deadline of a step. A message that is already in the mailbox comes
 first, so a process that finished in time is never taken as late.").
wait_for_event(Group, State, First) ->
    Deadline = gleam@list:fold(erlang:element(3, State), erlang:element(8, First), fun earliest_deadline/2),
    Selector = begin
        _pipe = gleam_erlang_ffi:new_selector(),
        _pipe@1 = gleam@erlang@process:select(_pipe, erlang:element(3, Group)),
        select_worker_monitors(_pipe@1, erlang:element(3, State))
    end,
    case gleam_erlang_ffi:select(Selector, gleam@int:max(Deadline - dream_test@timing:now_ms(), 0)) of
        {ok, {step_started, Worker, Step, Later_steps, Step_state, Started_ms}} ->
            {loop_state, erlang:element(2, State), record_step(erlang:element(3, State), {step_started, Worker, Step, Later_steps, Step_state, Started_ms}, []), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)};

        {ok, {worker_finished, Worker@1, Outcome}} ->
            {Running, Results} = remove_finished_worker(erlang:element(3, State), Worker@1, Outcome, [], []),
            add_results(Group, {loop_state, erlang:element(2, State), Running, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}, Results);

        {ok, {worker_down, Down}} ->
            {Running@1, Results@1} = remove_down_worker(erlang:element(3, State), Down, [], []),
            add_results(Group, {loop_state, erlang:element(2, State), Running@1, erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}, Results@1);

        {error, nil} ->
            {loop_state, erlang:element(2, State), expire_workers(erlang:element(3, State), dream_test@timing:now_ms(), []), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}
    end.

-spec take_indexed_result(integer(), list(indexed_result()), list(indexed_result())) -> {gleam@option:option(indexed_result()), list(indexed_result())}.
take_indexed_result(Index, Items, Acc_rev) ->
    case Items of
        [] ->
            {none, lists:reverse(Acc_rev)};

        [Item | Rest] when erlang:element(2, Item) =:= Index ->
            {{some, Item}, lists:append(lists:reverse(Acc_rev), Rest)};

        [Item@1 | Rest@1] ->
            take_indexed_result(Index, Rest@1, [Item@1 | Acc_rev])
    end.

-spec emit_ready(loop_state(IIR)) -> loop_state(IIR).
-doc(~" Move the outcomes that are next in declaration order from
 `pending_emit` to `emitted_rev`.").
emit_ready(State) ->
    case take_indexed_result(erlang:element(6, State), erlang:element(4, State), []) of
        {none, _} ->
            State;

        {{some, {indexed_result, _, Outcome}}, Remaining} ->
            emit_ready({loop_state, erlang:element(2, State), erlang:element(3, State), Remaining, [Outcome | erlang:element(5, State)], erlang:element(6, State) + 1, erlang:element(7, State), erlang:element(8, State)})
    end.

-spec new_test_job(group_run(IJP), integer(), test_case(IJP), integer()) -> test_job(IJP).
-doc(~" The job of a new test: all its steps, from the first one.").
new_test_job(Group, Index, Test_case, Now) ->
    Info = {test_info, erlang:element(2, Test_case), erlang:element(4, Group), lists:append(erlang:element(5, Group), erlang:element(3, Test_case)), erlang:element(4, Test_case), erlang:element(7, Test_case)},
    Setup_steps = lists:append(gleam@list:map(erlang:element(7, Group), fun(_value) ->
        {runner_before_each_step, _value}
    end), gleam@list:map(erlang:element(9, Group), fun(_value@1) ->
        {before_each_step, _value@1}
    end)),
    Teardown_steps = lists:append(gleam@list:map(erlang:element(10, Group), fun(_value@2) ->
        {after_each_step, _value@2}
    end), gleam@list:map(erlang:element(8, Group), fun(_value@3) ->
        {runner_after_each_step, _value@3}
    end)),
    {First_step, Later_steps} = case Setup_steps of
        [] ->
            {body_step, Teardown_steps};

        [First | Rest] ->
            {First, lists:append([Rest, [body_step], Teardown_steps])}
    end,
    {test_job, erlang:element(3, Group), Index, erlang:element(4, Group), Info, Test_case, First_step, Later_steps, {test_state, erlang:element(6, Group), passed, [], [], Now}, erlang:element(3, erlang:element(2, Group))}.

-spec not_run_results(group_run(IJJ), dream_test@types:assertion_failure(), list({integer(), test_case(IJJ)}), list(indexed_result())) -> list(indexed_result()).
-doc(~" A `SetupFailed` result with `failure` for each test that waits.").
not_run_results(Group, Failure, Pending, Results_rev) ->
    case Pending of
        [] ->
            lists:reverse(Results_rev);

        [{Index, Test_case} | Rest] ->
            not_run_results(Group, Failure, Rest, [{indexed_result, Index, {test_outcome, {test_result, erlang:element(2, Test_case), erlang:element(4, Group), setup_failed, 0, lists:append(erlang:element(5, Group), erlang:element(3, Test_case)), [Failure], erlang:element(4, Test_case)}, []}} | Results_rev])
    end.

-spec start_or_fail_next(group_run(IJC), loop_state(IJC), {integer(), test_case(IJC)}, list({integer(), test_case(IJC)}), integer()) -> loop_state(IJC).
-doc(~" Start the next test while the setup process of each scope is alive. After an
 setup process stopped, no test that waits starts: each one is `SetupFailed`,
 and the outermost stopped setup records it as not run.").
start_or_fail_next(Group, State, Next, Rest, Now) ->
    {Index, Test_case} = Next,
    case stopped_setup(erlang:element(8, State)) of
        {some, Stopped} ->
            Results = not_run_results(Group, erlang:element(2, Stopped), [Next | Rest], []),
            add_results(Group, {loop_state, [], erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), record_not_run(Stopped, full_names(gleam@list:map(Results, fun indexed_result_value/1)))}, Results);

        none ->
            start_tests_up_to_limit(Group, {loop_state, Rest, [spawn_test_process(new_test_job(Group, Index, Test_case, Now), Now) | erlang:element(3, State)], erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), erlang:element(8, State)}, Now)
    end.

-spec start_tests_up_to_limit(group_run(IIY), loop_state(IIY), integer()) -> loop_state(IIY).
start_tests_up_to_limit(Group, State, Now) ->
    case {erlang:element(2, State), erlang:length(erlang:element(3, State)) < erlang:element(13, Group)} of
        {[Next | Rest], true} ->
            start_or_fail_next(Group, {loop_state, erlang:element(2, State), erlang:element(3, State), erlang:element(4, State), erlang:element(5, State), erlang:element(6, State), erlang:element(7, State), refresh_setup_processes(erlang:element(8, State))}, Next, Rest, Now);

        {_, _} ->
            State
    end.

-spec run_loop(group_run(IIM), loop_state(IIM)) -> {list(test_outcome()), integer(), setup_processes(IIM)}.
-doc(~" Start tests up to the limit, then wait for the next event, until no
 test waits and no test process runs. `max_concurrency` is at least 1,
 so no process runs only when no test waits.").
run_loop(Group, State) ->
    Started = emit_ready(start_tests_up_to_limit(Group, State, dream_test@timing:now_ms())),
    case erlang:element(3, Started) of
        [] ->
            {erlang:element(5, Started), erlang:element(7, Started), erlang:element(8, Started)};

        [First | _] ->
            run_loop(Group, emit_ready(wait_for_event(Group, Started, First)))
    end.

-spec run_tests_in_group(group_run(IHY), list(test_case(IHY)), integer(), setup_processes(IHY)) -> {list(test_outcome()), integer(), setup_processes(IHY)}.
-doc(~" Run the tests of a group, at most `max_concurrency` at a time, each in
 its own process. Gives the outcomes in declaration order, newest first,
 and the new count of completed tests.").
run_tests_in_group(Group, Tests, Completed, Setup_processes) ->
    run_loop(Group, {loop_state, index_tests(Tests, 0, []), [], [], [], 0, Completed, Setup_processes}).

-spec alive_setup_process(list(binary()), gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(HZK), {ok, HZK} | {error, binary()}))) -> gleam@option:option(scope_setup_process(HZK)).
-doc(~" The scope setup process of a group whose `before_all` hooks gave `setup_process`.").
alive_setup_process(Scope, Setup_process) ->
    case Setup_process of
        {some, Setup_process@1} ->
            {some, {setup_process_alive, Scope, Setup_process@1, before_all_hook}};

        none ->
            none
    end.

-spec before_all_result(parallel_config(), list(binary()), IEE, list(dream_test@types:callback(IEE, {ok, IEE} | {error, binary()})), dream_test@sandbox:setup_process_result(group_hook_call(IEE), {ok, IEE} | {error, binary()})) -> before_all_result(IEE).
before_all_result(Config, Scope, Context, Rest, Setup_process_result) ->
    case Setup_process_result of
        {setup_process_returned, Setup_process, {ok, Next}} ->
            run_before_all_chain(Config, Scope, {some, Setup_process}, Next, Rest);

        {setup_process_returned, Setup_process@1, {error, Message}} ->
            {before_all_failed, {some, Setup_process@1}, Context, hook_failure(~"before_all", Message)};

        {setup_process_caught, Setup_process@2, Reason} ->
            {before_all_failed, {some, Setup_process@2}, Context, hook_failure(~"before_all", hook_crash_message(Scope, Reason))};

        setup_process_timed_out ->
            {before_all_failed, none, Context, hook_failure(~"before_all", hook_timeout_message(Scope))};

        {setup_process_exited, Reason@1} ->
            {before_all_ran, {some, {setup_process_gone, Scope, Reason@1, [], before_all_hook}}, Context};

        {setup_process_lost, Reason@1} ->
            {before_all_ran, {some, {setup_process_gone, Scope, Reason@1, [], before_all_hook}}, Context}
    end.

-spec run_before_all_chain(parallel_config(), list(binary()), gleam@option:option(dream_test@sandbox:setup_process(group_hook_call(IDU), {ok, IDU} | {error, binary()})), IDU, list(dream_test@types:callback(IDU, {ok, IDU} | {error, binary()}))) -> before_all_result(IDU).
-doc(~" Run the `before_all` hooks of a group in the setup process of the
 group, and stop at the first failure or when the setup process exits. The first
 hook starts the setup process. Each hook gets the default timeout.

 A hook that returns `Error`, crashes or times out is a failure of the
 hook. A setup process that exits, while a hook runs or between two
 hooks, stops the setup. The context is the context after the last
 hook that returned.").
run_before_all_chain(Config, Scope, Setup_process, Context, Hooks) ->
    case Hooks of
        [] ->
            {before_all_ran, alive_setup_process(Scope, Setup_process), Context};

        [Hook | Rest] ->
            before_all_result(Config, Scope, Context, Rest, dream_test@sandbox:run_in_setup_process(Setup_process, erlang:element(3, Config), fun run_group_hook/1, {setup_call, Hook, Context}))
    end.

-spec execute_or_fail_group(execute_node_config(IHO)) -> {collected(), integer(), setup_processes(IHO)}.
-doc(~" Run a child group while the process of each setup around it is alive.
 After one stopped, the group does not start: no hook of it runs, each
 of its tests is `SetupFailed`, and the outermost stopped setup records
 them as not run.").
execute_or_fail_group(Node_config) ->
    case stopped_setup(erlang:element(15, Node_config)) of
        none ->
            execute_node(Node_config);

        {some, Stopped} ->
            fail_after_stop(erlang:element(3, Node_config), erlang:element(4, Node_config), erlang:element(10, Node_config), Stopped, erlang:element(11, Node_config), erlang:element(13, Node_config), erlang:element(12, Node_config), erlang:element(14, Node_config))
    end.

-spec run_child_groups_sequentially(parallel_config(), list(binary()), list(binary()), IGS, list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(dream_test@types:callback(IGS, {ok, IGS} | {error, binary()})), list(dream_test@types:callback(IGS, {ok, nil} | {error, binary()})), list(dream_test@types:node_(IGS)), gleam@option:option(progress_output()), integer(), integer(), collected(), setup_processes(IGS)) -> {collected(), integer(), setup_processes(IGS)}.
run_child_groups_sequentially(Config, Scope, Inherited_tags, Context, Runner_before_each_test, Runner_after_each_test, Before_each_hooks, After_each_hooks, Groups, Progress_output, Total, Completed, Collected, Setup_processes) ->
    case Groups of
        [] ->
            {Collected, Completed, Setup_processes};

        [Group_node | Rest] ->
            Node_config = {execute_node_config, Config, Scope, Inherited_tags, Context, Before_each_hooks, After_each_hooks, Runner_before_each_test, Runner_after_each_test, Group_node, Progress_output, Total, Completed, Collected, refresh_setup_processes(Setup_processes)},
            {Next_collected, Next_completed, Next_setup_processes} = execute_or_fail_group(Node_config),
            run_child_groups_sequentially(Config, Scope, Inherited_tags, Context, Runner_before_each_test, Runner_after_each_test, Before_each_hooks, After_each_hooks, Rest, Progress_output, Total, Next_completed, Next_collected, Next_setup_processes)
    end.

-spec execute_node(execute_node_config(HZG)) -> {collected(), integer(), setup_processes(HZG)}.
execute_node(Executor_input) ->
    {execute_node_config, Config, Scope, Inherited_tags, Context, Inherited_before_each, Inherited_after_each, Runner_before_each_test, Runner_after_each_test, Node, Progress_output, Total, Completed, Base_collected, Setup_processes} = Executor_input,
    case Node of
        {group, Name, Tags, Group_tests} ->
            Group_scope = lists:append(Scope, [Name]),
            Combined_tags = lists:append(Inherited_tags, Tags),
            Empty_hooks = {group_hooks, [], [], [], []},
            {Hooks, Tests, Groups} = collect_tests(Group_tests, Empty_hooks, [], []),
            case run_before_all_chain(Config, Group_scope, none, Context, erlang:element(2, Hooks)) of
                {before_all_failed, Setup_process, Ctx2, Failure} ->
                    Group_results_rev = fail_tests_due_to_before_all(Group_scope, Combined_tags, Tests, Groups, [Failure], []),
                    Completed_after_failures = emit_test_finished_progress_results(Progress_output, Completed, Total, lists:reverse(Group_results_rev)),
                    Hook_failures_rev = finish_group_scope(Config, before_all_scope(Group_scope), alive_setup_process(Group_scope, Setup_process), Ctx2, erlang:element(5, Hooks)),
                    {add_collected({collected, Group_results_rev, Hook_failures_rev}, Base_collected), Completed_after_failures, Setup_processes};

                {before_all_ran, Setup_process@1, Ctx2@1} ->
                    Combined_before_each = lists:append(Inherited_before_each, erlang:element(3, Hooks)),
                    Combined_after_each = lists:append(erlang:element(4, Hooks), Inherited_after_each),
                    Scope_setup_processes = {setup_processes, erlang:element(2, Setup_processes), lists:append(erlang:element(3, Setup_processes), gleam@option:values([Setup_process@1]))},
                    {Group_outcomes_rev, Completed_after_tests, Setup_processes_after_tests} = run_tests_in_group({group_run, Config, gleam@erlang@process:new_subject(), Group_scope, Combined_tags, Ctx2@1, Runner_before_each_test, Runner_after_each_test, Combined_before_each, Combined_after_each, Progress_output, Total, gleam@int:max(erlang:element(2, Config), 1)}, Tests, Completed, Scope_setup_processes),
                    {After_groups, Completed_after_groups, Setup_processes_after_groups} = run_child_groups_sequentially(Config, Group_scope, Combined_tags, Ctx2@1, Runner_before_each_test, Runner_after_each_test, Combined_before_each, Combined_after_each, Groups, Progress_output, Total, Completed_after_tests, collected_from_outcomes_rev(Group_outcomes_rev), Setup_processes_after_tests),
                    {Outer_setup_processes, Own_setup_process} = gleam@list:split(erlang:element(3, Setup_processes_after_groups), erlang:length(erlang:element(3, Setup_processes))),
                    Hook_failures_rev@1 = finish_group_scope(Config, before_all_scope(Group_scope), begin
                        _pipe = gleam@list:first(Own_setup_process),
                        gleam@option:from_result(_pipe)
                    end, Ctx2@1, erlang:element(5, Hooks)),
                    {add_collected({collected, [], Hook_failures_rev@1}, add_collected(After_groups, Base_collected)), Completed_after_groups, {setup_processes, erlang:element(2, Setup_processes_after_groups), Outer_setup_processes}}
            end;

        _ ->
            {Base_collected, Completed, Setup_processes}
    end.

-spec empty_collected() -> collected().
empty_collected() ->
    {collected, [], []}.

-spec run_tree_parallel(parallel_config(), dream_test@types:tree(any())) -> dream_test@types:run_report().
-doc(~" Run a single tree and return results.

 This does **not** drive a reporter.

 ## Example

 ### Run a single tree <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/utils/parallel_direct.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{have_length, or_fail_with, should, succeed}
 import dream_test/parallel
 import dream_test/types
 import dream_test/unit.{describe, it}

 pub fn tests() {
   describe(\"Parallel executor\", [
     it(\"can run a tree and return a report of the results\", fn() {
       let tree =
         types.tree(\"Suite\", Nil, [
           it(\"a\", fn() { Ok(succeed()) }),
           it(\"b\", fn() { Ok(succeed()) }),
         ])

       parallel.run_tree_parallel(parallel.default_config(), tree)
       |> types.report_tests
       |> should
       |> have_length(2)
       |> or_fail_with(\"expected two results\")
     }),
   ])
 }
 ```

 ## Parameters

 - `config`: execution settings (concurrency + default timeout)
 - `tree`: the tree to execute

 ## Returns

 A `types.RunReport` with the `TestResult` of each test, in deterministic
 (declaration) order, and the `after_each` and `after_all` hooks that
 failed, in the order that they ran.").
run_tree_parallel(Config, Tree) ->
    {tree, Initial, Name, Tags, Tests} = Tree,
    Executor_input = {execute_node_config, Config, [], [], Initial, [], [], [], [], {group, Name, Tags, Tests}, none, 0, 0, empty_collected(), {setup_processes, [], []}},
    {Collected, _, _} = execute_node(Executor_input),
    dream_test@types:run_report(lists:reverse(erlang:element(2, Collected)), lists:reverse(erlang:element(3, Collected)), []).

-spec tree_result(run_tree_config(HYJ), {collected(), integer(), setup_processes(HYJ)}) -> run_tree_parallel_with_reporter_result().
tree_result(Config, Ran) ->
    {Collected, Completed, Setup_processes} = Ran,
    {run_tree_parallel_with_reporter_result, lists:reverse(erlang:element(2, Collected)), lists:reverse(erlang:element(3, Collected)), Completed, erlang:element(8, Config), erlang:element(2, Setup_processes)}.

-spec tree_node(run_tree_config(HYC)) -> dream_test@types:node_(HYC).
-doc(~" The top-level group of the tree of a suite.").
tree_node(Config) ->
    {group, erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config)}.

-spec context_setup_stopped(run_tree_config(HZC), setup_processes(HZC), list(binary()), binary()) -> run_tree_parallel_with_reporter_result().
-doc(~" The process of the context setup of a tree stopped before the setup
 returned. No test runs, the run report gets a `SetupStopped` with each
 test in `not_run`, and the teardown does not run: there is no value
 to give it.").
context_setup_stopped(Config, Setup_processes, Scope, Reason) ->
    Stop = {stop, context_setup_hook, Scope, Reason, []},
    Results_rev = fail_group_nodes(erlang:element(3, Config), [], [tree_node(Config)], [not_run_failure(Stop)], []),
    Results = lists:reverse(Results_rev),
    tree_result(Config, {{collected, Results_rev, [{setup_stopped, context_setup_hook, Scope, Reason, full_names(Results)}]}, emit_test_finished_progress_results(progress_output(erlang:element(8, Config), erlang:element(9, Config)), erlang:element(11, Config), erlang:element(10, Config), Results), Setup_processes}).

-spec failed_setup(binary()) -> dream_test@types:assertion_failure().
-doc(~" The failure of each test of a tree whose context setup failed.").
failed_setup(Message) ->
    hook_failure(dream_test@types:setup_hook_name(context_setup_hook), Message).

-spec context_setup_failed(run_tree_config(HYZ), setup_processes(HYZ), dream_test@types:assertion_failure()) -> run_tree_parallel_with_reporter_result().
-doc(~" Each test of a tree whose context setup failed is `SetupFailed` with
 `failure`. The teardown does not run.").
context_setup_failed(Config, Setup_processes, Failure) ->
    Results_rev = fail_group_nodes(erlang:element(3, Config), [], [tree_node(Config)], [Failure], []),
    tree_result(Config, {{collected, Results_rev, []}, emit_test_finished_progress_results(progress_output(erlang:element(8, Config), erlang:element(9, Config)), erlang:element(11, Config), erlang:element(10, Config), lists:reverse(Results_rev)), Setup_processes}).

-spec tree_input(run_tree_config(HYF), HYF, setup_processes(HYF)) -> execute_node_config(HYF).
-doc(~" The executor input for the tree of a suite with its context.").
tree_input(Config, Context, Setup_processes) ->
    {execute_node_config, erlang:element(2, Config), erlang:element(3, Config), [], Context, [], [], erlang:element(12, Config), erlang:element(13, Config), tree_node(Config), progress_output(erlang:element(8, Config), erlang:element(9, Config)), erlang:element(10, Config), erlang:element(11, Config), empty_collected(), Setup_processes}.

-spec run_after_setup(run_tree_config(HYT), setup_processes(HYT), scope_setup_process(HYT), HYT, fun((HYT) -> {ok, nil} | {error, binary()})) -> run_tree_parallel_with_reporter_result().
run_after_setup(Config, Setup_processes, Own, Context, Teardown) ->
    {Collected, Completed, Setup_processes_after} = execute_or_fail_group(tree_input(Config, Context, {setup_processes, erlang:element(2, Setup_processes), [Own]})),
    Hook_failures_rev = finish_group_scope(erlang:element(2, Config), {group_scope, erlang:element(2, Own), scope_hooks(context_setup_hook)}, gleam@option:from_result(gleam@list:first(erlang:element(3, Setup_processes_after))), Context, [{with_input, Teardown}]),
    tree_result(Config, {add_collected({collected, [], Hook_failures_rev}, Collected), Completed, Setup_processes_after}).

-spec start_setup(run_tree_config(HYM), setup_processes(HYM), fun(() -> {ok, HYM} | {error, binary()}), fun((HYM) -> {ok, nil} | {error, binary()})) -> run_tree_parallel_with_reporter_result().
-doc(~" Run the context setup of a tree in a new setup process, then the tests
 with its value, then the teardown in the same setup process.").
start_setup(Config, Setup_processes, Setup, Teardown) ->
    Scope = lists:append(erlang:element(3, Config), [erlang:element(4, Config)]),
    case dream_test@sandbox:run_in_setup_process(none, erlang:element(3, erlang:element(2, Config)), fun run_group_hook/1, {start_call, Setup}) of
        {setup_process_returned, Setup_process, {ok, Context}} ->
            run_after_setup(Config, Setup_processes, {setup_process_alive, Scope, Setup_process, context_setup_hook}, Context, Teardown);

        {setup_process_returned, Setup_process@1, {error, Message}} ->
            dream_test@sandbox:stop_setup_process(Setup_process@1),
            context_setup_failed(Config, Setup_processes, failed_setup(Message));

        {setup_process_caught, Setup_process@2, Reason} ->
            dream_test@sandbox:stop_setup_process(Setup_process@2),
            context_setup_failed(Config, Setup_processes, failed_setup(scope_crash_message(erlang:element(4, scope_hooks(context_setup_hook)), Scope, Reason)));

        setup_process_timed_out ->
            context_setup_failed(Config, Setup_processes, failed_setup(scope_timeout_message(erlang:element(4, scope_hooks(context_setup_hook)), Scope)));

        {setup_process_exited, Reason@1} ->
            context_setup_stopped(Config, Setup_processes, Scope, Reason@1);

        {setup_process_lost, Reason@1} ->
            context_setup_stopped(Config, Setup_processes, Scope, Reason@1)
    end.

-spec run_tree(run_tree_config(any())) -> run_tree_parallel_with_reporter_result().
-doc(~" Run a typed tree inside the groups `groups`, while driving a reporter.

 This is what `run_tree_parallel_with_reporter` does, for a tree that
 can be inside groups. `dream_test/suite` uses it to run each tree of a
 suite: the trees of a suite that `suite.group` put in a group run with
 that group in `groups`.

 ## Parameters

 - `config`: the tree, where it is, and the run around it (see
   `RunTreeConfig`)

 ## Returns

 A `RunTreeParallelWithReporterResult`, as
 `run_tree_parallel_with_reporter` gives it.

 ## Example

 ### Run a tree inside a group <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/parallel/run_tree.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/parallel
 import dream_test/types.{type AssertionResult}
 import dream_test/unit
 import gleam/option.{None}

 fn passes() -> Result(AssertionResult, String) {
   Ok(succeed())
 }

 fn ignore(_text: String) -> Nil {
   Nil
 }

 pub fn run_suite_in_group() -> parallel.RunTreeParallelWithReporterResult {
   parallel.run_tree(
     parallel.RunTreeConfig(
       config: parallel.default_config(),
       groups: [\"all\"],
       name: \"suite\",
       tags: [],
       tests: [unit.it(\"passes\", passes)],
       context: types.FixedContext(Nil),
       progress_reporter: None,
       write: ignore,
       total: 1,
       completed: 0,
       runner_before_each_test: [],
       runner_after_each_test: [],
       outer_setups: [],
     ),
   )
 }
 ```").
run_tree(Config) ->
    Setup_processes = refresh_setup_processes({setup_processes, erlang:element(14, Config), []}),
    case {erlang:element(7, Config), stopped_setup(Setup_processes)} of
        {{fixed_context, Value}, _} ->
            tree_result(Config, execute_or_fail_group(tree_input(Config, Value, Setup_processes)));

        {{context_from_setup, _, _}, {some, Stopped}} ->
            tree_result(Config, fail_after_stop(erlang:element(3, Config), [], tree_node(Config), Stopped, progress_output(erlang:element(8, Config), erlang:element(9, Config)), erlang:element(11, Config), erlang:element(10, Config), empty_collected()));

        {{context_from_setup, Setup, Teardown}, none} ->
            start_setup(Config, Setup_processes, Setup, Teardown)
    end.

-spec run_tree_parallel_with_reporter(run_tree_parallel_with_reporter_config(any())) -> run_tree_parallel_with_reporter_result().
-doc(~" Run a single tree while driving a reporter.

 This is used by `dream_test/runner` internally.

 - `total` is the total number of tests across all suites in the run
 - `completed` is how many tests have already completed before this tree

 ## Example

 ### Run a tree and get its results <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/parallel/run_tree_parallel_with_reporter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/parallel
 import dream_test/types.{type TestResult, type Tree}
 import dream_test/unit.{it}
 import gleam/option.{None}

 pub fn tree() -> Tree(Nil) {
   types.tree(\"suite\", Nil, [
     it(\"passes\", fn() { Ok(succeed()) }),
   ])
 }

 fn ignore(_text: String) -> Nil {
   Nil
 }

 pub fn main() -> List(TestResult) {
   let total = 1
   let completed = 0
   let parallel_result =
     parallel.run_tree_parallel_with_reporter(
       parallel.RunTreeParallelWithReporterConfig(
         config: parallel.default_config(),
         tree: tree(),
         progress_reporter: None,
         write: ignore,
         total: total,
         completed: completed,
         runner_before_each_test: [],
         runner_after_each_test: [],
         outer_setups: [],
       ),
     )
   let parallel.RunTreeParallelWithReporterResult(
     results: results,
     hook_failures: _hook_failures,
     completed: _completed_after_suite,
     progress_reporter: _progress_reporter,
     outer_setups: _outer_setups,
   ) = parallel_result
   results
 }
 ```

 ## Parameters

 - `config`: execution settings for this tree
 - `tree`: the tree to execute
 - `progress_reporter`: optional progress reporter state (typically `Some(progress.new())`)
 - `write`: output sink for any progress output (typically `io.print`)
 - `total`: total number of tests in the overall run (across all suites)
 - `completed`: number of tests already completed before this tree starts
 - `runner_before_each_test` and `runner_after_each_test`: hooks that run
   around each test, outside its `before_each` and `after_each` hooks.
   They get the `TestInfo` of the test, not its context
 - `outer_setups`: the setups around the suite that keep their
   resources alive in a process, outermost first. After the process of
   one stopped, no test or hook of the suite starts (see `OuterSetup`)

 ## Returns

 A `RunTreeParallelWithReporterResult` containing:
 - `results`: this tree’s results, in deterministic (declaration) order
 - `hook_failures`: this tree’s `after_each`, `after_each_test` and
   `after_all` hooks that failed, in the order that they ran
 - `completed`: updated completed count after driving `TestFinished` events
 - `progress_reporter`: progress reporter state (unchanged for the built-in progress reporter)
 - `outer_setups`: the outer setups as the executor saw them last; a
   setup whose process stopped is `SetupStopped`").
run_tree_parallel_with_reporter(Config) ->
    {tree, Initial, Name, Tags, Tests} = erlang:element(3, Config),
    run_tree({run_tree_config, erlang:element(2, Config), [], Name, Tags, Tests, {fixed_context, Initial}, erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config)}).

