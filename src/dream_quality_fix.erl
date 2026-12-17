%%% What the command `fix` needs from the system: a folder for the copy of
%%% the package, a program that runs in a folder, and the compiled code of
%%% a package in a form that does not depend on lines or on the order of
%%% the definitions.

-module(dream_quality_fix).
-export([run_program/3, get_temp_folder/0, get_compiled_code/1]).

%% Runs a program found on the PATH in the folder, and gives its exit code
%% and its output, with the errors in the output. env finds the program, and
%% exits with 127 when the PATH has none.
run_program(Program, Arguments, Folder) ->
    Port = open_port({spawn_executable, "/usr/bin/env"},
                     [{args, [Program | Arguments]}, {cd, Folder}, exit_status,
                      binary, stderr_to_stdout, hide]),
    collect(Port, []).

collect(Port, Parts) ->
    receive
        {Port, {data, Data}} ->
            collect(Port, [Data | Parts]);
        {Port, {exit_status, Status}} ->
            {Status, iolist_to_binary(lists:reverse(Parts))}
    end.

%% A path in the folder for temporary files that no other run uses.
get_temp_folder() ->
    Base = os:getenv("TMPDIR", "/tmp"),
    Name = io_lib:format("dream_quality_fix_~s_~b",
                         [os:getpid(), erlang:unique_integer([positive])]),
    unicode:characters_to_binary(filename:join(Base, lists:flatten(Name))).

%% For each compiled module of the folder, its name and a hash of its code.
%% Each line is 0, the names of an export are sorted, and the forms are
%% sorted, so that moving a definition gives the same hash. The doc and the
%% spec of a function stay with the function.
get_compiled_code(Folder) ->
    Files = filelib:wildcard(binary_to_list(Folder) ++ "/*.abstr"),
    lists:sort([{unicode:characters_to_binary(filename:basename(File, ".abstr")),
                 get_code_hash(File)}
                || File <- Files]).

get_code_hash(File) ->
    {ok, Binary} = file:read_file(File),
    Forms = [erl_parse:map_anno(fun(_) -> erl_anno:new(0) end, Form)
             || Form <- binary_to_term(Binary)],
    Grouped = group_forms(Forms, [], []),
    binary:encode_hex(erlang:md5(term_to_binary(lists:sort(Grouped)))).

group_forms([], Waiting, Done) ->
    [{waiting, lists:sort(Waiting)} | Done];
group_forms([{attribute, _, Kind, _} = Form | Rest], Waiting, Done)
  when Kind =:= doc; Kind =:= spec ->
    group_forms(Rest, [Form | Waiting], Done);
group_forms([{attribute, _, file, _} | Rest], Waiting, Done) ->
    group_forms(Rest, Waiting, Done);
group_forms([{function, _, _, _, _} = Form | Rest], Waiting, Done) ->
    group_forms(Rest, [], [{Form, lists:sort(Waiting)} | Done]);
group_forms([{attribute, Anno, Kind, Names} | Rest], Waiting, Done)
  when Kind =:= export; Kind =:= export_type ->
    group_forms(Rest, Waiting, [{attribute, Anno, Kind, lists:sort(Names)} | Done]);
group_forms([Form | Rest], Waiting, Done) ->
    group_forms(Rest, Waiting, [Form | Done]).
