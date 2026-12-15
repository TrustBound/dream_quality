-module(dream_test@gherkin@parser).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([parse_string/1, parse_file/1, token_kind_to_string/1, problem_to_string/1, parse_error_to_string/1, feature_file_error_to_string/1]).
-export_type([token_kind/0, parse_problem/0, parse_error/0, feature_file_error/0, token/0, kind/0, stream/0, cell_scan/0, description_owner/0, doc_string_draft/0, pending/0, feature_draft/0, scenario_draft/0]).
-moduledoc(~" Parse Gherkin `.feature` files into `gherkin/types.Feature`.

 Use this when you have Gherkin text (from a file on disk, a fixture, or a
 string literal) and you want a structured representation. Turn it into
 runnable tests with `steps.feature_suite`, or load `.feature` files by a
 pattern with `dream_test/gherkin/discover`.

 The parser follows the official Gherkin grammar for English:
 `Feature` (and its synonyms `Business Need` and `Ability`), `Rule`,
 `Background`, `Scenario` / `Example`, `Scenario Outline` /
 `Scenario Template`, `Examples` / `Scenarios`, steps (`Given`, `When`,
 `Then`, `And`, `But` and `*`), tags (`@tag`), comments (`#`), DocStrings
 (`\"\"\"` and ```` ``` ````), DataTables (`| ... |`) and free-text
 descriptions below each header line.

 The parser works in two stages. First it turns each line into a token.
 Then a small state machine reads the tokens in the order that the grammar
 sets. A line that the grammar does not permit at its position is an
 error. Each error is a `ParseError` with the line number and a
 `ParseProblem` that tells what is wrong.

 dream_test differs from the official grammar in two ways:

 - `And`, `But` and `*` take the phase of the step before them. The first
   step of a Background, or of a scenario with no Background steps before
   it, must use `Given`, `When` or `Then`.
 - A file must contain a Feature. Only English is supported, so a
   `# language:` line must name `en`.").

-type token_kind() :: feature_line | rule_line | background_line | scenario_line | examples_line | step_line | table_row | doc_string_separator | tag_line | end_of_file.

-type parse_problem() :: missing_feature | {unexpected_line, binary(), list(token_kind())} | {unexpected_end_of_file, list(token_kind())} | {unclosed_doc_string, integer()} | {inconsistent_cell_count, integer(), integer()} | {tag_contains_whitespace, binary()} | {unsupported_language, binary()} | repeated_doc_string | {missing_previous_step, dream_test@gherkin@types:step_keyword(), binary()}.

-type parse_error() :: {parse_error, integer(), parse_problem()}.

-type feature_file_error() :: {unreadable_feature_file, dream_test@file:file_error()} | {invalid_feature_file, binary(), parse_error()} | {no_matching_feature_files, binary()} | {invalid_feature_file_pattern, binary(), binary()}.

-type token() :: {token, integer(), binary(), kind()}.

-type kind() :: empty | comment | tags | {feature_header, binary()} | {rule_header, binary()} | {background_header, binary()} | {scenario_header, dream_test@gherkin@types:scenario_keyword(), binary()} | {examples_header, binary()} | {step_token, dream_test@gherkin@types:step_keyword(), binary()} | {doc_string_token, binary(), binary()} | {table_token, list(binary())} | other.

-type stream() :: {next, token(), stream()} | {'end', integer()}.

-type cell_scan() :: {cell_scan, boolean(), list(binary()), list(binary())}.

-type description_owner() :: feature_owner | rule_owner | background_owner | scenario_owner | examples_owner.

-type doc_string_draft() :: {doc_string_draft, binary(), binary(), integer(), integer(), list(binary())}.

-type pending() :: {pending, list(binary()), stream(), list(token_kind())}.

-type feature_draft() :: {feature_draft, binary(), list(binary()), gleam@option:option(binary()), gleam@option:option(dream_test@gherkin@types:background())}.

-type scenario_draft() :: {scenario_draft, dream_test@gherkin@types:scenario_keyword(), binary(), list(binary()), gleam@option:option(binary()), list(dream_test@gherkin@types:step())}.

-spec unexpected(stream(), list(token_kind())) -> parse_error().
unexpected(Stream, Expected) ->
    case Stream of
        {next, Token, _} ->
            {parse_error, erlang:element(2, Token), {unexpected_line, gleam@string:trim(erlang:element(3, Token)), Expected}};

        {'end', Line} ->
            {parse_error, Line, {unexpected_end_of_file, Expected}}
    end.

-spec skip_ignored(stream()) -> stream().
skip_ignored(Stream) ->
    case Stream of
        {next, {token, _, _, empty}, Rest} ->
            skip_ignored(Rest);

        {next, {token, _, _, comment}, Rest@1} ->
            skip_ignored(Rest@1);

        _ ->
            Stream
    end.

-spec is_blank(binary()) -> boolean().
is_blank(Line) ->
    gleam@string:trim(Line) =:= ~"".

-spec finish_description(list(binary())) -> gleam@option:option(binary()).
finish_description(Lines_newest_first) ->
    case gleam@list:drop_while(Lines_newest_first, fun is_blank/1) of
        [] ->
            none;

        Lines ->
            {some, gleam@string:join(lists:reverse(Lines), ~"\n")}
    end.

-spec ends_description(description_owner(), kind()) -> boolean().
ends_description(Owner, Kind) ->
    case {Owner, Kind} of
        {_, tags} ->
            true;

        {_, {scenario_header, _, _}} ->
            true;

        {_, {rule_header, _}} ->
            true;

        {feature_owner, {background_header, _}} ->
            true;

        {rule_owner, {background_header, _}} ->
            true;

        {background_owner, {step_token, _, _}} ->
            true;

        {scenario_owner, {step_token, _, _}} ->
            true;

        {scenario_owner, {examples_header, _}} ->
            true;

        {examples_owner, {examples_header, _}} ->
            true;

        {examples_owner, {table_token, _}} ->
            true;

        {_, _} ->
            false
    end.

-spec description_token(token(), stream(), description_owner(), list(binary())) -> {gleam@option:option(binary()), stream()}.
description_token(Token, Rest, Owner, Lines_newest_first) ->
    case {ends_description(Owner, erlang:element(4, Token)), erlang:element(4, Token)} of
        {true, _} ->
            {finish_description(Lines_newest_first), {next, Token, Rest}};

        {false, comment} ->
            collect_description(Rest, Owner, Lines_newest_first);

        {false, _} ->
            collect_description(Rest, Owner, [erlang:element(3, Token) | Lines_newest_first])
    end.

-spec collect_description(stream(), description_owner(), list(binary())) -> {gleam@option:option(binary()), stream()}.
collect_description(Stream, Owner, Lines_newest_first) ->
    case Stream of
        {next, Token, Rest} ->
            description_token(Token, Rest, Owner, Lines_newest_first);

        {'end', _} ->
            {finish_description(Lines_newest_first), Stream}
    end.

-spec take_description(stream(), description_owner()) -> {gleam@option:option(binary()), stream()}.
-doc(~" Read the free text below a header line. Comments are not part of it.
 Empty lines between text lines are part of it.").
take_description(Stream, Owner) ->
    collect_description(skip_ignored(Stream), Owner, []).

-spec finish_feature({ok, {list(dream_test@gherkin@types:rule()), pending()}} | {error, parse_error()}, feature_draft(), list(dream_test@gherkin@types:scenario())) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
finish_feature(Rules, Draft, Scenarios) ->
    case Rules of
        {ok, {Rules@1, {pending, [], {'end', _}, _}}} ->
            {ok, {feature, erlang:element(2, Draft), none, erlang:element(4, Draft), erlang:element(3, Draft), erlang:element(5, Draft), Scenarios, Rules@1}};

        {ok, {_, Pending}} ->
            {error, unexpected(erlang:element(3, Pending), erlang:element(4, Pending))};

        {error, Error} ->
            {error, Error}
    end.

-spec has_steps(gleam@option:option(dream_test@gherkin@types:background())) -> boolean().
has_steps(Background) ->
    case Background of
        {some, {background, _, _, [_ | _]}} ->
            true;

        _ ->
            false
    end.

-spec finish_rule({ok, {list(dream_test@gherkin@types:scenario()), pending()}} | {error, parse_error()}, dream_test@gherkin@types:rule()) -> {ok, {dream_test@gherkin@types:rule(), pending()}} | {error, parse_error()}.
finish_rule(Scenarios, Rule) ->
    case Scenarios of
        {ok, {Scenarios@1, Pending}} ->
            {ok, {{rule, erlang:element(2, Rule), erlang:element(3, Rule), erlang:element(4, Rule), erlang:element(5, Rule), Scenarios@1}, Pending}};

        {error, Error} ->
            {error, Error}
    end.

-spec finish_scenario(scenario_draft(), list(dream_test@gherkin@types:examples())) -> dream_test@gherkin@types:scenario().
finish_scenario(Draft, Examples_newest_first) ->
    {scenario, erlang:element(2, Draft), erlang:element(3, Draft), erlang:element(5, Draft), erlang:element(4, Draft), erlang:element(6, Draft), lists:reverse(Examples_newest_first)}.

-spec check_tag(binary(), boolean()) -> {ok, binary()} | {error, binary()}.
check_tag(Tag, Has_whitespace) ->
    case Has_whitespace of
        true ->
            {error, Tag};

        false ->
            {ok, Tag}
    end.

-spec add_checked_tag({ok, binary()} | {error, binary()}, list(binary()), integer(), list(binary())) -> {ok, list(binary())} | {error, parse_error()}.
add_checked_tag(Checked, Rest, Line, Checked_newest_first) ->
    case Checked of
        {ok, Tag} ->
            check_tags(Rest, Line, [Tag | Checked_newest_first]);

        {error, Tag@1} ->
            {error, {parse_error, Line, {tag_contains_whitespace, Tag@1}}}
    end.

-spec check_tags(list(binary()), integer(), list(binary())) -> {ok, list(binary())} | {error, parse_error()}.
check_tags(Tags, Line, Checked_newest_first) ->
    case Tags of
        [] ->
            {ok, lists:reverse(Checked_newest_first)};

        [Tag | Rest] ->
            _pipe = check_tag(Tag, gleam_stdlib:contains_string(Tag, ~" ") orelse gleam_stdlib:contains_string(Tag, ~"\t")),
            add_checked_tag(_pipe, Rest, Line, Checked_newest_first)
    end.

-spec is_not_empty(binary()) -> boolean().
is_not_empty(Text) ->
    Text /= ~"".

-spec remove_tag_comment(binary()) -> binary().
remove_tag_comment(Text) ->
    case gleam@string:split_once(Text, ~" #") of
        {ok, {Tags, _}} ->
            Tags;

        {error, nil} ->
            Text
    end.

-spec parse_tag_line(token()) -> {ok, list(binary())} | {error, parse_error()}.
parse_tag_line(Token) ->
    _pipe = erlang:element(3, Token),
    _pipe@1 = gleam@string:trim_start(_pipe),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"\t#", ~" #"),
    _pipe@3 = remove_tag_comment(_pipe@2),
    _pipe@4 = gleam@string:split(_pipe@3, ~"@"),
    _pipe@5 = gleam@list:map(_pipe@4, fun gleam@string:trim_end/1),
    _pipe@6 = gleam@list:filter(_pipe@5, fun is_not_empty/1),
    check_tags(_pipe@6, erlang:element(2, Token), []).

-spec add_tags({ok, list(binary())} | {error, parse_error()}, stream(), list(binary())) -> {ok, {list(binary()), stream()}} | {error, parse_error()}.
add_tags(Tags, Rest, Collected) ->
    case Tags of
        {ok, Tags@1} ->
            take_tags(Rest, lists:append(Collected, Tags@1));

        {error, Error} ->
            {error, Error}
    end.

-spec take_tags(stream(), list(binary())) -> {ok, {list(binary()), stream()}} | {error, parse_error()}.
-doc(~" Read tag lines, with empty lines and comments between them.").
take_tags(Stream, Collected) ->
    case skip_ignored(Stream) of
        {next, {token, _, _, tags} = Token, Rest} ->
            _pipe = parse_tag_line(Token),
            add_tags(_pipe, Rest, Collected);

        Other ->
            {ok, {Collected, Other}}
    end.

-spec pending_after(stream(), list(token_kind()), list(token_kind())) -> {ok, pending()} | {error, parse_error()}.
pending_after(Stream, Expected, Expected_after_tags) ->
    case take_tags(Stream, []) of
        {ok, {[], Rest}} ->
            {ok, {pending, [], Rest, Expected}};

        {ok, {Tags, Rest@1}} ->
            {ok, {pending, Tags, Rest@1, Expected_after_tags}};

        {error, Error} ->
            {error, Error}
    end.

-spec add_table_row(list(binary()), integer(), stream(), integer(), list(list(binary()))) -> {ok, {list(list(binary())), stream()}} | {error, parse_error()}.
add_table_row(Cells, Line, Rest, Width, Rows_newest_first) ->
    Found = erlang:length(Cells),
    case Found =:= Width of
        true ->
            take_table_rows(Rest, Width, [Cells | Rows_newest_first]);

        false ->
            {error, {parse_error, Line, {inconsistent_cell_count, Width, Found}}}
    end.

-spec take_table_rows(stream(), integer(), list(list(binary()))) -> {ok, {list(list(binary())), stream()}} | {error, parse_error()}.
-doc(~" Read table rows, with empty lines and comments between them. Every row
 must have `width` cells.").
take_table_rows(Stream, Width, Rows_newest_first) ->
    case skip_ignored(Stream) of
        {next, {token, Line, _, {table_token, Cells}}, Rest} ->
            add_table_row(Cells, Line, Rest, Width, Rows_newest_first);

        Other ->
            {ok, {lists:reverse(Rows_newest_first), Other}}
    end.

-spec examples_table(dream_test@gherkin@types:examples(), list(binary()), {ok, {list(list(binary())), stream()}} | {error, parse_error()}) -> {dream_test@gherkin@types:examples(), {ok, pending()} | {error, parse_error()}}.
examples_table(Examples, Header, Rows) ->
    case Rows of
        {ok, {Rows@1, Rest}} ->
            {{examples, erlang:element(2, Examples), erlang:element(3, Examples), erlang:element(4, Examples), {some, {examples_table, Header, Rows@1}}}, pending_after(Rest, [table_row, tag_line, examples_line, scenario_line, rule_line, end_of_file], [tag_line, examples_line, scenario_line, rule_line])};

        {error, Error} ->
            {Examples, {error, Error}}
    end.

-spec parse_examples(binary(), list(binary()), {gleam@option:option(binary()), stream()}) -> {dream_test@gherkin@types:examples(), {ok, pending()} | {error, parse_error()}}.
parse_examples(Name, Tags, Described) ->
    {Description, Rest} = Described,
    Examples = {examples, Name, Description, Tags, none},
    case Rest of
        {next, {token, _, _, {table_token, Header}}, After_header_row} ->
            examples_table(Examples, Header, take_table_rows(After_header_row, erlang:length(Header), []));

        _ ->
            {Examples, pending_after(Rest, [table_row, tag_line, examples_line, scenario_line, rule_line, end_of_file], [tag_line, examples_line, scenario_line, rule_line])}
    end.

-spec parse_examples_list({ok, pending()} | {error, parse_error()}, scenario_draft(), list(dream_test@gherkin@types:examples())) -> {ok, {dream_test@gherkin@types:scenario(), pending()}} | {error, parse_error()}.
-doc(~" Read Examples sections while the next header is an Examples line.").
parse_examples_list(Pending, Draft, Examples_newest_first) ->
    case Pending of
        {ok, {pending, Tags, {next, {token, _, _, {examples_header, Name}}, Rest}, _}} ->
            Examples = parse_examples(Name, Tags, take_description(Rest, examples_owner)),
            parse_examples_list(erlang:element(2, Examples), Draft, [erlang:element(1, Examples) | Examples_newest_first]);

        {ok, Pending@1} ->
            {ok, {finish_scenario(Draft, Examples_newest_first), Pending@1}};

        {error, Error} ->
            {error, Error}
    end.

-spec parse_scenario_examples({ok, {list(dream_test@gherkin@types:step()), stream()}} | {error, parse_error()}, scenario_draft()) -> {ok, {dream_test@gherkin@types:scenario(), pending()}} | {error, parse_error()}.
parse_scenario_examples(Steps, Draft) ->
    case Steps of
        {ok, {Steps@1, Rest}} ->
            _pipe = pending_after(Rest, [step_line, tag_line, examples_line, scenario_line, rule_line, end_of_file], [tag_line, examples_line, scenario_line, rule_line]),
            parse_examples_list(_pipe, {scenario_draft, erlang:element(2, Draft), erlang:element(3, Draft), erlang:element(4, Draft), erlang:element(5, Draft), Steps@1}, []);

        {error, Error} ->
            {error, Error}
    end.

-spec reject_repeated_doc_string(dream_test@gherkin@types:step(), stream()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
reject_repeated_doc_string(Step, Stream) ->
    case Stream of
        {next, {token, Line, _, {doc_string_token, _, _}}, _} ->
            {error, {parse_error, Line, repeated_doc_string}};

        _ ->
            {ok, {Step, Stream}}
    end.

-spec after_last_data_table({ok, {list(list(binary())), stream()}} | {error, parse_error()}, dream_test@gherkin@types:step()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
after_last_data_table(Table, Step) ->
    case Table of
        {ok, {Rows, Rest}} ->
            reject_repeated_doc_string({step, erlang:element(2, Step), erlang:element(3, Step), erlang:element(4, Step), {some, {data_table, Rows}}, erlang:element(6, Step)}, skip_ignored(Rest));

        {error, Error} ->
            {error, Error}
    end.

-spec data_table_after_doc_string(dream_test@gherkin@types:step(), stream()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
data_table_after_doc_string(Step, Stream) ->
    case Stream of
        {next, {token, Line, _, {doc_string_token, _, _}}, _} ->
            {error, {parse_error, Line, repeated_doc_string}};

        {next, {token, _, _, {table_token, Cells}}, Rest} ->
            _pipe = take_table_rows(Rest, erlang:length(Cells), [Cells]),
            after_last_data_table(_pipe, Step);

        _ ->
            {ok, {Step, Stream}}
    end.

-spec after_doc_string({ok, {dream_test@gherkin@types:doc_string(), stream()}} | {error, parse_error()}, dream_test@gherkin@types:step()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
after_doc_string(Doc_string, Step) ->
    case Doc_string of
        {ok, {Doc_string@1, Rest}} ->
            data_table_after_doc_string({step, erlang:element(2, Step), erlang:element(3, Step), {some, Doc_string@1}, erlang:element(5, Step), erlang:element(6, Step)}, skip_ignored(Rest));

        {error, Error} ->
            {error, Error}
    end.

-spec indentation_of(binary()) -> integer().
indentation_of(Line) ->
    string:length(Line) - string:length(gleam@string:trim_start(Line)).

-spec doc_string_draft(token(), binary(), binary()) -> doc_string_draft().
doc_string_draft(Token, Separator, Media_type) ->
    {doc_string_draft, Separator, Media_type, indentation_of(erlang:element(3, Token)), erlang:element(2, Token), []}.

-spec escape_character(binary()) -> binary().
escape_character(Character) ->
    <<"\\"/utf8, Character/binary>>.

-spec escaped_separator(binary()) -> binary().
escaped_separator(Separator) ->
    _pipe = Separator,
    _pipe@1 = gleam@string:to_graphemes(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun escape_character/1),
    erlang:list_to_binary(_pipe@2).

-spec unescape_separator(binary(), binary(), binary()) -> binary().
unescape_separator(Line, Escaped, Separator) ->
    gleam@string:replace(Line, Escaped, Separator).

-spec remove_indentation(binary(), integer()) -> binary().
remove_indentation(Line, Indentation) ->
    case indentation_of(Line) >= Indentation of
        true ->
            gleam@string:drop_start(Line, Indentation);

        false ->
            gleam@string:trim_start(Line)
    end.

-spec doc_string_content(binary(), doc_string_draft()) -> binary().
-doc(~" Remove the indentation of the opening separator, then unescape every
 escaped separator (`\\\"\\\"\\\"` or `` \\`\\`\\` ``), as the official Java
 parser does.").
doc_string_content(Line, Draft) ->
    _pipe = Line,
    _pipe@1 = remove_indentation(_pipe, erlang:element(4, Draft)),
    unescape_separator(_pipe@1, escaped_separator(erlang:element(2, Draft)), erlang:element(2, Draft)).

-spec media_type_option(binary()) -> gleam@option:option(binary()).
media_type_option(Media_type) ->
    case Media_type of
        ~"" ->
            none;

        _ ->
            {some, Media_type}
    end.

-spec finish_doc_string(doc_string_draft()) -> dream_test@gherkin@types:doc_string().
finish_doc_string(Draft) ->
    {doc_string, gleam@string:join(lists:reverse(erlang:element(6, Draft)), ~"\n"), media_type_option(erlang:element(3, Draft))}.

-spec doc_string_line(token(), stream(), doc_string_draft(), boolean()) -> {ok, {dream_test@gherkin@types:doc_string(), stream()}} | {error, parse_error()}.
doc_string_line(Token, Rest, Draft, Closes) ->
    case Closes of
        true ->
            {ok, {finish_doc_string(Draft), Rest}};

        false ->
            take_doc_string(Rest, {doc_string_draft, erlang:element(2, Draft), erlang:element(3, Draft), erlang:element(4, Draft), erlang:element(5, Draft), [doc_string_content(erlang:element(3, Token), Draft) | erlang:element(6, Draft)]})
    end.

-spec take_doc_string(stream(), doc_string_draft()) -> {ok, {dream_test@gherkin@types:doc_string(), stream()}} | {error, parse_error()}.
take_doc_string(Stream, Draft) ->
    case Stream of
        {next, Token, Rest} ->
            doc_string_line(Token, Rest, Draft, gleam_stdlib:string_starts_with(gleam@string:trim_start(erlang:element(3, Token)), erlang:element(2, Draft)));

        {'end', Line} ->
            {error, {parse_error, Line, {unclosed_doc_string, erlang:element(5, Draft)}}}
    end.

-spec after_last_doc_string({ok, {dream_test@gherkin@types:doc_string(), stream()}} | {error, parse_error()}, dream_test@gherkin@types:step()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
after_last_doc_string(Doc_string, Step) ->
    case Doc_string of
        {ok, {Doc_string@1, Rest}} ->
            reject_repeated_doc_string({step, erlang:element(2, Step), erlang:element(3, Step), {some, Doc_string@1}, erlang:element(5, Step), erlang:element(6, Step)}, skip_ignored(Rest));

        {error, Error} ->
            {error, Error}
    end.

-spec doc_string_after_data_table(dream_test@gherkin@types:step(), stream()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
doc_string_after_data_table(Step, Stream) ->
    case Stream of
        {next, {token, _, _, {doc_string_token, Separator, Media_type}} = Token, Rest} ->
            _pipe = take_doc_string(Rest, doc_string_draft(Token, Separator, Media_type)),
            after_last_doc_string(_pipe, Step);

        _ ->
            {ok, {Step, Stream}}
    end.

-spec after_data_table({ok, {list(list(binary())), stream()}} | {error, parse_error()}, dream_test@gherkin@types:step()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
after_data_table(Table, Step) ->
    case Table of
        {ok, {Rows, Rest}} ->
            doc_string_after_data_table({step, erlang:element(2, Step), erlang:element(3, Step), erlang:element(4, Step), {some, {data_table, Rows}}, erlang:element(6, Step)}, skip_ignored(Rest));

        {error, Error} ->
            {error, Error}
    end.

-spec parse_step_argument(dream_test@gherkin@types:step(), stream()) -> {ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}.
-doc(~" Read the arguments of a step: a DataTable, a DocString, or both in either
 order. A step cannot have a second DocString. A table row after the
 DataTable and the DocString is not a step argument, so the grammar
 reports it as an unexpected line.").
parse_step_argument(Step, Stream) ->
    case skip_ignored(Stream) of
        {next, {token, _, _, {table_token, Cells}}, Rest} ->
            _pipe = take_table_rows(Rest, erlang:length(Cells), [Cells]),
            after_data_table(_pipe, Step);

        {next, {token, _, _, {doc_string_token, Separator, Media_type}} = Token, Rest@1} ->
            _pipe@1 = take_doc_string(Rest@1, doc_string_draft(Token, Separator, Media_type)),
            after_doc_string(_pipe@1, Step);

        Other ->
            {ok, {Step, Other}}
    end.

-spec check_first_step(dream_test@gherkin@types:step(), integer(), boolean()) -> {ok, dream_test@gherkin@types:step()} | {error, parse_error()}.
check_first_step(Step, Line, Has_previous_step) ->
    case {Has_previous_step, dream_test@gherkin@types:resolve_phase(erlang:element(2, Step), none)} of
        {false, {error, nil}} ->
            {error, {parse_error, Line, {missing_previous_step, erlang:element(2, Step), erlang:element(3, Step)}}};

        {_, _} ->
            {ok, Step}
    end.

-spec continue_steps({ok, {dream_test@gherkin@types:step(), stream()}} | {error, parse_error()}, boolean(), list(dream_test@gherkin@types:step())) -> {ok, {list(dream_test@gherkin@types:step()), stream()}} | {error, parse_error()}.
continue_steps(Parsed, Has_previous_step, Steps_newest_first) ->
    case Parsed of
        {ok, {Step, Rest}} ->
            parse_steps(Rest, Has_previous_step, [Step | Steps_newest_first]);

        {error, Error} ->
            {error, Error}
    end.

-spec add_step({ok, dream_test@gherkin@types:step()} | {error, parse_error()}, stream(), boolean(), list(dream_test@gherkin@types:step())) -> {ok, {list(dream_test@gherkin@types:step()), stream()}} | {error, parse_error()}.
add_step(Checked, Rest, Has_previous_step, Steps_newest_first) ->
    case Checked of
        {ok, Step} ->
            _pipe = parse_step_argument(Step, Rest),
            continue_steps(_pipe, Has_previous_step, Steps_newest_first);

        {error, Error} ->
            {error, Error}
    end.

-spec parse_steps(stream(), boolean(), list(dream_test@gherkin@types:step())) -> {ok, {list(dream_test@gherkin@types:step()), stream()}} | {error, parse_error()}.
-doc(~" Read the steps of a Background or a scenario. `has_previous_step` is
 `True` when Background steps run before these steps.").
parse_steps(Stream, Has_previous_step, Steps_newest_first) ->
    case skip_ignored(Stream) of
        {next, {token, Line, _, {step_token, Keyword, Text}}, Rest} ->
            _pipe = check_first_step({step, Keyword, Text, none, none, {some, Line}}, Line, Has_previous_step orelse (Steps_newest_first /= [])),
            add_step(_pipe, Rest, Has_previous_step, Steps_newest_first);

        Other ->
            {ok, {lists:reverse(Steps_newest_first), Other}}
    end.

-spec parse_scenario(scenario_draft(), stream(), boolean()) -> {ok, {dream_test@gherkin@types:scenario(), pending()}} | {error, parse_error()}.
parse_scenario(Draft, Stream, Has_previous_step) ->
    {Description, Rest} = take_description(Stream, scenario_owner),
    _pipe = parse_steps(Rest, Has_previous_step, []),
    parse_scenario_examples(_pipe, {scenario_draft, erlang:element(2, Draft), erlang:element(3, Draft), erlang:element(4, Draft), Description, erlang:element(6, Draft)}).

-spec continue_scenarios({ok, {dream_test@gherkin@types:scenario(), pending()}} | {error, parse_error()}, boolean(), list(dream_test@gherkin@types:scenario())) -> {ok, {list(dream_test@gherkin@types:scenario()), pending()}} | {error, parse_error()}.
continue_scenarios(Parsed, Has_previous_step, Scenarios_newest_first) ->
    case Parsed of
        {ok, {Scenario, Pending}} ->
            parse_scenario_list(Pending, Has_previous_step, [Scenario | Scenarios_newest_first]);

        {error, Error} ->
            {error, Error}
    end.

-spec parse_scenario_list(pending(), boolean(), list(dream_test@gherkin@types:scenario())) -> {ok, {list(dream_test@gherkin@types:scenario()), pending()}} | {error, parse_error()}.
-doc(~" Read scenarios while the next header is a scenario line.
 `has_previous_step` is `True` when Background steps run before them.").
parse_scenario_list(Pending, Has_previous_step, Scenarios_newest_first) ->
    case erlang:element(3, Pending) of
        {next, {token, _, _, {scenario_header, Keyword, Name}}, Rest} ->
            _pipe = parse_scenario({scenario_draft, Keyword, Name, erlang:element(2, Pending), none, []}, Rest, Has_previous_step),
            continue_scenarios(_pipe, Has_previous_step, Scenarios_newest_first);

        _ ->
            {ok, {lists:reverse(Scenarios_newest_first), Pending}}
    end.

-spec parse_rule_scenarios({ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}, dream_test@gherkin@types:rule(), boolean()) -> {ok, {dream_test@gherkin@types:rule(), pending()}} | {error, parse_error()}.
parse_rule_scenarios(Background, Rule, Feature_has_steps) ->
    case Background of
        {ok, {Background@1, Pending}} ->
            _pipe = parse_scenario_list(Pending, Feature_has_steps orelse has_steps(Background@1), []),
            finish_rule(_pipe, {rule, erlang:element(2, Rule), erlang:element(3, Rule), erlang:element(4, Rule), Background@1, erlang:element(6, Rule)});

        {error, Error} ->
            {error, Error}
    end.

-spec without_background({ok, pending()} | {error, parse_error()}) -> {ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}.
without_background(Pending) ->
    case Pending of
        {ok, Pending@1} ->
            {ok, {none, Pending@1}};

        {error, Error} ->
            {error, Error}
    end.

-spec with_background({ok, pending()} | {error, parse_error()}, dream_test@gherkin@types:background()) -> {ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}.
with_background(Pending, Background) ->
    case Pending of
        {ok, Pending@1} ->
            {ok, {{some, Background}, Pending@1}};

        {error, Error} ->
            {error, Error}
    end.

-spec finish_background({ok, {list(dream_test@gherkin@types:step()), stream()}} | {error, parse_error()}, dream_test@gherkin@types:background()) -> {ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}.
finish_background(Steps, Background) ->
    case Steps of
        {ok, {Steps@1, Rest}} ->
            _pipe = pending_after(Rest, [step_line, tag_line, scenario_line, rule_line, end_of_file], [tag_line, scenario_line, rule_line]),
            with_background(_pipe, {background, erlang:element(2, Background), erlang:element(3, Background), Steps@1});

        {error, Error} ->
            {error, Error}
    end.

-spec parse_background_steps({dream_test@gherkin@types:background(), stream()}, boolean()) -> {ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}.
parse_background_steps(Draft, Has_previous_step) ->
    {Background, Rest} = Draft,
    _pipe = parse_steps(Rest, Has_previous_step, []),
    finish_background(_pipe, Background).

-spec parse_background(binary(), {gleam@option:option(binary()), stream()}) -> {dream_test@gherkin@types:background(), stream()}.
parse_background(Name, Described) ->
    {Description, Rest} = Described,
    {{background, Name, Description, []}, Rest}.

-spec parse_optional_background(stream(), boolean()) -> {ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}.
-doc(~" Read a Background if the next line starts one. `has_previous_step` is
 `True` in a Rule when the Feature Background has steps.").
parse_optional_background(Stream, Has_previous_step) ->
    case Stream of
        {next, {token, _, _, {background_header, Name}}, Rest} ->
            _pipe = parse_background(Name, take_description(Rest, background_owner)),
            parse_background_steps(_pipe, Has_previous_step);

        _ ->
            _pipe@1 = pending_after(Stream, [background_line, tag_line, scenario_line, rule_line, end_of_file], [tag_line, scenario_line, rule_line]),
            without_background(_pipe@1)
    end.

-spec parse_rule(binary(), list(binary()), stream(), boolean()) -> {ok, {dream_test@gherkin@types:rule(), pending()}} | {error, parse_error()}.
parse_rule(Name, Tags, Stream, Feature_has_steps) ->
    {Description, Rest} = take_description(Stream, rule_owner),
    Rule = {rule, Name, Description, Tags, none, []},
    _pipe = parse_optional_background(Rest, Feature_has_steps),
    parse_rule_scenarios(_pipe, Rule, Feature_has_steps).

-spec continue_rules({ok, {dream_test@gherkin@types:rule(), pending()}} | {error, parse_error()}, boolean(), list(dream_test@gherkin@types:rule())) -> {ok, {list(dream_test@gherkin@types:rule()), pending()}} | {error, parse_error()}.
continue_rules(Parsed, Feature_has_steps, Rules_newest_first) ->
    case Parsed of
        {ok, {Rule, Pending}} ->
            parse_rule_list(Pending, Feature_has_steps, [Rule | Rules_newest_first]);

        {error, Error} ->
            {error, Error}
    end.

-spec parse_rule_list(pending(), boolean(), list(dream_test@gherkin@types:rule())) -> {ok, {list(dream_test@gherkin@types:rule()), pending()}} | {error, parse_error()}.
-doc(~" Read Rules while the next header is a Rule line.
 `feature_has_steps` is `True` when the Feature Background has steps.").
parse_rule_list(Pending, Feature_has_steps, Rules_newest_first) ->
    case erlang:element(3, Pending) of
        {next, {token, _, _, {rule_header, Name}}, Rest} ->
            _pipe = parse_rule(Name, erlang:element(2, Pending), Rest, Feature_has_steps),
            continue_rules(_pipe, Feature_has_steps, Rules_newest_first);

        _ ->
            {ok, {lists:reverse(Rules_newest_first), Pending}}
    end.

-spec parse_feature_rules({ok, {list(dream_test@gherkin@types:scenario()), pending()}} | {error, parse_error()}, feature_draft()) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
parse_feature_rules(Scenarios, Draft) ->
    case Scenarios of
        {ok, {Scenarios@1, Pending}} ->
            _pipe = parse_rule_list(Pending, has_steps(erlang:element(5, Draft)), []),
            finish_feature(_pipe, Draft, Scenarios@1);

        {error, Error} ->
            {error, Error}
    end.

-spec parse_feature_scenarios({ok, {gleam@option:option(dream_test@gherkin@types:background()), pending()}} | {error, parse_error()}, feature_draft()) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
parse_feature_scenarios(Background, Draft) ->
    case Background of
        {ok, {Background@1, Pending}} ->
            _pipe = parse_scenario_list(Pending, has_steps(Background@1), []),
            parse_feature_rules(_pipe, {feature_draft, erlang:element(2, Draft), erlang:element(3, Draft), erlang:element(4, Draft), Background@1});

        {error, Error} ->
            {error, Error}
    end.

-spec parse_feature_body(binary(), list(binary()), {gleam@option:option(binary()), stream()}) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
parse_feature_body(Name, Tags, Described) ->
    {Description, Rest} = Described,
    Draft = {feature_draft, Name, Tags, Description, none},
    _pipe = parse_optional_background(Rest, false),
    parse_feature_scenarios(_pipe, Draft).

-spec parse_feature_header({ok, {list(binary()), stream()}} | {error, parse_error()}) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
parse_feature_header(Tagged) ->
    case Tagged of
        {ok, {Tags, {next, {token, _, _, {feature_header, Name}}, Rest}}} ->
            parse_feature_body(Name, Tags, take_description(Rest, feature_owner));

        {ok, {[], {'end', Line}}} ->
            {error, {parse_error, Line, missing_feature}};

        {ok, {_, Stream}} ->
            {error, unexpected(Stream, [tag_line, feature_line])};

        {error, Error} ->
            {error, Error}
    end.

-spec is_language_character(binary()) -> boolean().
is_language_character(Character) ->
    gleam_stdlib:contains_string(~"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_", Character).

-spec valid_language_code(binary()) -> {ok, binary()} | {error, nil}.
valid_language_code(Code) ->
    case (Code /= ~"") andalso gleam@list:all(gleam@string:to_graphemes(Code), fun is_language_character/1) of
        true ->
            {ok, Code};

        false ->
            {error, nil}
    end.

-spec language_code({ok, binary()} | {error, nil}) -> {ok, binary()} | {error, nil}.
language_code(Text) ->
    case Text of
        {ok, Text@1} ->
            valid_language_code(gleam@string:trim(Text@1));

        {error, nil} ->
            {error, nil}
    end.

-spec drop_prefix(binary(), binary()) -> {ok, binary()} | {error, nil}.
drop_prefix(Text, Prefix) ->
    case gleam_stdlib:string_starts_with(Text, Prefix) of
        true ->
            {ok, gleam@string:drop_start(Text, string:length(Prefix))};

        false ->
            {error, nil}
    end.

-spec drop_prefix_after_space({ok, binary()} | {error, nil}, binary()) -> {ok, binary()} | {error, nil}.
drop_prefix_after_space(Text, Prefix) ->
    case Text of
        {ok, Text@1} ->
            drop_prefix(gleam@string:trim_start(Text@1), Prefix);

        {error, nil} ->
            {error, nil}
    end.

-spec language_name(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" The language of a `# language: xx` comment.").
language_name(Comment) ->
    _pipe = Comment,
    _pipe@1 = gleam@string:trim(_pipe),
    _pipe@2 = drop_prefix(_pipe@1, ~"#"),
    _pipe@3 = drop_prefix_after_space(_pipe@2, ~"language"),
    _pipe@4 = drop_prefix_after_space(_pipe@3, ~":"),
    language_code(_pipe@4).

-spec check_language(token(), {ok, binary()} | {error, nil}, stream()) -> {ok, stream()} | {error, parse_error()}.
check_language(Token, Language, Rest) ->
    case Language of
        {ok, ~"en"} ->
            check_preamble(Rest);

        {ok, Other} ->
            {error, {parse_error, erlang:element(2, Token), {unsupported_language, Other}}};

        {error, nil} ->
            check_preamble(Rest)
    end.

-spec check_preamble(stream()) -> {ok, stream()} | {error, parse_error()}.
-doc(~" Read the empty lines and comments before the first tag or Feature line.
 A `# language:` comment there must name `en`.").
check_preamble(Stream) ->
    case Stream of
        {next, {token, _, _, empty}, Rest} ->
            check_preamble(Rest);

        {next, {token, _, _, comment} = Token, Rest@1} ->
            check_language(Token, language_name(erlang:element(3, Token)), Rest@1);

        _ ->
            {ok, Stream}
    end.

-spec parse_document(stream()) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
parse_document(Stream) ->
    case check_preamble(Stream) of
        {ok, Rest} ->
            _pipe = take_tags(Rest, []),
            parse_feature_header(_pipe);

        {error, Error} ->
            {error, Error}
    end.

-spec add_to_cell(cell_scan(), binary()) -> cell_scan().
add_to_cell(Scan, Text) ->
    {cell_scan, erlang:element(2, Scan), [Text | erlang:element(3, Scan)], erlang:element(4, Scan)}.

-spec is_cell_space(binary()) -> boolean().
is_cell_space(Character) ->
    case Character of
        ~" " ->
            true;

        ~"\t" ->
            true;

        ~"\x{000B}" ->
            true;

        ~"\x{000C}" ->
            true;

        ~"\r" ->
            true;

        ~"\x{0085}" ->
            true;

        ~"\x{00A0}" ->
            true;

        _ ->
            false
    end.

-spec finish_cell(list(binary())) -> binary().
finish_cell(Cell_newest_first) ->
    _pipe = Cell_newest_first,
    _pipe@1 = gleam@list:drop_while(_pipe, fun is_cell_space/1),
    _pipe@2 = lists:reverse(_pipe@1),
    _pipe@3 = gleam@list:drop_while(_pipe@2, fun is_cell_space/1),
    erlang:list_to_binary(_pipe@3).

-spec close_cell(cell_scan()) -> cell_scan().
close_cell(Scan) ->
    case erlang:element(2, Scan) of
        false ->
            {cell_scan, true, [], []};

        true ->
            {cell_scan, true, [], [finish_cell(erlang:element(3, Scan)) | erlang:element(4, Scan)]}
    end.

-spec scan_cells(list(binary()), cell_scan()) -> list(binary()).
scan_cells(Characters, Scan) ->
    case Characters of
        [] ->
            lists:reverse(erlang:element(4, Scan));

        [~"|" | Rest] ->
            scan_cells(Rest, close_cell(Scan));

        [~"\\", ~"n" | Rest@1] ->
            scan_cells(Rest@1, add_to_cell(Scan, ~"\n"));

        [~"\\", ~"|" | Rest@2] ->
            scan_cells(Rest@2, add_to_cell(Scan, ~"|"));

        [~"\\", ~"\\" | Rest@3] ->
            scan_cells(Rest@3, add_to_cell(Scan, ~"\\"));

        [Character | Rest@4] ->
            scan_cells(Rest@4, add_to_cell(Scan, Character))
    end.

-spec table_cells(binary()) -> list(binary()).
-doc(~" Split a table row into cells. The text before the first `|` and after the
 last `|` is not part of the table. `\\|`, `\\\\` and `\\n` are escapes.").
table_cells(Row) ->
    scan_cells(gleam@string:to_graphemes(Row), {cell_scan, false, [], []}).

-spec classify(binary()) -> kind().
classify(Text) ->
    Trimmed = gleam@string:trim_start(Text),
    case Trimmed of
        ~"" ->
            empty;

        <<"#"/utf8, _/binary>> ->
            comment;

        <<"@"/utf8, _/binary>> ->
            tags;

        <<"|"/utf8, _/binary>> ->
            {table_token, table_cells(Trimmed)};

        <<"\"\"\""/utf8, Rest/binary>> ->
            {doc_string_token, ~"\"\"\"", gleam@string:trim(Rest)};

        <<"```"/utf8, Rest@1/binary>> ->
            {doc_string_token, ~"```", gleam@string:trim(Rest@1)};

        <<"Feature:"/utf8, Rest@2/binary>> ->
            {feature_header, gleam@string:trim(Rest@2)};

        <<"Business Need:"/utf8, Rest@3/binary>> ->
            {feature_header, gleam@string:trim(Rest@3)};

        <<"Ability:"/utf8, Rest@4/binary>> ->
            {feature_header, gleam@string:trim(Rest@4)};

        <<"Rule:"/utf8, Rest@5/binary>> ->
            {rule_header, gleam@string:trim(Rest@5)};

        <<"Background:"/utf8, Rest@6/binary>> ->
            {background_header, gleam@string:trim(Rest@6)};

        <<"Scenario Outline:"/utf8, Rest@7/binary>> ->
            {scenario_header, keyword_scenario_outline, gleam@string:trim(Rest@7)};

        <<"Scenario Template:"/utf8, Rest@8/binary>> ->
            {scenario_header, keyword_scenario_template, gleam@string:trim(Rest@8)};

        <<"Scenario:"/utf8, Rest@9/binary>> ->
            {scenario_header, keyword_scenario, gleam@string:trim(Rest@9)};

        <<"Example:"/utf8, Rest@10/binary>> ->
            {scenario_header, keyword_example, gleam@string:trim(Rest@10)};

        <<"Examples:"/utf8, Rest@11/binary>> ->
            {examples_header, gleam@string:trim(Rest@11)};

        <<"Scenarios:"/utf8, Rest@12/binary>> ->
            {examples_header, gleam@string:trim(Rest@12)};

        <<"Given "/utf8, Rest@13/binary>> ->
            {step_token, given, gleam@string:trim(Rest@13)};

        <<"When "/utf8, Rest@14/binary>> ->
            {step_token, 'when', gleam@string:trim(Rest@14)};

        <<"Then "/utf8, Rest@15/binary>> ->
            {step_token, then, gleam@string:trim(Rest@15)};

        <<"And "/utf8, Rest@16/binary>> ->
            {step_token, 'and', gleam@string:trim(Rest@16)};

        <<"But "/utf8, Rest@17/binary>> ->
            {step_token, but, gleam@string:trim(Rest@17)};

        <<"* "/utf8, Rest@18/binary>> ->
            {step_token, asterisk, gleam@string:trim(Rest@18)};

        _ ->
            other
    end.

-spec build_stream_loop(list(binary()), integer(), stream()) -> stream().
build_stream_loop(Lines_newest_first, Line_number, Stream) ->
    case Lines_newest_first of
        [] ->
            Stream;

        [Text | Rest] ->
            build_stream_loop(Rest, Line_number - 1, {next, {token, Line_number, Text, classify(Text)}, Stream})
    end.

-spec build_stream(list(binary()), stream()) -> stream().
build_stream(Lines, End) ->
    build_stream_loop(lists:reverse(Lines), erlang:length(Lines), End).

-spec drop_blank_last_line(list(binary())) -> list(binary()).
-doc(~" Takes the lines newest first and gives them in file order.").
drop_blank_last_line(Lines_newest_first) ->
    case Lines_newest_first of
        [Last | Rest] when Last =:= ~"" ->
            lists:reverse(Rest);

        _ ->
            lists:reverse(Lines_newest_first)
    end.

-spec drop_carriage_return(binary()) -> binary().
drop_carriage_return(Line) ->
    case gleam_stdlib:string_ends_with(Line, ~"\r") of
        true ->
            gleam@string:drop_end(Line, 1);

        false ->
            Line
    end.

-spec tokenize(binary()) -> stream().
tokenize(Content) ->
    Lines = begin
        _pipe = Content,
        _pipe@1 = gleam@string:split(_pipe, ~"\n"),
        _pipe@2 = gleam@list:map(_pipe@1, fun drop_carriage_return/1),
        _pipe@3 = lists:reverse(_pipe@2),
        drop_blank_last_line(_pipe@3)
    end,
    build_stream(Lines, {'end', erlang:length(Lines) + 1}).

-spec parse_string(binary()) -> {ok, dream_test@gherkin@types:feature()} | {error, parse_error()}.
-doc(~" Parse Gherkin content from a string.

 ## Parameters

 - `content`: Gherkin content as a string

 ## Returns

 - `Ok(Feature)`: Successfully parsed feature
 - `Error(ParseError)`: The line and the problem of the first error

 ## Example

 ### Parse a feature from a string <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/parse_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn minimal_feature_is_named_demo() -> Result(AssertionResult, String) {
   let content =
     \"@smoke\\n\"
     <> \"Feature: Demo\\n\"
     <> \"\\n\"
     <> \"  Scenario: One\\n\"
     <> \"    Given a thing\\n\"

   let assert Ok(feature) = parser.parse_string(content)

   feature.name
   |> should
   |> be_equal(\"Demo\")
   |> or_fail_with(\"expected feature name Demo\")
 }
 ```
").
parse_string(Content) ->
    _pipe = Content,
    _pipe@1 = tokenize(_pipe),
    parse_document(_pipe@1).

-spec parse_file_content(binary(), binary()) -> {ok, dream_test@gherkin@types:feature()} | {error, feature_file_error()}.
parse_file_content(Path, Content) ->
    case parse_string(Content) of
        {ok, Feature} ->
            {ok, {feature, erlang:element(2, Feature), {some, Path}, erlang:element(4, Feature), erlang:element(5, Feature), erlang:element(6, Feature), erlang:element(7, Feature), erlang:element(8, Feature)}};

        {error, Error} ->
            {error, {invalid_feature_file, Path, Error}}
    end.

-spec parse_file(binary()) -> {ok, dream_test@gherkin@types:feature()} | {error, feature_file_error()}.
-doc(~" Parse a `.feature` file from disk.

 Reads the file and parses its contents into a Feature. The `source` field
 of the Feature is the path.

 ## Parameters

 - `path`: Path to the `.feature` file

 ## Returns

 - `Ok(Feature)`: Successfully parsed feature
 - `Error(UnreadableFeatureFile(..))`: The file could not be read
 - `Error(InvalidFeatureFile(..))`: The content is not valid Gherkin

 ## Example

 ### Parse a feature file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/parse_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/gherkin/types.{type Feature}

 pub fn cart_feature() -> Feature {
   let assert Ok(feature) = parser.parse_file(\"test/cart.feature\")
   feature
 }
 ```
").
parse_file(Path) ->
    case dream_test_file_ffi:read_file(Path) of
        {ok, Content} ->
            parse_file_content(Path, Content);

        {error, Error} ->
            {error, {unreadable_feature_file, Error}}
    end.

-spec token_kind_to_string(token_kind()) -> binary().
-doc(~" Describe a `TokenKind` in words, for error messages.

 ## Example

 ### Describe the end of the file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/token_kind_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn end_of_file_has_a_description() -> Result(AssertionResult, String) {
   parser.token_kind_to_string(parser.EndOfFile)
   |> should
   |> be_equal(\"the end of the file\")
   |> or_fail_with(\"expected the end of file description\")
 }
 ```
").
token_kind_to_string(Kind) ->
    case Kind of
        feature_line ->
            ~"a Feature line";

        rule_line ->
            ~"a Rule line";

        background_line ->
            ~"a Background line";

        scenario_line ->
            ~"a Scenario line";

        examples_line ->
            ~"an Examples line";

        step_line ->
            ~"a step";

        table_row ->
            ~"a table row";

        doc_string_separator ->
            ~"a DocString separator";

        tag_line ->
            ~"a tag line";

        end_of_file ->
            ~"the end of the file"
    end.

-spec join_or(list(token_kind())) -> binary().
join_or(Kinds) ->
    case Kinds of
        [] ->
            ~"nothing";

        [Only] ->
            token_kind_to_string(Only);

        [First, Last] ->
            <<<<(token_kind_to_string(First))/binary, " or "/utf8>>/binary, (token_kind_to_string(Last))/binary>>;

        [First@1 | Rest] ->
            <<<<(token_kind_to_string(First@1))/binary, ", "/utf8>>/binary, (join_or(Rest))/binary>>
    end.

-spec problem_to_string(parse_problem()) -> binary().
-doc(~" Render a `ParseProblem` as a human-readable message.

 ## Example

 ### Describe a parse problem <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/problem_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn repeated_doc_string_has_a_message() -> Result(AssertionResult, String) {
   parser.problem_to_string(parser.RepeatedDocString)
   |> should
   |> be_equal(\"Step cannot have more than one DocString\")
   |> or_fail_with(\"expected the repeated DocString message\")
 }
 ```
").
problem_to_string(Problem) ->
    case Problem of
        missing_feature ->
            ~"No Feature found in content";

        {unexpected_line, Text, Expected} ->
            <<<<<<<<"Found \""/utf8, Text/binary>>/binary, "\", but expected "/utf8>>/binary, (join_or(Expected))/binary>>/binary, "."/utf8>>;

        {unexpected_end_of_file, Expected@1} ->
            <<<<"The file ends here, but expected "/utf8, (join_or(Expected@1))/binary>>/binary, "."/utf8>>;

        {unclosed_doc_string, Opened_on_line} ->
            <<<<"The DocString that starts on line "/utf8, (erlang:integer_to_binary(Opened_on_line))/binary>>/binary, " is not closed"/utf8>>;

        {inconsistent_cell_count, Expected_cells, Found_cells} ->
            <<<<<<<<"This table row has "/utf8, (erlang:integer_to_binary(Found_cells))/binary>>/binary, " cells, but the first row of the table has "/utf8>>/binary, (erlang:integer_to_binary(Expected_cells))/binary>>/binary, " cells"/utf8>>;

        {tag_contains_whitespace, Tag} ->
            <<<<"The tag \"@"/utf8, Tag/binary>>/binary, "\" contains whitespace. A tag cannot contain whitespace."/utf8>>;

        {unsupported_language, Language} ->
            <<<<"The language \""/utf8, Language/binary>>/binary, "\" is not supported. dream_test supports only English (\"en\")."/utf8>>;

        repeated_doc_string ->
            ~"Step cannot have more than one DocString";

        {missing_previous_step, Keyword, Text@1} ->
            <<<<<<<<"\""/utf8, (dream_test@gherkin@types:keyword_to_string(Keyword))/binary>>/binary, " "/utf8>>/binary, Text@1/binary>>/binary, "\" has no step before it. And, But and * take the phase of the step before them, so the first step of a Background, or of a Scenario with no Background steps, must use Given, When or Then."/utf8>>
    end.

-spec parse_error_to_string(parse_error()) -> binary().
-doc(~" Render a `ParseError` as `line N: <problem>`.

 ## Example

 ### Render a missing Feature error <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/parse_error_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn missing_feature_error_names_line_one() -> Result(AssertionResult, String) {
   parser.parse_error_to_string(parser.ParseError(
     line: 1,
     problem: parser.MissingFeature,
   ))
   |> should
   |> be_equal(\"line 1: No Feature found in content\")
   |> or_fail_with(\"expected the rendered parse error\")
 }
 ```
").
parse_error_to_string(Error) ->
    <<<<<<"line "/utf8, (erlang:integer_to_binary(erlang:element(2, Error)))/binary>>/binary, ": "/utf8>>/binary, (problem_to_string(erlang:element(3, Error)))/binary>>.

-spec feature_file_error_to_string(feature_file_error()) -> binary().
-doc(~" Render a `FeatureFileError` as a human-readable message.

 An invalid file gives `<path>: line N: <problem>`. An unreadable file
 gives `Failed to read feature file: <reason>`. A pattern without files
 gives `No feature files match the pattern \"<pattern>\"`. A pattern that
 cannot be searched gives
 `Cannot search for feature files with the pattern \"<pattern>\": <reason>`.

 ## Example

 ### Render a feature file error <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/parser/feature_file_error_to_string.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/parser
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn file_error_names_the_path() -> Result(AssertionResult, String) {
   parser.feature_file_error_to_string(parser.InvalidFeatureFile(
     path: \"test/cart.feature\",
     error: parser.ParseError(line: 1, problem: parser.MissingFeature),
   ))
   |> should
   |> be_equal(\"test/cart.feature: line 1: No Feature found in content\")
   |> or_fail_with(\"expected the rendered file error\")
 }
 ```
").
feature_file_error_to_string(Error) ->
    case Error of
        {unreadable_feature_file, Error@1} ->
            <<"Failed to read feature file: "/utf8, (dream_test@file:error_to_string(Error@1))/binary>>;

        {invalid_feature_file, Path, Error@2} ->
            <<<<Path/binary, ": "/utf8>>/binary, (parse_error_to_string(Error@2))/binary>>;

        {no_matching_feature_files, Pattern} ->
            <<<<"No feature files match the pattern \""/utf8, Pattern/binary>>/binary, "\""/utf8>>;

        {invalid_feature_file_pattern, Pattern@1, Reason} ->
            <<<<<<"Cannot search for feature files with the pattern \""/utf8, Pattern@1/binary>>/binary, "\": "/utf8>>/binary, Reason/binary>>
    end.

