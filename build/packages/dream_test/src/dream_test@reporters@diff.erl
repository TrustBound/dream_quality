-module(dream_test@reporters@diff).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([lines/2, should_diff/2, format/4]).
-export_type([diff_line/0, token/0, comparison/0, walk/0, walk_step/0, entry/0, style/0]).
-moduledoc(~" Line diffs of an expected text and an actual text.

 The BDD and Gherkin reporters show a failure whose expected or actual
 text has more than one line as a line diff, in place of the `Expected:`
 and `Actual:` lines. A custom reporter can do the same with this module.

 A diff line starts with `-` for a line of the expected text only, `+`
 for a line of the actual text only, and two spaces for a line in both.
 Lines more than 3 lines from a change are hidden behind one
 `... N unchanged lines` line.

 ### A diff in a failure report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/diff/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/diff

 pub fn receipt_diff() -> String {
   diff.format(
     expected: \"coffee 3.50\\ncroissant 2.75\\nTOTAL 6.25\",
     actual: \"coffee 3.50\\ncroissant 2.95\\nTOTAL 6.45\",
     indent: \"\",
     color: False,
   )
   // -> \"Diff (- expected, + actual):\\n    coffee 3.50\\n  - croissant 2.75\\n  - TOTAL 6.25\\n  + croissant 2.95\\n  + TOTAL 6.45\\n\"
 }
 ```

 ## Limits

 - The diff is a longest common subsequence of the lines. The common
   lines at the start and at the end are matched first. When the lines
   between them make more than 1,000,000 pairs (for example 1,001
   changed lines against 1,000), they are not matched one by one: they
   show as removed lines, then added lines, and `format` says so.
 - `format` shows at most 100 diff lines, then one
   `... N more lines of the diff` line.").

-type diff_line() :: {same, binary()} | {removed, binary()} | {added, binary()} | no_newline_at_end.

-type token() :: {token, binary(), boolean()}.

-type comparison() :: {comparison, list(diff_line()), boolean()}.

-type walk() :: {walk, list(integer()), list(integer()), list(list(integer())), integer()}.

-type walk_step() :: {walk_step, token(), list(token()), token(), list(token())}.

-type entry() :: {shown, diff_line()} | {hidden, integer()}.

-type style() :: plain | dim | expected_style | actual_style.

-spec same_line(token()) -> diff_line().
same_line(Token) ->
    {same, erlang:element(2, Token)}.

-spec newline_marker(token()) -> list(diff_line()).
newline_marker(Token) ->
    case erlang:element(3, Token) of
        true ->
            [];

        false ->
            [no_newline_at_end]
    end.

-spec added_lines(token()) -> list(diff_line()).
added_lines(Token) ->
    [{added, erlang:element(2, Token)} | newline_marker(Token)].

-spec removed_lines(token()) -> list(diff_line()).
removed_lines(Token) ->
    [{removed, erlang:element(2, Token)} | newline_marker(Token)].

-spec first_row(list(list(integer()))) -> list(integer()).
first_row(Rows) ->
    _pipe = gleam@list:first(Rows),
    gleam@result:unwrap(_pipe, []).

-spec move_right(walk()) -> walk().
move_right(Position) ->
    {walk, gleam@list:drop(erlang:element(2, Position), 1), gleam@list:drop(erlang:element(3, Position), 1), erlang:element(4, Position), erlang:element(5, Position) + 1}.

-spec move_down(walk()) -> walk().
move_down(Position) ->
    {walk, erlang:element(3, Position), gleam@list:drop(first_row(erlang:element(4, Position)), erlang:element(5, Position)), gleam@list:drop(erlang:element(4, Position), 1), erlang:element(5, Position)}.

-spec first_value(list(integer())) -> integer().
first_value(Row) ->
    _pipe = gleam@list:first(Row),
    gleam@result:unwrap(_pipe, 0).

-spec walk_step(walk_step(), list(token()), list(token()), walk(), list(diff_line())) -> list(diff_line()).
walk_step(Step, Expected, Actual, Position, Lines_newest_first) ->
    Down = first_value(erlang:element(3, Position)),
    Right = first_value(gleam@list:drop(erlang:element(2, Position), 1)),
    case {erlang:element(2, Step) =:= erlang:element(4, Step), Down >= Right} of
        {true, _} ->
            walk(erlang:element(3, Step), erlang:element(5, Step), move_right(move_down(Position)), [same_line(erlang:element(2, Step)) | Lines_newest_first]);

        {false, true} ->
            walk(erlang:element(3, Step), Actual, move_down(Position), lists:append(lists:reverse(removed_lines(erlang:element(2, Step))), Lines_newest_first));

        {false, false} ->
            walk(Expected, erlang:element(5, Step), move_right(Position), lists:append(lists:reverse(added_lines(erlang:element(4, Step))), Lines_newest_first))
    end.

-spec walk(list(token()), list(token()), walk(), list(diff_line())) -> list(diff_line()).
walk(Expected, Actual, Position, Lines_newest_first) ->
    case {Expected, Actual} of
        {[], _} ->
            lists:append(lists:reverse(Lines_newest_first), gleam@list:flat_map(Actual, fun added_lines/1));

        {_, []} ->
            lists:append(lists:reverse(Lines_newest_first), gleam@list:flat_map(Expected, fun removed_lines/1));

        {[Expected_token | Expected_rest], [Actual_token | Actual_rest]} ->
            walk_step({walk_step, Expected_token, Expected_rest, Actual_token, Actual_rest}, Expected, Actual, Position, Lines_newest_first)
    end.

-spec below_row(list(list(integer()))) -> list(integer()).
below_row(Rows) ->
    lists:reverse(first_row(Rows)).

-spec cell(boolean(), integer(), integer(), integer()) -> integer().
cell(Same, Diagonal, Down, Right) ->
    case Same of
        true ->
            Diagonal + 1;

        false ->
            gleam@int:max(Down, Right)
    end.

-spec row_loop(token(), list(token()), list(integer()), integer(), list(integer())) -> list(integer()).
row_loop(Token, Actual_reversed, Below_reversed, Right, Row) ->
    case {Actual_reversed, Below_reversed} of
        {[Actual_token | Actual_rest], [Diagonal, Down | Below_rest]} ->
            Value = cell(Token =:= Actual_token, Diagonal, Down, Right),
            row_loop(Token, Actual_rest, [Down | Below_rest], Value, [Value | Row]);

        {_, _} ->
            Row
    end.

-spec row_above(token(), list(token()), list(integer())) -> list(integer()).
-doc(~" The row for `token`, from the row below it, both read from the last
 column to the first. `below_reversed` starts with the value of the last
 column, which is 0.").
row_above(Token, Actual_reversed, Below_reversed) ->
    row_loop(Token, Actual_reversed, Below_reversed, 0, [0]).

-spec match_middle(list(token()), list(token())) -> list(diff_line()).
-doc(~" The diff of two lists of tokens, from a table of the lengths of the
 longest common subsequences of their ends. Row `i` holds, for each `j`,
 the length for `expected` from `i` and `actual` from `j`.").
match_middle(Expected, Actual) ->
    Actual_reversed = lists:reverse(Actual),
    Last_row = gleam@list:repeat(0, erlang:length(Actual) + 1),
    Rows = gleam@list:fold(lists:reverse(Expected), [Last_row], fun(Rows_below, Token) ->
        [row_above(Token, Actual_reversed, below_row(Rows_below)) | Rows_below]
    end),
    walk(Expected, Actual, {walk, first_row(Rows), first_row(gleam@list:drop(Rows, 1)), gleam@list:drop(Rows, 2), 0}, []).

-spec common_start(list(token()), list(token()), list(token())) -> {list(token()), list(token()), list(token())}.
-doc(~" The tokens that both lists start with, newest first, and the rest of
 each list.").
common_start(Expected, Actual, Common_newest_first) ->
    case {Expected, Actual} of
        {[Expected_token | Expected_rest], [Actual_token | Actual_rest]} when Expected_token =:= Actual_token ->
            common_start(Expected_rest, Actual_rest, [Expected_token | Common_newest_first]);

        {_, _} ->
            {lists:reverse(Common_newest_first), Expected, Actual}
    end.

-spec last_without_newline(list(binary()), boolean()) -> list(token()).
-doc(~" The tokens of the lines of a text with no final newline: only the last
 line has no newline, and only when the newline matters.").
last_without_newline(Parts, Newline_matters) ->
    Last_index = erlang:length(Parts) - 1,
    gleam@list:index_map(Parts, fun(Part, Index) ->
        {token, Part, (Index /= Last_index) orelse not Newline_matters}
    end).

-spec tokens(binary(), boolean()) -> list(token()).
tokens(Text, Newline_matters) ->
    case {Text, gleam_stdlib:string_ends_with(Text, ~"\n")} of
        {~"", _} ->
            [];

        {_, true} ->
            _pipe = gleam@string:drop_end(Text, 1),
            _pipe@1 = gleam@string:split(_pipe, ~"\n"),
            gleam@list:map(_pipe@1, fun(_capture) ->
                {token, _capture, true}
            end);

        {_, false} ->
            last_without_newline(gleam@string:split(Text, ~"\n"), Newline_matters)
    end.

-spec compare(binary(), binary()) -> comparison().
compare(Expected, Actual) ->
    Newline_matters = gleam_stdlib:string_ends_with(Expected, ~"\n") /= gleam_stdlib:string_ends_with(Actual, ~"\n"),
    Expected_tokens = tokens(Expected, Newline_matters),
    Actual_tokens = tokens(Actual, Newline_matters),
    {Prefix, Expected_after, Actual_after} = common_start(Expected_tokens, Actual_tokens, []),
    {Suffix_reversed, Expected_middle_reversed, Actual_middle_reversed} = common_start(lists:reverse(Expected_after), lists:reverse(Actual_after), []),
    Expected_middle = lists:reverse(Expected_middle_reversed),
    Actual_middle = lists:reverse(Actual_middle_reversed),
    Pairs = erlang:length(Expected_middle) * erlang:length(Actual_middle),
    Matched = Pairs =< 1000000,
    Middle = case Matched of
        true ->
            match_middle(Expected_middle, Actual_middle);

        false ->
            lists:append(gleam@list:flat_map(Expected_middle, fun removed_lines/1), gleam@list:flat_map(Actual_middle, fun added_lines/1))
    end,
    {comparison, lists:append([gleam@list:map(Prefix, fun same_line/1), Middle, gleam@list:map(lists:reverse(Suffix_reversed), fun same_line/1)]), Matched}.

-spec lines(binary(), binary()) -> list(diff_line()).
-doc(~" The line diff of `expected` against `actual`.

 A newline separates two lines, and a newline at the end of a text ends
 its last line, so `\"a\\nb\"` and `\"a\\nb\\n\"` both have the lines `a` and
 `b`. When only one of the two texts ends with a newline, its last line
 differs from the last line of the other text, and `NoNewlineAtEnd`
 follows the line that has no newline. Trailing whitespace is part of a
 line, so `\"a \"` and `\"a\"` differ.

 The removed lines of a change come before its added lines.

 ## Parameters

 - `expected`: the text that the test expected
 - `actual`: the text that the test got

 ## Returns

 Every line of both texts, in order, with no line hidden.

 ## Example

 ### Diff two texts <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/diff/lines.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/diff.{type DiffLine}

 pub fn one_changed_line() -> List(DiffLine) {
   diff.lines(expected: \"a\\nb\\nc\", actual: \"a\\nB\\nc\")
   // -> [Same(\"a\"), Removed(\"b\"), Added(\"B\"), Same(\"c\")]
 }
 ```").
lines(Expected, Actual) ->
    erlang:element(2, compare(Expected, Actual)).

-spec should_diff(binary(), binary()) -> boolean().
-doc(~" Whether a reporter shows `expected` and `actual` as a diff: when either
 text has more than one line, or when the two texts differ only in
 whitespace at their ends, which the `Expected:` and `Actual:` lines do
 not show.

 ## Parameters

 - `expected`: the text that the test expected
 - `actual`: the text that the test got

 ## Returns

 `True` when a diff shows the difference better than two lines do.

 ## Example

 ### Choose between a diff and two lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/diff/should_diff.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/diff

 pub fn two_lines_show_as_a_diff() -> Bool {
   diff.should_diff(expected: \"a\\nb\", actual: \"a\\nc\")
   // -> True
 }

 pub fn one_line_shows_as_two_lines() -> Bool {
   diff.should_diff(expected: \"1\", actual: \"2\")
   // -> False
 }
 ```").
should_diff(Expected, Actual) ->
    (gleam_stdlib:contains_string(Expected, ~"\n") orelse gleam_stdlib:contains_string(Actual, ~"\n")) orelse ((Expected /= Actual) andalso (gleam@string:trim_end(Expected) =:= gleam@string:trim_end(Actual))).

-spec more_lines_note(integer(), binary(), boolean()) -> binary().
more_lines_note(Count, Line_indent, Color) ->
    case Count of
        0 ->
            ~"";

        _ ->
            <<<<Line_indent/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, <<<<"... "/utf8, (erlang:integer_to_binary(Count))/binary>>/binary, " more lines of the diff"/utf8>>))/binary>>/binary, "\n"/utf8>>
    end.

