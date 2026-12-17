%%% The process entrypoint for `gleam run -m dream_standards`, and for a
%%% package's own `main` through `cli.run_command`. Reads the plain arguments,
%%% runs the CLI with the rules, prints the output, and halts with the
%%% exit code the run decided: 0 clean, 1 offenses, 2 config, I/O or parse
%%% failure.

-module(dream_standards_main).
-export([main/0, run_command/1, get_cwd/0]).

%% The process's current directory as a binary: the Erlang file module
%% hands back a charlist, and the tool's paths are binaries.
get_cwd() ->
    {ok, Cwd} = file:get_cwd(),
    list_to_binary(Cwd).

main() ->
    run_command('dream_standards@standards':create_standards(
        dream_standards:default_rules())).

%% The command with the standards that the caller gives, for a package with
%% rules of its own.
run_command(Standards) ->
    Args = [unicode:characters_to_binary(Charlist)
            || Charlist <- init:get_plain_arguments()],
    {'cli_outcome', ExitCode, Output} =
        'dream_standards@cli':run_with(Args, Standards),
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
