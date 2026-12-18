%%% The parts of the process of the command that Gleam has no function for:
%%% the plain arguments, the folder of the process, and the output as raw
%%% bytes. `dream_quality/internal/cli/program` runs the command, and halts.

-module(dream_quality_main).
-export([get_arguments/0, get_current_folder/0, print_output/1]).

%% The process's current directory as a binary: the Erlang file module
%% hands back a charlist, and the tool's paths are binaries.
get_current_folder() ->
    {ok, Cwd} = file:get_cwd(),
    list_to_binary(Cwd).

%% The plain arguments of the program, as Gleam strings.
get_arguments() ->
    [unicode:characters_to_binary(Charlist)
     || Charlist <- init:get_plain_arguments()].

%% Prints the output of a run, with a line break, unless it is empty.
print_output(Output) ->
    %% The Gleam strings are raw UTF-8 bytes. The user group's default
    %% encoding re-encodes them on the way out, so the group speaks latin1
    %% and the bytes go out exactly as the tool produced them.
    io:setopts([{encoding, latin1}]),
    case Output of
        %% Gleam strings are binaries: the empty output is <<>>, not "" —
        %% in Erlang "" is the empty list and would never match.
        <<>> ->
            nil;
        _ ->
            %% The output ends in ~n, which line-flushes the group, so the
            %% port has the bytes before the halt discards anything left.
            io:format("~s~n", [Output]),
            nil
    end.