-spec styled(boolean(), style(), binary()) -> binary().
styled(Color, Style, Text) ->
    case Style of
        plain ->
            Text;

        dim ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, Text);

        expected_style ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:green/1, Text);

        actual_style ->
            dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:red/1, Text)
    end.

-spec count_lines(integer(), binary()) -> binary().
count_lines(Count, Noun) ->
    case Count of
        1 ->
            <<"1 "/utf8, Noun/binary>>;

        _ ->
            <<<<<<(erlang:integer_to_binary(Count))/binary, " "/utf8>>/binary, Noun/binary>>/binary, "s"/utf8>>
    end.

-spec split_trailing_whitespace(list(binary()), list(binary())) -> {list(binary()), list(binary())}.
-doc(~" The visible marks of the whitespace at the start of `reversed`, in
 text order, and the rest of `reversed`.").
split_trailing_whitespace(Reversed, Marks) ->
    case Reversed of
        [~" " | Rest] ->
            split_trailing_whitespace(Rest, [~"·" | Marks]);

        [~"\t" | Rest@1] ->
            split_trailing_whitespace(Rest@1, [~"→" | Marks]);

        [~"\r" | Rest@2] ->
            split_trailing_whitespace(Rest@2, [~"␍" | Marks]);

        _ ->
            {Marks, Reversed}
    end.

-spec show_trailing_whitespace(binary()) -> binary().
-doc(~" The text with its trailing spaces, tabs and carriage returns shown as
 `·`, `→` and `␍`.").
show_trailing_whitespace(Text) ->
    {Trailing, Rest_reversed} = split_trailing_whitespace(lists:reverse(gleam@string:to_graphemes(Text)), []),
    <<(erlang:list_to_binary(lists:reverse(Rest_reversed)))/binary, (erlang:list_to_binary(Trailing))/binary>>.

-spec entry_text(entry()) -> {binary(), style()}.
entry_text(Entry) ->
    case Entry of
        {shown, {same, Text}} ->
            {<<"  "/utf8, Text/binary>>, plain};

        {shown, {removed, Text@1}} ->
            {<<"- "/utf8, (show_trailing_whitespace(Text@1))/binary>>, expected_style};

        {shown, {added, Text@2}} ->
            {<<"+ "/utf8, (show_trailing_whitespace(Text@2))/binary>>, actual_style};

        {shown, no_newline_at_end} ->
            {~"\\ No newline at end of text", dim};

        {hidden, Count} ->
            {<<"... "/utf8, (count_lines(Count, ~"unchanged line"))/binary>>, dim}
    end.

-spec render_entry(entry(), binary(), boolean()) -> binary().
-doc(~" A diff line with its indent. An empty same line is an empty line, so
 the report has no trailing spaces.").
render_entry(Entry, Line_indent, Color) ->
    {Text, Style} = entry_text(Entry),
    case gleam@string:trim_end(Text) of
        ~"" ->
            ~"\n";

        Trimmed ->
            <<<<Line_indent/binary, (styled(Color, Style, Trimmed))/binary>>/binary, "\n"/utf8>>
    end.

-spec match_note(boolean(), binary(), boolean()) -> binary().
match_note(Matched, Line_indent, Color) ->
    case Matched of
        true ->
            ~"";

        false ->
            <<<<Line_indent/binary, (dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"(too large to match line by line: the changed lines show as removed, then added)"))/binary>>/binary, "\n"/utf8>>
    end.

-spec add_entry(list(entry()), {diff_line(), {integer(), integer()}}) -> list(entry()).
add_entry(Entries_newest_first, Line_and_distances) ->
    {Line, {After_change, Before_change}} = Line_and_distances,
    Shown = gleam@int:min(After_change, Before_change) =< 3,
    case {Shown, Entries_newest_first} of
        {true, _} ->
            [{shown, Line} | Entries_newest_first];

        {false, [{hidden, Count} | Rest]} ->
            [{hidden, Count + 1} | Rest];

        {false, _} ->
            [{hidden, 1} | Entries_newest_first]
    end.

-spec distances(list(diff_line()), integer(), list(integer())) -> list(integer()).
-doc(~" For each line, how many lines it is from the nearest change before it,
 at most `context_lines + 1`. A change is 0 lines from itself.").
distances(Lines, Previous, Distances_newest_first) ->
    case Lines of
        [] ->
            lists:reverse(Distances_newest_first);

        [{same, _} | Rest] ->
            Distance = gleam@int:min(Previous + 1, 3 + 1),
            distances(Rest, Distance, [Distance | Distances_newest_first]);

        [_ | Rest@1] ->
            distances(Rest@1, 0, [0 | Distances_newest_first])
    end.

-spec collapse(list(diff_line())) -> list(entry()).
-doc(~" Hide the same lines more than `context_lines` lines from a change.").
collapse(Lines) ->
    After_change = distances(Lines, 3 + 1, []),
    Before_change = lists:reverse(distances(lists:reverse(Lines), 3 + 1, [])),
    _pipe = gleam@list:zip(Lines, gleam@list:zip(After_change, Before_change)),
    _pipe@1 = gleam@list:fold(_pipe, [], fun add_entry/2),
    lists:reverse(_pipe@1).

-spec format(binary(), binary(), binary(), boolean()) -> binary().
-doc(~" The diff of `expected` against `actual` as report text.

 The first line is `Diff (- expected, + actual):` at `indent`. Each diff
 line follows at `indent` and two more spaces: `- ` and the line for a
 removed line, `+ ` and the line for an added line, two spaces and the
 line for a line in both texts. Same lines more than 3 lines from a
 change are hidden behind one `... N unchanged lines` line. A removed or
 added line shows its trailing spaces as `·`, tabs as `→` and carriage
 returns as `␍`. `\\ No newline at end of text` follows a last line that
 has no newline when the other text has one.

 At most 100 diff lines show, then `... N more lines of the diff`. When
 the changed lines are too many to match one by one, a note under the
 first line says so. Every line ends with a newline.

 With `color`, the first line and the hidden lines are dim, removed lines
 are green and added lines are red, as the `Expected` and `Actual` values
 of the reporters. The `-` and `+` marks make the text clear with no
 color.

 ## Parameters

 - `expected`: the text that the test expected
 - `actual`: the text that the test got
 - `indent`: the text in front of the first line
 - `color`: whether to add ANSI colors

 ## Returns

 The diff as lines of text.

 ## Example

 ### Format a diff with a missing final newline <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/reporters/diff/format.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/reporters/diff

 pub fn final_newline_diff() -> String {
   diff.format(expected: \"a\\nb\\n\", actual: \"a\\nb\", indent: \"\", color: False)
   // -> \"Diff (- expected, + actual):\\n    a\\n  - b\\n  + b\\n  \\\\ No newline at end of text\\n\"
 }
 ```").
format(Expected, Actual, Indent, Color) ->
    Comparison = compare(Expected, Actual),
    Line_indent = <<Indent/binary, "  "/utf8>>,
    Entries = collapse(erlang:element(2, Comparison)),
    Shown = gleam@list:take(Entries, 100),
    More_count = erlang:length(Entries) - erlang:length(Shown),
    erlang:list_to_binary([Indent, dream_test@reporters@ansi:apply_if(Color, fun dream_test@reporters@ansi:dim/1, ~"Diff (- expected, + actual):"), ~"\n", match_note(erlang:element(3, Comparison), Line_indent, Color), erlang:list_to_binary(gleam@list:map(Shown, fun(_capture) ->
        render_entry(_capture, Line_indent, Color)
    end)), more_lines_note(More_count, Line_indent, Color)]).

