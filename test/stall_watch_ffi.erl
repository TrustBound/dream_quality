%%% A watch on a command that a test runs in a new BEAM. When the command
%%% still runs after the given time, the watch prints what still runs: each
%%% process that this test run started, with its age and its command line,
%%% and each copy folder of `fix` in the temporary folder. It changes no
%%% outcome: the limit of the test still decides.

-module(stall_watch_ffi).
-include_lib("kernel/include/file.hrl").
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
        %% If the child launcher stalls, even ps waits for it. Record
        %% the local evidence before asking for another OS process.
        print_report(format_local_report(Milliseconds, Label, Test)),
        print_report([
            "copy folders of fix in the temporary folder:\n",
            [["  ", Line, "\n"] || Line <- get_copy_folders()]
        ]),
        print_report([
            "processes of this test run (pid ppid age command):\n",
            [["  ", Line, "\n"] || Line <- get_descendants(os:getpid())]
        ])
    end.

print_report(Lines) ->
    io:format(standard_error, "~ts", [unicode:characters_to_binary(Lines)]).

format_local_report(Milliseconds, Label, Test) ->
    Locks = get_global_locks(),
    [
        io_lib:format("~nstall watch: ~ts still runs after ~b ms~n", [Label, Milliseconds]),
        io_lib:format("where the test waits: ~p~n", [erlang:process_info(Test, current_stacktrace)]),
        io_lib:format("locks of global on this node: ~p~n", [Locks]),
        [io_lib:format("where holder ~p waits: ~p~n", [Holder, erlang:process_info(Holder, current_stacktrace)])
         || Holder <- get_lock_holders(Locks), node(Holder) =:= node()],
        [io_lib:format("port ~p of ~p, OS pid ~p~n", [Port, Owner, Pid])
         || Port <- erlang:ports(),
            {os_pid, Pid} <- [erlang:port_info(Port, os_pid)], is_integer(Pid),
            {connected, Owner} <- [erlang:port_info(Port, connected)]]
    ].

%% The locks that global holds on this node: the resource, and each
%% process that holds it.
get_global_locks() ->
    case ets:info(global_locks) of
        undefined -> [];
        _ -> ets:tab2list(global_locks)
    end.

%% Each process that holds a lock of global on this node.
get_lock_holders(Locks) ->
    lists:usort([Pid || {_Resource, _Requester, Holders} <- Locks,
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
            [format_entry(Base, Name)
             || Name <- lists:sort(Names), lists:prefix("dream_quality_fix_", Name)];
        {error, Reason} ->
            [io_lib:format("cannot list ~ts: ~p", [Base, Reason])]
    end.

%% A directory name is data, even if it contains a quote. Count the
%% directory itself and its entries as find did, without following links.
format_entry(Base, Name) ->
    case count_entries(filename:join(Base, Name)) of
        {ok, Count} -> io_lib:format("~ts: ~b files", [Name, Count]);
        {error, Reason} -> io_lib:format("cannot count ~ts: ~p", [Name, Reason])
    end.

count_entries(Path) ->
    case file:read_link_info(Path) of
        {ok, #file_info{type = directory}} ->
            case file:list_dir(Path) of
                {ok, Names} -> count_children(Path, Names, 1);
                Error -> Error
            end;
        {ok, _} -> {ok, 1};
        Error -> Error
    end.

count_children(_, [], Count) -> {ok, Count};
count_children(Path, [Name | Rest], Count) ->
    case count_entries(filename:join(Path, Name)) of
        {ok, ChildCount} -> count_children(Path, Rest, Count + ChildCount);
        Error -> Error
    end.
