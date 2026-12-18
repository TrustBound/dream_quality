%%% A watch on a command that a test runs in a new BEAM. When the command
%%% still runs after the given time, the watch prints what still runs: each
%%% process that this test run started, with its age and its command line,
%%% and each copy folder of `fix` in the temporary folder. It changes no
%%% outcome: the limit of the test still decides.

-module(stall_watch_ffi).
-export([start_watch/2, stop_watch/1]).
%% The process of the watch, which spawn/3 starts by its name.
-export([wait/3]).

%% Starts the watch. Label names the command in the report.
start_watch(Milliseconds, Label) ->
    spawn(?MODULE, wait, [Milliseconds, Label, self()]).

%% Stops the watch, so it prints nothing.
stop_watch(Watch) ->
    Watch ! stop,
    nil.

wait(Milliseconds, Label, Test) ->
    receive
        stop -> ok
    after Milliseconds ->
        io:format(standard_error, "~ts", [format_report(Milliseconds, Label, Test)])
    end.

format_report(Milliseconds, Label, Test) ->
    Lines = [
        io_lib:format("~nstall watch: ~ts still runs after ~b ms~n", [Label, Milliseconds]),
        io_lib:format("where the test waits: ~p~n", [erlang:process_info(Test, current_stacktrace)]),
        io_lib:format("locks of global on this node: ~p~n", [get_global_locks()]),
        [io_lib:format("where holder ~p waits: ~p~n", [Holder, erlang:process_info(Holder, current_stacktrace)])
         || Holder <- get_lock_holders()],
        "processes of this test run (pid ppid age command):\n",
        [["  ", Line, "\n"] || Line <- get_descendants(os:getpid())],
        "copy folders of fix in the temporary folder:\n",
        [["  ", Line, "\n"] || Line <- get_copy_folders()]
    ],
    unicode:characters_to_binary(Lines).

%% The locks that global holds on this node: the resource, and each
%% process that holds it.
get_global_locks() ->
    case ets:info(global_locks) of
        undefined -> [];
        _ -> ets:tab2list(global_locks)
    end.

%% Each process that holds a lock of global on this node.
get_lock_holders() ->
    lists:usort([Pid || {_Resource, _Requester, Holders} <- get_global_locks(),
                        Holder <- Holders, Pid <- [element(1, Holder)], is_pid(Pid)]).

%% Each process below Root, found through the parent of each process.
get_descendants(Root) ->
    Rows = [parse_row(Line)
            || Line <- string:lexemes(os:cmd("ps -A -o pid=,ppid=,etime=,command="), "\n")],
    collect_below([Root], [Row || {ok, Row} <- Rows], []).

parse_row(Line) ->
    case string:lexemes(Line, " ") of
        [Pid, Parent, Age | Command] -> {ok, {Pid, Parent, Age, lists:join(" ", Command)}};
        _ -> error
    end.

collect_below([], _Rows, Found) ->
    lists:reverse(Found);
collect_below([Parent | Rest], Rows, Found) ->
    Children = [Row || {_, P, _, _} = Row <- Rows, P =:= Parent],
    Lines = [io_lib:format("~ts ~ts ~ts ~ts", [Pid, P, Age, Command])
             || {Pid, P, Age, Command} <- Children],
    collect_below(Rest ++ [Pid || {Pid, _, _, _} <- Children], Rows, lists:reverse(Lines) ++ Found).

%% Each dream_quality_fix_ entry of the temporary folder, with how many
%% files it holds.
get_copy_folders() ->
    Base = os:getenv("TMPDIR", "/tmp"),
    case file:list_dir(Base) of
        {ok, Names} ->
            [io_lib:format("~ts: ~ts files", [Name, string:trim(os:cmd("find '" ++ filename:join(Base, Name) ++ "' | wc -l"))])
             || Name <- lists:sort(Names), lists:prefix("dream_quality_fix_", Name)];
        {error, Reason} ->
            [io_lib:format("cannot list ~ts: ~p", [Base, Reason])]
    end.
