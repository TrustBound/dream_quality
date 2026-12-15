-module(dream_test@internal@only).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([shell_quote/1, parse_path/1, parse_arguments/1, path/1, command/1, selects/2, check_paths/2, checked_paths/2]).
-export_type([only_path/0]).
-moduledoc(false).

-type only_path() :: {only_path, binary(), list(binary())}.

-spec is_special_in_double_quotes(binary()) -> boolean().
-doc(false).
is_special_in_double_quotes(Character) ->
    gleam@list:contains([~"\"", ~"$", ~"`", ~"\\", ~"!"], Character).

-spec shell_quote(binary()) -> binary().
-doc(false).
shell_quote(Text) ->
    case gleam@list:any(gleam@string:to_graphemes(Text), fun is_special_in_double_quotes/1) of
        true ->
            <<<<"'"/utf8, (gleam@string:replace(Text, ~"'", ~"'\\''"))/binary>>/binary, "'"/utf8>>;

        false ->
            <<<<"\""/utf8, Text/binary>>/binary, "\""/utf8>>
    end.

-spec escape_error(binary()) -> binary().
-doc(false).
escape_error(Text) ->
    <<<<<<<<"\n--only path is not correct: "/utf8, (shell_quote(Text))/binary>>/binary, "\n"/utf8>>/binary, "  Reason: a \\ in a path must come before a / or a \\.\n"/utf8>>/binary, "  Fix: write a / in a name as \\/, and a \\ in a name as \\\\.\n\n"/utf8>>.

-spec parse_names(binary(), list(binary()), binary(), list(binary())) -> {ok, list(binary())} | {error, binary()}.
-doc(false).
parse_names(Text, Characters, Name, Names_rev) ->
    case Characters of
        [] ->
            {ok, lists:reverse([Name | Names_rev])};

        [~"\\", ~"/" | Rest] ->
            parse_names(Text, Rest, <<Name/binary, "/"/utf8>>, Names_rev);

        [~"\\", ~"\\" | Rest@1] ->
            parse_names(Text, Rest@1, <<Name/binary, "\\"/utf8>>, Names_rev);

        [~"\\" | _] ->
            {error, escape_error(Text)};

        [~"/" | Rest@2] ->
            parse_names(Text, Rest@2, ~"", [Name | Names_rev]);

        [Character | Rest@3] ->
            parse_names(Text, Rest@3, <<Name/binary, Character/binary>>, Names_rev)
    end.

-spec missing_path_error(binary()) -> binary().
-doc(false).
missing_path_error(Reason) ->
    <<<<<<<<<<<<"\n--only needs a path\n"/utf8, "  "/utf8>>/binary, Reason/binary>>/binary, "\n"/utf8>>/binary, "  Fix: put the path of a test, a group or a suite after --only, for example: "/utf8>>/binary, "gleam test -- --only \"Suite/group/test\""/utf8>>/binary, "\n\n"/utf8>>.

-spec parse_path(binary()) -> {ok, list(binary())} | {error, binary()}.
-doc(false).
parse_path(Text) ->
    case Text of
        ~"" ->
            {error, missing_path_error(~"The path after --only is empty.")};

        _ ->
            parse_names(Text, gleam@string:to_graphemes(Text), ~"", [])
    end.

-spec add_parsed_path(binary(), {ok, list(binary())} | {error, binary()}, list(binary()), list(only_path())) -> {ok, list(only_path())} | {error, binary()}.
-doc(false).
add_parsed_path(Text, Parsed, Rest, Paths_rev) ->
    case Parsed of
        {ok, Names} ->
            parse_arguments_loop(Rest, [{only_path, Text, Names} | Paths_rev]);

        {error, Error} ->
            {error, Error}
    end.

-spec parse_arguments_loop(list(binary()), list(only_path())) -> {ok, list(only_path())} | {error, binary()}.
-doc(false).
parse_arguments_loop(Arguments, Paths_rev) ->
    case Arguments of
        [] ->
            {ok, lists:reverse(Paths_rev)};

        [~"--only"] ->
            {error, missing_path_error(~"The command line ends after --only.")};

        [~"--only", Text | Rest] ->
            add_parsed_path(Text, parse_path(Text), Rest, Paths_rev);

        [_ | Rest@1] ->
            parse_arguments_loop(Rest@1, Paths_rev)
    end.

