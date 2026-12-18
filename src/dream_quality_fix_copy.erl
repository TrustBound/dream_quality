%%% The copy that `fix` makes of a package is large, so no run leaves it
%%% behind. The run removes its copy when it ends, when it crashes, and when
%%% the system stops the program with TERM. KILL, and Ctrl-C with abort
%%% in the break menu of Erlang, end the program with no code run, so at its
%%% start each run also removes the copies of earlier runs whose program no
%%% longer runs.

-module(dream_quality_fix_copy).
-behaviour(gen_event).
-include_lib("kernel/include/file.hrl").
-export([with_copy/2, remove_stale_copies/0]).
-export([init/1, handle_event/2, handle_call/2, handle_info/2, terminate/2,
         code_change/3]).

%% Runs Run, then removes the folder. While Run runs, a handler of the
%% signals of the system removes the folder on TERM and stops the program
%% with 143, the exit code of a program that TERM stopped.
with_copy(Folder, Run) ->
    Handler = {?MODULE, make_ref()},
    Added = gen_event:add_handler(erl_signal_server, Handler, Folder),
    try
        Run()
    after
        remove(Folder),
        remove_handler(Added, Handler)
    end.

remove_handler(ok, Handler) ->
    gen_event:delete_handler(erl_signal_server, Handler, []);
remove_handler(_, _) ->
    ok.

%% Removes each folder of the temporary folder that has the name of a copy,
%% dream_quality_fix_<process>_<number>, when no program runs with that
%% process number. A link is never followed, and a name of another form is
%% never touched. When `ps` cannot say, the copy stays.
remove_stale_copies() ->
    Base = os:getenv("TMPDIR", "/tmp"),
    case file:list_dir(Base) of
        {ok, Names} ->
            lists:foreach(fun(Name) -> remove_if_stale(Base, Name) end, Names);
        {error, _} ->
            ok
    end,
    nil.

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

get_copy_process(Name) ->
    Own = os:getpid(),
    case re:run(Name, "^dream_quality_fix_([0-9]+)_[0-9]+$",
                [{capture, all_but_first, list}]) of
        {match, [Own]} -> error;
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

handle_event(sigterm, Folder) ->
    remove(Folder),
    erlang:halt(143);
handle_event(_, Folder) ->
    {ok, Folder}.

handle_call(_, Folder) ->
    {ok, ok, Folder}.

handle_info(_, Folder) ->
    {ok, Folder}.

terminate(_, _) ->
    ok.

code_change(_, Folder, _) ->
    {ok, Folder}.
