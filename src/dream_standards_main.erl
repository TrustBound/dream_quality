%%% The process entrypoint for `gleam run -m dream_standards`. Reads the
%%% plain arguments, runs the CLI, prints the output, and halts with the
%%% exit code the run decided: 0 clean, 1 offenses, 2 config, I/O or parse
%%% failure.

-module(dream_standards_main).
-export([main/0]).

main() ->
    Args = [unicode:characters_to_binary(Charlist)
            || Charlist <- init:get_plain_arguments()],
    {'cli_outcome', ExitCode, Output} = 'dream_standards@cli':run(Args),
    case Output of
        "" ->
            ok;
        _ ->
            io:format("~s~n", [Output])
    end,
    erlang:halt(ExitCode).