-spec parse_arguments(list(binary())) -> {ok, list(only_path())} | {error, binary()}.
-doc(false).
parse_arguments(Arguments) ->
    parse_arguments_loop(Arguments, []).

-spec escape_name(binary()) -> binary().
-doc(false).
escape_name(Name) ->
    _pipe = Name,
    _pipe@1 = gleam@string:replace(_pipe, ~"\\", ~"\\\\"),
    gleam@string:replace(_pipe@1, ~"/", ~"\\/").

-spec path(list(binary())) -> binary().
-doc(false).
path(Names) ->
    _pipe = Names,
    _pipe@1 = gleam@list:map(_pipe, fun escape_name/1),
    gleam@string:join(_pipe@1, ~"/").

-spec command(list(binary())) -> binary().
-doc(false).
command(Names) ->
    <<"gleam test -- --only "/utf8, (shell_quote(path(Names)))/binary>>.

-spec path_selects(only_path(), list(binary())) -> boolean().
-doc(false).
path_selects(Only_path, Names) ->
    gleam@list:take(Names, erlang:length(erlang:element(3, Only_path))) =:= erlang:element(3, Only_path).

-spec selects(list(only_path()), list(binary())) -> boolean().
-doc(false).
selects(Paths, Names) ->
    case Paths of
        [] ->
            false;

        [Only_path | Rest] ->
            path_selects(Only_path, Names) orelse selects(Rest, Names)
    end.

-spec names_of_pair({integer(), list(binary())}) -> list(binary()).
-doc(false).
names_of_pair(Pair) ->
    erlang:element(2, Pair).

-spec by_distance({integer(), list(binary())}, {integer(), list(binary())}) -> gleam@order:order().
-doc(false).
by_distance(First, Second) ->
    gleam@int:compare(erlang:element(1, First), erlang:element(1, Second)).

-spec change_cost(binary(), binary()) -> integer().
-doc(false).
change_cost(First, Second) ->
    case First =:= Second of
        true ->
            0;

        false ->
            1
    end.

-spec next_row(list(integer()), list(binary()), binary(), integer(), list(integer())) -> list(integer()).
-doc(false).
next_row(Above, Second_characters, Character, Left, Row_rev) ->
    case {Above, Second_characters} of
        {[Diagonal, Up | Above_rest], [Second_character | Second_rest]} ->
            Value = gleam@int:min(gleam@int:min(Up + 1, Left + 1), Diagonal + change_cost(Character, Second_character)),
            next_row([Up | Above_rest], Second_rest, Character, Value, [Value | Row_rev]);

        {_, _} ->
            lists:reverse(Row_rev)
    end.

-spec keep_second(integer(), integer()) -> integer().
-doc(false).
keep_second(_, Second) ->
    Second.

-spec last_of_row(list(integer())) -> integer().
-doc(false).
last_of_row(Row) ->
    gleam@list:fold(Row, 0, fun keep_second/2).

-spec distance_rows(list(binary()), list(binary()), list(integer()), integer()) -> integer().
-doc(false).
distance_rows(First_characters, Second_characters, Row, Row_number) ->
    case First_characters of
        [] ->
            last_of_row(Row);

        [Character | Rest] ->
            distance_rows(Rest, Second_characters, next_row(Row, Second_characters, Character, Row_number, [Row_number]), Row_number + 1)
    end.

-spec numbers_down_to_zero(integer(), list(integer())) -> list(integer()).
-doc(false).
numbers_down_to_zero(Number, Numbers) ->
    case Number < 0 of
        true ->
            Numbers;

        false ->
            numbers_down_to_zero(Number - 1, [Number | Numbers])
    end.

-spec distance(binary(), binary()) -> integer().
-doc(false).
distance(First, Second) ->
    Second_characters = gleam@string:to_graphemes(Second),
    First_row = numbers_down_to_zero(erlang:length(Second_characters), []),
    distance_rows(gleam@string:to_graphemes(First), Second_characters, First_row, 1).

-spec with_distances(binary(), list(list(binary())), list({integer(), list(binary())})) -> list({integer(), list(binary())}).
-doc(false).
with_distances(Text, Candidates, Pairs_rev) ->
    case Candidates of
        [] ->
            lists:reverse(Pairs_rev);

        [Names | Rest] ->
            with_distances(Text, Rest, [{distance(Text, path(Names)), Names} | Pairs_rev])
    end.

