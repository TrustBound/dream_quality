%%% The copy that `fix` makes of a package is large, so no run leaves it
%%% behind. The run removes its copy when it ends, when it crashes, and when
%%% the system stops the program with TERM. KILL, and Ctrl-C with abort
%%% in the break menu of Erlang, end the program with no code run, so at its
%%% start each run also removes the copies of earlier runs whose program no
%%% longer runs.

-module(dream_quality_fix_copy).
-include_lib("kernel/include/file.hrl").
-export([with_copy/2, remove_stale_copies/0]).
%% The handler of the signals of the system. It never gets a call, so it has
%% only the two functions that gen_event uses for a handler that gets none.
-export([init/1, handle_event/2]).

%% Runs Run, then removes the folder. While Run runs, a handler of the
%% signals of the system removes the folder on TERM and on QUIT, and stops
%% the program with 143 or 131, the exit codes of a program that TERM or
%% QUIT stopped. USR1 ends the program with a crash dump of Erlang, and the
%% next run removes the folder.
with_copy(Folder, Run) ->
    Handler = {?MODULE, make_ref()},
    _ = gen_event:add_handler(erl_signal_server, Handler, Folder),
    try
        Run()
    after
        remove(Folder),
        gen_event:delete_handler(erl_signal_server, Handler, [])
    end.

%% Removes each folder of the temporary folder that has the name of a copy,
%% dream_quality_fix_<process>_<number>, when no program runs with that
%% process number. A link is never followed, and a name of another form is
%% never touched. When `ps` cannot say, the copy stays.
remove_stale_copies() ->
    Base = os:getenv("TMPDIR", "/tmp"),
    case file:list_dir(Base) of
        {ok, Names} ->
            remove_stale_names(Base, Names);
        {error, _} ->
            ok
    end,
    nil.

remove_stale_names(_Base, []) ->
    ok;
remove_stale_names(Base, [Name | Rest]) ->
    remove_if_stale(Base, Name),
    remove_stale_names(Base, Rest).

remove_if_stale(Base, Name) ->
    Path = filename:join(Base, Name),
    case get_copy_process(Name) of
        {ok, Process} ->
            case is_folder(Path) andalso not is_running(Process) of
                true -> remove(Path);
                false -> ok
            end;
        error ->
            ok
    end.

%% The process of this run runs, so its own copies always stay.
get_copy_process(Name) ->
    case re:run(Name, "^dream_quality_fix_([0-9]+)_[0-9]+$",
                [{capture, all_but_first, list}]) of
        {match, [Process]} -> {ok, Process};
        nomatch -> error
    end.

is_folder(Path) ->
    case file:read_link_info(Path) of
        {ok, #file_info{type = directory}} -> true;
        _ -> false
    end.

%% `ps -p` prints the number of a running process and nothing for another.
%% With no `ps`, the shell prints an error, which counts as running.
is_running(Process) ->
    os:cmd("ps -p " ++ Process ++ " -o pid= 2>&1") =/= "".

remove(Folder) ->
    _ = file:del_dir_r(Folder),
    ok.

init(Folder) ->
    {ok, Folder}.

%% Only TERM and QUIT reach the handler, the two signals of Erlang that
%% stop the program and leave no other file. The tool asks for no other
%% signal, so the handler takes no other.
handle_event(sigterm, Folder) ->
    stop(Folder, 143);
handle_event(sigquit, Folder) ->
    stop(Folder, 131).

stop(Folder, Code) ->
    remove(Folder),
    erlang:halt(Code).
