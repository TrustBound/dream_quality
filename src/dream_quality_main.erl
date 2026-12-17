%%% The process entrypoint for `gleam run -m dream_quality`, and for a
%%% package's own `main` through `command.run_command`. Reads the plain arguments,
%%% runs `init` or the CLI with the rules, prints the output, and halts with
%%% the exit code the run decided: 0 clean, 1 problems, 2 config, I/O or parse
%%% failure.

-module(dream_quality_main).
-export([main/0, run_command/1, get_cwd/0]).

%% The process's current directory as a binary: the Erlang file module
%% hands back a charlist, and the tool's paths are binaries.
get_cwd() ->
    {ok, Cwd} = file:get_cwd(),
    list_to_binary(Cwd).

%% `gleam run -m dream_quality`: the word init writes the first standards
%% of a package. Any other line runs the command with no rule that checks
%% the code, which says how to add one.
main() ->
    case get_arguments() of
        [<<"init">> | Rest] ->
            finish('dream_quality@internal@cli@init':run_init(Rest, <<".">>));
        _ ->
            run_command('dream_quality@standards':create_standards())
    end.

%% The command with the standards that the caller gives, for a package with
%% rules of its own.
run_command(Standards) ->
    finish('dream_quality@internal@cli@command_line':run_with(get_arguments(), Standards)).

get_arguments() ->
    [unicode:characters_to_binary(Charlist)
     || Charlist <- init:get_plain_arguments()].

%% Prints the output of a run and halts with its exit code.
finish({'cli_outcome', ExitCode, Output}) ->
    %% The Gleam strings are raw UTF-8 bytes. The user group's default
    %% encoding re-encodes them on the way out, so the group speaks latin1
    %% and the bytes go out exactly as the tool produced them.
    io:setopts([{encoding, latin1}]),
    case Output of
        %% Gleam strings are binaries: the empty output is <<>>, not "" —
        %% in Erlang "" is the empty list and would never match.
        <<>> ->
            ok;
        _ ->
            io:format("~s~n", [Output])
    end,
    %% The output always ends in ~n, which line-flushes the group, so the
    %% port has the bytes before halting discards anything left.
    erlang:halt(ExitCode).
