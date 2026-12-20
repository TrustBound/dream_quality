%%% What the command `fix` needs from the system: a folder for the copy of
%%% the package, a program that runs in a folder, and the compiled code of
%%% a package in a form that does not depend on lines or on the order of
%%% the definitions.

-module(dream_quality_fix).
-export([run_program/3, get_temporary_folder/0, get_compiled_code/1,
         keep_slug_characters/1, drop_terminal_codes/1]).

%% Runs a program found on the PATH in the folder, and gives its exit code
%% and its output, with the errors in the output. env finds the program, and
%% exits with 127 when the PATH has none.
%%
%% The program runs without the variables that tell Git which repository
%% to use, such as GIT_DIR and GIT_INDEX_FILE. Git sets them for a hook,
%% and with GIT_DIR and no GIT_WORK_TREE, Git takes the current folder as
%% the root of the repository. Without them, Git finds the repository of
%% the folder, as it does when a person runs the command. `gleam` runs Git
%% too, for a dependency with a Git address.
run_program(Program, Arguments, Folder) ->
    Port = open_port({spawn_executable, "/usr/bin/env"},
                     [{args, [Program | Arguments]}, {cd, Folder},
                      {env, without_git_variables()}, exit_status,
                      binary, stderr_to_stdout, hide]),
    collect(Port, []).

%% The variables that `git rev-parse --local-env-vars` lists, each one
%% set to be removed. Git is asked one time for each run: the list
%% depends only on the version of Git, and the run keeps it. Programs of
%% a run can start at the same time, so the first question holds a lock,
%% and the others wait for its answer. With no Git, the list is empty, and
%% the run asks again at the next program, because Git can be on the PATH
%% by then.
without_git_variables() ->
    global:trans({{?MODULE, git_variables}, self()}, fun get_git_variables/0, [node()]).

get_git_variables() ->
    case persistent_term:get({?MODULE, git_variables}, []) of
        [] -> keep_git_variables(read_git_variables());
        Variables -> Variables
    end.

read_git_variables() ->
    Output = os:cmd("git rev-parse --local-env-vars 2>/dev/null"),
    [{Name, false} || Name <- string:lexemes(Output, "\n"), is_git_variable(Name)].

keep_git_variables([]) ->
    [];
keep_git_variables(Variables) ->
    persistent_term:put({?MODULE, git_variables}, Variables),
    Variables.

is_git_variable(Name) ->
    lists:prefix("GIT_", Name) andalso lists:all(fun is_variable_character/1, Name).

is_variable_character(Character) ->
    (Character >= $A andalso Character =< $Z) orelse Character =:= $_.

collect(Port, Parts) ->
    receive
        {Port, {data, Data}} ->
            collect(Port, [Data | Parts]);
        {Port, {exit_status, Status}} ->
            {Status, iolist_to_binary(lists:reverse(Parts))}
    end.

%% A path in the folder for temporary files that no other run uses.
get_temporary_folder() ->
    Base = os:getenv("TMPDIR", "/tmp"),
    Name = io_lib:format("dream_quality_fix_~s_~b",
                         [os:getpid(), erlang:unique_integer([positive])]),
    unicode:characters_to_binary(filename:join(Base, lists:flatten(Name))).

%% For each compiled module of the folder, its name and a hash of its code.
%% Each line is 0, the names of an export are sorted, and the forms are
%% sorted, so that moving a definition gives the same hash. The doc and the
%% spec of a function stay with the function. The compiler numbers the
%% type variables in the order that it infers the types, so a change in one
%% module can give another module new names. Each form gets the names V1,
%% V2 and on, in the order of their first place in the form: the same
%% variables keep the same meaning. The error of a crash, a map with the
%% key gleam_error, holds the place of the code in the source: its line
%% and its byte offsets. A fix that moves code or makes an import longer
%% moves them, as it moves the lines, so each one is 0.
get_compiled_code(Folder) ->
    Files = filelib:wildcard(binary_to_list(Folder) ++ "/*.abstr"),
    lists:sort([{unicode:characters_to_binary(filename:basename(File, ".abstr")),
                 get_code_hash(File)}
                || File <- Files]).

get_code_hash(File) ->
    {ok, Binary} = file:read_file(File),
    Forms = [rename_variables(drop_places(erl_parse:map_anno(fun zero_anno/1, Form), false))
             || Form <- binary_to_term(Binary)],
    Grouped = group_forms(Forms, [], []),
    binary:encode_hex(erlang:md5(term_to_binary(lists:sort(Grouped)))).

%% The place of each form is 0, so a moved line gives the same code.
zero_anno(_Anno) ->
    erl_anno:new(0).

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

rename_variables(Form) ->
    {Renamed, _} = rename_term(Form, #{}),
    Renamed.

rename_term({var, Anno, Name}, Names) when Name =/= '_' ->
    case Names of
        #{Name := New} ->
            {{var, Anno, New}, Names};
        _ ->
            New = list_to_atom("V" ++ integer_to_list(map_size(Names) + 1)),
            {{var, Anno, New}, Names#{Name => New}}
    end;
rename_term(Tuple, Names) when is_tuple(Tuple) ->
    {List, Next} = rename_term(tuple_to_list(Tuple), Names),
    {list_to_tuple(List), Next};
rename_term([Head | Rest], Names) ->
    {NewHead, AfterHead} = rename_term(Head, Names),
    {NewRest, AfterRest} = rename_term(Rest, AfterHead),
    {[NewHead | NewRest], AfterRest};
rename_term(Other, Names) ->
    {Other, Names}.

%% Each place of the source in the error of a crash becomes 0. In is true
%% inside a map with the key gleam_error, and in the maps that it holds.
drop_places({map, Anno, Fields}, In) ->
    InError = In orelse [Key || {map_field_assoc, _, {atom, _, gleam_error} = Key, _} <- Fields] =/= [],
    {map, Anno, [drop_places(Field, InError) || Field <- Fields]};
drop_places({map_field_assoc, Anno, {atom, _, Key} = Name, {integer, IntAnno, _}}, true)
  when Key =:= line; Key =:= start; Key =:= 'end';
       Key =:= pattern_start; Key =:= pattern_end;
       Key =:= expression_start; Key =:= expression_end ->
    {map_field_assoc, Anno, Name, {integer, IntAnno, 0}};
drop_places(Tuple, In) when is_tuple(Tuple) ->
    list_to_tuple(drop_places(tuple_to_list(Tuple), In));
drop_places(List, In) when is_list(List) ->
    [drop_places(Item, In) || Item <- List];
drop_places(Other, _) ->
    Other.

%% Removes each character that is not a letter, a combining mark, a decimal
%% digit, an underscore, a space or a hyphen, in any script: the rule of the
%% anchors that GitHub makes for headings.
keep_slug_characters(Text) ->
    re:replace(
        Text,
        <<"[^\\p{L}\\p{M}\\p{Nd}_ -]">>,
        <<>>,
        [global, unicode, ucp, {return, binary}]
    ).

%% The text without the codes that color or move the text of a terminal:
%% each sequence of ESC, [, parameter bytes, intermediate bytes and one
%% final byte, as ECMA-48 writes a control sequence.
drop_terminal_codes(Text) ->
    re:replace(
        Text,
        <<"\e\\[[0-?]*[ -/]*[@-~]">>,
        <<>>,
        [global, unicode, {return, binary}]
    ).