-spec name_prefixes_loop(list(binary()), list(binary()), list(list(binary()))) -> list(list(binary())).
-doc(false).
name_prefixes_loop(Names, Prefix_rev, Prefixes_rev) ->
    case Names of
        [] ->
            lists:reverse(Prefixes_rev);

        [Name | Rest] ->
            Next_prefix_rev = [Name | Prefix_rev],
            name_prefixes_loop(Rest, Next_prefix_rev, [lists:reverse(Next_prefix_rev) | Prefixes_rev])
    end.

-spec name_prefixes(list(binary())) -> list(list(binary())).
-doc(false).
name_prefixes(Names) ->
    name_prefixes_loop(Names, [], []).

-spec closest_paths(binary(), list(list(binary()))) -> list(list(binary())).
-doc(false).
closest_paths(Text, Tests) ->
    Candidates = begin
        _pipe = Tests,
        _pipe@1 = gleam@list:flat_map(_pipe, fun name_prefixes/1),
        gleam@list:unique(_pipe@1)
    end,
    _pipe@2 = with_distances(Text, Candidates, []),
    _pipe@3 = gleam@list:sort(_pipe@2, fun by_distance/2),
    _pipe@4 = gleam@list:take(_pipe@3, 3),
    gleam@list:map(_pipe@4, fun names_of_pair/1).

-spec closest_line(list(binary())) -> binary().
-doc(false).
closest_line(Names) ->
    <<<<"    "/utf8, (command(Names))/binary>>/binary, "\n"/utf8>>.

-spec closest_lines(list(list(binary()))) -> binary().
-doc(false).
closest_lines(Closest) ->
    case Closest of
        [] ->
            ~"  The run has no tests.\n";

        _ ->
            <<"  Closest paths:\n"/utf8, (erlang:list_to_binary(gleam@list:map(Closest, fun closest_line/1)))/binary>>
    end.

-spec unknown_path_error(only_path(), list(list(binary()))) -> binary().
-doc(false).
unknown_path_error(Only_path, Tests) ->
    <<<<<<<<"\nNo test has the --only path "/utf8, (shell_quote(erlang:element(2, Only_path)))/binary>>/binary, "\n"/utf8>>/binary, (closest_lines(closest_paths(erlang:element(2, Only_path), Tests)))/binary>>/binary, "  Fix: use the full path: the suite name, the group names and the test name, joined with /. Write a / in a name as \\/.\n\n"/utf8>>.

-spec selects_a_test(only_path(), list(list(binary()))) -> boolean().
-doc(false).
selects_a_test(Only_path, Tests) ->
    case Tests of
        [] ->
            false;

        [Names | Rest] ->
            path_selects(Only_path, Names) orelse selects_a_test(Only_path, Rest)
    end.

-spec add_unknown_path_error(only_path(), list(list(binary())), list(binary())) -> list(binary()).
-doc(false).
add_unknown_path_error(Only_path, Tests, Errors_rev) ->
    case selects_a_test(Only_path, Tests) of
        true ->
            Errors_rev;

        false ->
            [unknown_path_error(Only_path, Tests) | Errors_rev]
    end.

-spec unknown_path_errors(list(only_path()), list(list(binary())), list(binary())) -> list(binary()).
-doc(false).
unknown_path_errors(Paths, Tests, Errors_rev) ->
    case Paths of
        [] ->
            lists:reverse(Errors_rev);

        [Only_path | Rest] ->
            unknown_path_errors(Rest, Tests, add_unknown_path_error(Only_path, Tests, Errors_rev))
    end.

-spec check_paths(list(only_path()), list(list(binary()))) -> {ok, nil} | {error, binary()}.
-doc(false).
check_paths(Paths, Tests) ->
    case unknown_path_errors(Paths, Tests, []) of
        [] ->
            {ok, nil};

        Errors ->
            {error, erlang:list_to_binary(Errors)}
    end.

-spec checked_paths(list(binary()), list(list(binary()))) -> {ok, list(only_path())} | {error, binary()}.
-doc(false).
checked_paths(Arguments, Tests) ->
    case parse_arguments(Arguments) of
        {ok, Paths} ->
            gleam@result:replace(check_paths(Paths, Tests), Paths);

        {error, Text} ->
            {error, Text}
    end.

