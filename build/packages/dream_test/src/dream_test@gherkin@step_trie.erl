-module(dream_test@gherkin@step_trie).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, tokenize_step_text/1, parse_step_pattern/1, insert/4, lookup/3]).
-export_type([step_segment/0, captured_value/0, step_trie_node/1, step_trie/1, step_match/1, word_start/0, word_lookup/0, placeholder_match/0, fraction/0]).
-moduledoc(~" Fast step-definition lookup using Cucumber-Expression-style placeholders.

 This is the data structure behind `dream_test/gherkin/steps`. It finds
 the step definition for a line of step text.

 ## Words

 Step text and step patterns are split into words by one function,
 `tokenize_step_text`. A space ends a word. A double-quoted run, such as
 `\"Red Widget\"`, stays in one word with its spaces. A quoted run starts
 at a double quote at the start of a word, also after `(` or `[`. It
 ends at a double quote before a space, the end of the text, or closing
 punctuation (`,` `.` `)` `]` `;` `:` `!` `?`). So the quote in `O\"Brien`
 or `5\"` is an ordinary character, and `\"apple\", \"banana\"` is two words. Because both sides use
 the same split, a pattern without placeholders always matches its own
 text.

 ## Placeholder syntax

 - `{int}`: an integer, such as `42` or `-5`
 - `{float}`: a number as Cucumber reads it: an optional sign, digits
   with an optional `.` and digits (or `.` and digits alone), and an
   optional exponent, such as `3.14`, `-0.5`, `20`, `.5` or `1.5e-3`.
   `5.`, `1,000` and `NaN` are not numbers
 - `{string}`: a double-quoted string, such as `\"hello world\"`. The
   capture does not include the quotes.
 - `{word}`: a run of characters with no space, such as `alice` or `user42`
 - `{}`: any text in one word

 A placeholder can have literal text before or after it in the same word.
 For example, `${float}USD` matches `$19.99USD` and captures `19.99` as a
 float. A space in a pattern must be a space in the text: `$ {float}` does
 not match `$19.99`.

 ## Priority

 When more than one pattern matches a step, lookup compares the words from
 left to right and takes the pattern with the more specific word at the
 first word where they differ:

 1. A word with no placeholders comes first.
 2. Then a word with more segments (literal text and placeholders) comes
    first. `{int}%` comes before `{word}`.
 3. Then the segments are compared from left to right. Literal text comes
    before `{string}`, then `{int}`, `{float}`, `{word}` and `{}`. Longer
    literal text comes before shorter literal text.

 If the most specific word leads to no match for the rest of the step,
 lookup tries the next word in this order. So lookup finds a match whenever
 one exists.

 ## Example

 ### Look up a step with a float capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/lookup.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie
 import dream_test/gherkin/types.{ThenPhase}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/option.{Some}
 import gleam/result

 pub fn total_usd_captures_a_float() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   use trie <- result.try(
     step_trie.new()
     |> step_trie.insert(
       phase: ThenPhase,
       pattern: \"the total is ${float}USD\",
       handler: \"total_usd\",
     ),
   )

   step_trie.lookup(trie, ThenPhase, \"the total is $19.99USD\")
   |> should
   |> be_equal(
     Some(
       step_trie.StepMatch(handler: \"total_usd\", captures: [
         step_trie.CapturedFloat(19.99),
       ]),
     ),
   )
   |> or_fail_with(\"expected float capture for $19.99USD\")
 }
 ```").

-type step_segment() :: {literal_text, binary()} | int_param | float_param | string_param | word_param | any_param.

-type captured_value() :: {captured_int, integer()} | {captured_float, float()} | {captured_string, binary()} | {captured_word, binary()}.

-opaque step_trie_node(MIX) :: {step_trie_node, gleam@dict:dict(dream_test@gherkin@types:step_phase(), MIX), gleam@dict:dict(binary(), step_trie_node(MIX)), list({list(step_segment()), step_trie_node(MIX)})}.

-opaque step_trie(MIY) :: {step_trie, step_trie_node(MIY)}.

-type step_match(MIZ) :: {step_match, MIZ, list(captured_value())}.

-type word_start() :: at_word_start | past_word_start.

-type word_lookup() :: {word_lookup, dream_test@gherkin@types:step_phase(), binary(), list(binary()), list(captured_value())}.

-type placeholder_match() :: {placeholder_match, fun((binary()) -> {ok, captured_value()} | {error, nil}), list(step_segment()), binary(), list(captured_value())}.

-type fraction() :: no_fraction | {fraction, binary()}.

-spec empty_node() -> step_trie_node(any()).
-doc(~" Create an empty trie node.").
empty_node() ->
    {step_trie_node, maps:new(), maps:new(), []}.

-spec new() -> step_trie(any()).
-doc(~" Create a new empty step trie.

 Returns a trie with no step definitions.

 ## Example

 ### Insert a pattern into a new trie <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie.{type StepTrie}
 import dream_test/gherkin/types.{GivenPhase}

 pub fn empty_cart_trie() -> Result(StepTrie(String), String) {
   step_trie.new()
   |> step_trie.insert(
     phase: GivenPhase,
     pattern: \"I have an empty cart\",
     handler: \"empty\",
   )
 }
 ```
").
new() ->
    {step_trie, empty_node()}.

-spec duplicate_definition_message(dream_test@gherkin@types:step_phase(), binary()) -> binary().
duplicate_definition_message(Phase, Pattern) ->
    <<<<<<<<"Duplicate step definition: "/utf8, (dream_test@gherkin@types:phase_to_string(Phase))/binary>>/binary, " \""/utf8>>/binary, Pattern/binary>>/binary, "\" is already defined. Each pattern can have one definition for each of Given, When and Then."/utf8>>.

-spec segment_rank(step_segment()) -> integer().
segment_rank(Segment) ->
    case Segment of
        {literal_text, _} ->
            0;

        string_param ->
            1;

        int_param ->
            2;

        float_param ->
            3;

        word_param ->
            4;

        any_param ->
            5
    end.

-spec literal_text(step_segment()) -> binary().
literal_text(Segment) ->
    case Segment of
        {literal_text, Text} ->
            Text;

        _ ->
            ~""
    end.

-spec compare_segments(step_segment(), step_segment()) -> gleam@order:order().
compare_segments(Left, Right) ->
    Left_text = literal_text(Left),
    Right_text = literal_text(Right),
    _pipe = gleam@int:compare(segment_rank(Left), segment_rank(Right)),
    _pipe@1 = gleam@order:break_tie(_pipe, gleam@int:compare(string:length(Right_text), string:length(Left_text))),
    gleam@order:break_tie(_pipe@1, gleam@string:compare(Left_text, Right_text)).

-spec compare_segment_lists(list(step_segment()), list(step_segment())) -> gleam@order:order().
-doc(~" Compare two segment lists of the same length from left to right.").
compare_segment_lists(Left, Right) ->
    case {Left, Right} of
        {[Left_first | Left_rest], [Right_first | Right_rest]} ->
            _pipe = compare_segments(Left_first, Right_first),
            gleam@order:break_tie(_pipe, compare_segment_lists(Left_rest, Right_rest));

        {_, _} ->
            eq
    end.

-spec compare_pattern_children({list(step_segment()), step_trie_node(MKQ)}, {list(step_segment()), step_trie_node(MKQ)}) -> gleam@order:order().
-doc(~" Order two pattern children by priority. The child that lookup tries first
 is `Lt`.").
compare_pattern_children(Left, Right) ->
    _pipe = gleam@int:compare(erlang:length(erlang:element(1, Right)), erlang:length(erlang:element(1, Left))),
    gleam@order:break_tie(_pipe, compare_segment_lists(erlang:element(1, Left), erlang:element(1, Right))).

-spec existing_or_empty({ok, step_trie_node(MKK)} | {error, nil}) -> step_trie_node(MKK).
existing_or_empty(Found) ->
    case Found of
        {ok, Existing} ->
            Existing;

        {error, nil} ->
            empty_node()
    end.

-spec insert_handler_at_node(step_trie_node(MJQ), dream_test@gherkin@types:step_phase(), MJQ) -> {ok, step_trie_node(MJQ)} | {error, nil}.
-doc(~" A node holds one handler for each phase. A second handler for the same
 phase is a duplicate step definition.").
insert_handler_at_node(Node, Phase, Handler) ->
    case gleam@dict:has_key(erlang:element(2, Node), Phase) of
        true ->
            {error, nil};

        false ->
            {ok, {step_trie_node, gleam@dict:insert(erlang:element(2, Node), Phase, Handler), erlang:element(3, Node), erlang:element(4, Node)}}
    end.

-spec insert_pattern_word(step_trie_node(MKC), list(step_segment()), dream_test@gherkin@types:step_phase(), list(list(step_segment())), MKC) -> {ok, step_trie_node(MKC)} | {error, nil}.
insert_pattern_word(Node, Segments, Phase, Rest, Handler) ->
    Child = existing_or_empty(gleam@list:key_find(erlang:element(4, Node), Segments)),
    case insert_into_node(Child, Phase, Rest, Handler) of
        {ok, Updated_child} ->
            {ok, {step_trie_node, erlang:element(2, Node), erlang:element(3, Node), begin
                _pipe = erlang:element(4, Node),
                _pipe@1 = gleam@list:key_set(_pipe, Segments, Updated_child),
                gleam@list:sort(_pipe@1, fun compare_pattern_children/2)
            end}};

        {error, nil} ->
            {error, nil}
    end.

-spec insert_literal_word(step_trie_node(MJV), binary(), dream_test@gherkin@types:step_phase(), list(list(step_segment())), MJV) -> {ok, step_trie_node(MJV)} | {error, nil}.
insert_literal_word(Node, Word, Phase, Rest, Handler) ->
    Child = existing_or_empty(gleam_stdlib:map_get(erlang:element(3, Node), Word)),
    case insert_into_node(Child, Phase, Rest, Handler) of
        {ok, Updated_child} ->
            {ok, {step_trie_node, erlang:element(2, Node), gleam@dict:insert(erlang:element(3, Node), Word, Updated_child), erlang:element(4, Node)}};

        {error, nil} ->
            {error, nil}
    end.

-spec insert_into_node(step_trie_node(MJJ), dream_test@gherkin@types:step_phase(), list(list(step_segment())), MJJ) -> {ok, step_trie_node(MJJ)} | {error, nil}.
insert_into_node(Node, Phase, Words, Handler) ->
    case Words of
        [] ->
            insert_handler_at_node(Node, Phase, Handler);

        [[{literal_text, Word}] | Rest] ->
            insert_literal_word(Node, Word, Phase, Rest, Handler);

        [Segments | Rest@1] ->
            insert_pattern_word(Node, Segments, Phase, Rest@1, Handler)
    end.

-spec add_literal(list(step_segment()), binary()) -> list(step_segment()).
add_literal(Segments, Literal) ->
    case Literal of
        ~"" ->
            Segments;

        _ ->
            [{literal_text, Literal} | Segments]
    end.

-spec parse_placeholder(binary(), binary(), list(step_segment())) -> list(step_segment()).
-doc(~" `after` is the text after a `{`.").
parse_placeholder(After, Literal, Segments) ->
    case After of
        <<"int}"/utf8, Rest/binary>> ->
            parse_segments(Rest, ~"", [int_param | add_literal(Segments, Literal)]);

        <<"float}"/utf8, Rest@1/binary>> ->
            parse_segments(Rest@1, ~"", [float_param | add_literal(Segments, Literal)]);

        <<"string}"/utf8, Rest@2/binary>> ->
            parse_segments(Rest@2, ~"", [string_param | add_literal(Segments, Literal)]);

        <<"word}"/utf8, Rest@3/binary>> ->
            parse_segments(Rest@3, ~"", [word_param | add_literal(Segments, Literal)]);

        <<"}"/utf8, Rest@4/binary>> ->
            parse_segments(Rest@4, ~"", [any_param | add_literal(Segments, Literal)]);

        _ ->
            parse_segments(After, <<Literal/binary, "{"/utf8>>, Segments)
    end.

-spec parse_segments(binary(), binary(), list(step_segment())) -> list(step_segment()).
-doc(~" Walk a pattern word. `literal` holds the literal text since the last
 placeholder. `segments` holds the finished segments in reverse order.").
parse_segments(Remaining, Literal, Segments) ->
    case gleam@string:split_once(Remaining, ~"{") of
        {ok, {Before, After}} ->
            parse_placeholder(After, <<Literal/binary, Before/binary>>, Segments);

        {error, nil} ->
            add_literal(Segments, <<Literal/binary, Remaining/binary>>)
    end.

-spec parse_pattern_word(binary()) -> list(step_segment()).
parse_pattern_word(Word) ->
    _pipe = parse_segments(Word, ~"", []),
    lists:reverse(_pipe).

-spec word_start_after(word_start(), binary()) -> word_start().
-doc(~" The word start after `char` joins the word: only `(` and `[` keep the
 word at its start.").
word_start_after(Word_start, Char) ->
    case {Word_start, Char} of
        {at_word_start, ~"("} ->
            at_word_start;

        {at_word_start, ~"["} ->
            at_word_start;

        {_, _} ->
            past_word_start
    end.

-spec add_token_if_non_empty(list(binary()), binary()) -> list(binary()).
add_token_if_non_empty(Tokens, Token) ->
    case Token of
        ~"" ->
            Tokens;

        _ ->
            [Token | Tokens]
    end.

-spec quoted_run_ends_before(binary()) -> boolean().
-doc(~" True when the text after a quote is empty, or starts with a space or
 with punctuation that cannot start a word.").
quoted_run_ends_before(Rest) ->
    case gleam@string:first(Rest) of
        {error, nil} ->
            true;

        {ok, Next} ->
            gleam@list:contains([~" ", ~",", ~".", ~")", ~"]", ~";", ~":", ~"!", ~"?"], Next)
    end.

-spec finalize_tokens(list(binary()), binary()) -> list(binary()).
finalize_tokens(Tokens, Current) ->
    _pipe = add_token_if_non_empty(Tokens, Current),
    lists:reverse(_pipe).

-spec process_char(binary(), binary(), list(binary()), binary(), word_start(), boolean()) -> list(binary()).
-doc(~" A double quote starts a quoted run at the start of a word, or after
 opening brackets at the start of a word. It ends the run when a space,
 the end of the text, or closing punctuation comes next. Any other double
 quote is an ordinary character of the word.").
process_char(Char, Rest, Tokens, Current, Word_start, In_quotes) ->
    Ends_run = quoted_run_ends_before(Rest),
    case {Char, In_quotes, Word_start, Ends_run} of
        {~"\"", false, at_word_start, _} ->
            tokenize_preserving_quotes(Rest, Tokens, <<Current/binary, Char/binary>>, past_word_start, true);

        {~"\"", true, _, true} ->
            tokenize_preserving_quotes(Rest, Tokens, <<Current/binary, Char/binary>>, past_word_start, false);

        {~" ", false, _, _} ->
            Updated_tokens = add_token_if_non_empty(Tokens, Current),
            tokenize_preserving_quotes(Rest, Updated_tokens, ~"", at_word_start, false);

        {_, _, _, _} ->
            tokenize_preserving_quotes(Rest, Tokens, <<Current/binary, Char/binary>>, word_start_after(Word_start, Char), In_quotes)
    end.

-spec tokenize_preserving_quotes(binary(), list(binary()), binary(), word_start(), boolean()) -> list(binary()).
tokenize_preserving_quotes(Remaining, Tokens, Current, Word_start, In_quotes) ->
    case gleam_stdlib:string_pop_grapheme(Remaining) of
        {error, _} ->
            finalize_tokens(Tokens, Current);

        {ok, {Char, Rest}} ->
            process_char(Char, Rest, Tokens, Current, Word_start, In_quotes)
    end.

-spec tokenize_step_text(binary()) -> list(binary()).
-doc(~" Split step text, or a step pattern, into words.

 `lookup` uses this function for step text and `parse_step_pattern` uses it
 for patterns, so both are split in the same way.

 ## Rules

 1. A space ends a word. Two or more spaces do not make an empty word.
 2. A double-quoted run, such as `\"Red Widget\"`, stays in one word with its
    spaces and quotes.
 3. A quoted run starts at a double quote at the start of a word, also
    after `(` or `[`. It ends at a double quote before a space, before
    the end of the text, or before one of `,` `.` `)` `]` `;` `:` `!`
    `?`. So `I add \"apple\", \"banana\"` gives the words `\"apple\",` and
    `\"banana\"`, and `call (\"hello world\")` gives `(\"hello world\")`.
 4. Any other double quote is an ordinary character: in
    `the input 5\" is valid` and `O\"Brien says \"hi\"`, the words are
    `5\"` and `O\"Brien`.

 ## Example

 ### Split step text into words <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/tokenize_step_text.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn quoted_run_stays_one_word() -> Result(AssertionResult, String) {
   step_trie.tokenize_step_text(\"I add \\\"Red Widget\\\" and pay $19.99USD\")
   |> should
   |> be_equal([\"I\", \"add\", \"\\\"Red Widget\\\"\", \"and\", \"pay\", \"$19.99USD\"])
   |> or_fail_with(\"expected tokenization to keep the quoted run\")
 }
 ```
").
tokenize_step_text(Text) ->
    tokenize_preserving_quotes(Text, [], ~"", at_word_start, false).

-spec parse_step_pattern(binary()) -> list(list(step_segment())).
-doc(~" Parse a step pattern string into words of segments.

 Splits the pattern into words with `tokenize_step_text`, the same function
 that splits step text. Then it splits each word into segments.
 Placeholders like `{int}` become typed parameter segments. The text around
 them becomes `LiteralText` segments.

 ## Placeholder Syntax

 | Placeholder | Segment Type | Matches |
 |-------------|--------------|---------|
 | `{int}` | `IntParam` | Integers like `42`, `-5` |
 | `{float}` | `FloatParam` | Numbers like `3.14`, `20`, `.5`, `1e5` |
 | `{string}` | `StringParam` | Double-quoted strings like `\"hello\"` |
 | `{word}` | `WordParam` | A run of characters with no space |
 | `{}` | `AnyParam` | Any text in one word |

 Other text in braces, such as `{name}`, is literal text.

 ## Prefix and Suffix Handling

 A placeholder can have literal text before or after it in the same word:

 - `${float}` → `[LiteralText(\"$\"), FloatParam]`
 - `{int}%` → `[IntParam, LiteralText(\"%\")]`
 - `${float}USD` → `[LiteralText(\"$\"), FloatParam, LiteralText(\"USD\")]`

 This enables patterns like `\"the price is ${float}\"` to match text like
 `\"the price is $19.99\"` and capture `19.99` as the float value.

 ## Example

 ### Split a pattern into segments <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/parse_step_pattern.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types.{type AssertionResult}

 pub fn float_with_prefix_and_suffix_splits_into_segments() -> Result(
   AssertionResult,
   String,
 ) {
   step_trie.parse_step_pattern(\"the total is ${float}USD\")
   |> should
   |> be_equal([
     [step_trie.LiteralText(\"the\")],
     [step_trie.LiteralText(\"total\")],
     [step_trie.LiteralText(\"is\")],
     [
       step_trie.LiteralText(\"$\"),
       step_trie.FloatParam,
       step_trie.LiteralText(\"USD\"),
     ],
   ])
   |> or_fail_with(
     \"expected ${float}USD to split into literal + FloatParam segments\",
   )
 }
 ```
").
parse_step_pattern(Pattern) ->
    _pipe = Pattern,
    _pipe@1 = tokenize_step_text(_pipe),
    gleam@list:map(_pipe@1, fun parse_pattern_word/1).

-spec insert(step_trie(MJE), dream_test@gherkin@types:step_phase(), binary(), MJE) -> {ok, step_trie(MJE)} | {error, binary()}.
-doc(~" Insert a step pattern into the trie.

 Adds a handler for one phase at the path specified by the pattern. Each
 pattern can have one handler for each phase. The same pattern in a
 different phase is a different step definition.

 ## Parameters

 - `trie`: The trie to insert into
 - `phase`: The phase of the step definition (`GivenPhase`, `WhenPhase` or
   `ThenPhase`)
 - `pattern`: Step pattern with placeholders (e.g., \"I have {int} items\")
 - `handler`: The handler to store

 ## Returns

 - `Ok(StepTrie)`: The trie with the new step definition
 - `Error(String)`: The trie already has a handler for this phase and a
   pattern with the same segments. The message names the phase and the
   pattern.

 ## Example

 ### Insert a pattern with a placeholder <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/insert.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie.{type StepTrie}
 import dream_test/gherkin/types.{GivenPhase}

 pub fn item_count_trie() -> Result(StepTrie(String), String) {
   step_trie.new()
   |> step_trie.insert(
     phase: GivenPhase,
     pattern: \"I have {int} items\",
     handler: \"count\",
   )
 }
 ```
").
insert(Trie, Phase, Pattern, Handler) ->
    Words = parse_step_pattern(Pattern),
    case insert_into_node(erlang:element(2, Trie), Phase, Words, Handler) of
        {ok, Updated_root} ->
            {ok, {step_trie, Updated_root}};

        {error, nil} ->
            {error, duplicate_definition_message(Phase, Pattern)}
    end.

-spec capture_any(binary()) -> {ok, captured_value()} | {error, nil}.
capture_any(Text) ->
    {ok, {captured_word, Text}}.

-spec capture_word(binary()) -> {ok, captured_value()} | {error, nil}.
capture_word(Text) ->
    case gleam_stdlib:contains_string(Text, ~" ") of
        true ->
            {error, nil};

        false ->
            {ok, {captured_word, Text}}
    end.

-spec capture_string(binary()) -> {ok, captured_value()} | {error, nil}.
-doc(~" A double quote, any text without a double quote, and a double quote.").
capture_string(Text) ->
    Inner = begin
        _pipe = Text,
        _pipe@1 = gleam@string:drop_start(_pipe, 1),
        gleam@string:drop_end(_pipe@1, 1)
    end,
    Quoted = (((string:length(Text) >= 2) andalso gleam_stdlib:string_starts_with(Text, ~"\"")) andalso gleam_stdlib:string_ends_with(Text, ~"\"")) andalso not gleam_stdlib:contains_string(Inner, ~"\""),
    case Quoted of
        true ->
            {ok, {captured_string, Inner}};

        false ->
            {error, nil}
    end.

-spec take_digits(binary(), binary()) -> {binary(), binary()}.
-doc(~" The ASCII digits at the start of `text`, after `digits`, and the rest.").
take_digits(Text, Digits) ->
    case Text of
        <<"0"/utf8, Rest/binary>> ->
            Digit = ~"0",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"1"/utf8, Rest/binary>> ->
            Digit = ~"1",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"2"/utf8, Rest/binary>> ->
            Digit = ~"2",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"3"/utf8, Rest/binary>> ->
            Digit = ~"3",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"4"/utf8, Rest/binary>> ->
            Digit = ~"4",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"5"/utf8, Rest/binary>> ->
            Digit = ~"5",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"6"/utf8, Rest/binary>> ->
            Digit = ~"6",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"7"/utf8, Rest/binary>> ->
            Digit = ~"7",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"8"/utf8, Rest/binary>> ->
            Digit = ~"8",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        <<"9"/utf8, Rest/binary>> ->
            Digit = ~"9",
            take_digits(Rest, <<Digits/binary, Digit/binary>>);

        _ ->
            {Digits, Text}
    end.

-spec take_sign(binary()) -> {binary(), binary()}.
-doc(~" The `+` or `-` at the start of `text`, or `\"\"`, and the rest.").
take_sign(Text) ->
    case Text of
        <<"+"/utf8, Rest/binary>> ->
            {~"+", Rest};

        <<"-"/utf8, Rest@1/binary>> ->
            {~"-", Rest@1};

        _ ->
            {~"", Text}
    end.

-spec signed_exponent(binary(), binary()) -> {ok, binary()} | {error, nil}.
signed_exponent(Number, Exponent) ->
    {Sign, Unsigned} = take_sign(Exponent),
    case take_digits(Unsigned, ~"") of
        {~"", _} ->
            {error, nil};

        {Digits, ~""} ->
            {ok, <<<<<<Number/binary, "e"/utf8>>/binary, Sign/binary>>/binary, Digits/binary>>};

        {_, _} ->
            {error, nil}
    end.

-spec exponent_text(binary(), binary()) -> {ok, binary()} | {error, nil}.
-doc(~" `number`, with the exponent of `rest` when it has one. Any other text in
 `rest` makes it not a number.").
exponent_text(Number, Rest) ->
    case Rest of
        ~"" ->
            {ok, Number};

        <<"e"/utf8, Exponent/binary>> ->
            signed_exponent(Number, Exponent);

        <<"E"/utf8, Exponent/binary>> ->
            signed_exponent(Number, Exponent);

        _ ->
            {error, nil}
    end.

-spec take_fraction(binary()) -> {fraction(), binary()}.
take_fraction(Text) ->
    case Text of
        <<"."/utf8, After/binary>> ->
            {Digits, Rest} = take_digits(After, ~""),
            {{fraction, Digits}, Rest};

        _ ->
            {no_fraction, Text}
    end.

-spec float_text(binary()) -> {ok, binary()} | {error, nil}.
-doc(~" The text of a float in the form that `float.parse` reads:
 `<sign><digits>.<digits>[e<sign><digits>]`.").
float_text(Text) ->
    {Sign, Unsigned} = take_sign(Text),
    {Whole, After_whole} = take_digits(Unsigned, ~""),
    {Fraction, After_fraction} = take_fraction(After_whole),
    case {Whole, Fraction} of
        {~"", no_fraction} ->
            {error, nil};

        {_, no_fraction} ->
            exponent_text(<<<<Sign/binary, Whole/binary>>/binary, ".0"/utf8>>, After_fraction);

        {_, {fraction, ~""}} ->
            {error, nil};

        {~"", {fraction, Digits}} ->
            exponent_text(<<<<Sign/binary, "0."/utf8>>/binary, Digits/binary>>, After_fraction);

        {_, {fraction, Digits@1}} ->
            exponent_text(<<<<<<Sign/binary, Whole/binary>>/binary, "."/utf8>>/binary, Digits@1/binary>>, After_fraction)
    end.

-spec capture_float(binary()) -> {ok, captured_value()} | {error, nil}.
-doc(~" A number as Cucumber reads `{float}`: an optional `+` or `-`, then
 digits with an optional `.` and digits, or `.` and digits alone, then
 an optional exponent: `e` or `E`, an optional `+` or `-`, and digits.
 For example `20`, `.5`, `-3`, `1e5` and `1.5e-3`. Any other text, such
 as `5.`, `1,000` or `NaN`, is not a float.").
capture_float(Text) ->
    _pipe = float_text(Text),
    _pipe@1 = gleam@result:'try'(_pipe, fun gleam_stdlib:parse_float/1),
    gleam@result:map(_pipe@1, fun(_value) ->
        {captured_float, _value}
    end).

-spec capture_int(binary()) -> {ok, captured_value()} | {error, nil}.
capture_int(Text) ->
    case gleam_stdlib:parse_int(Text) of
        {ok, Value} ->
            {ok, {captured_int, Value}};

        {error, nil} ->
            {error, nil}
    end.

-spec match_end(binary(), list(captured_value())) -> gleam@option:option(list(captured_value())).
match_end(Text, Captures) ->
    case Text of
        ~"" ->
            {some, Captures};

        _ ->
            none
    end.

-spec match_after_placeholder(placeholder_match(), integer(), captured_value()) -> gleam@option:option(list(captured_value())).
match_after_placeholder(Attempt, Length, Value) ->
    After = gleam@string:drop_start(erlang:element(4, Attempt), Length),
    case match_segments(erlang:element(3, Attempt), After, [Value | erlang:element(5, Attempt)]) of
        {some, Captures} ->
            {some, Captures};

        none ->
            match_placeholder(Attempt, Length - 1)
    end.

-spec match_placeholder_length(placeholder_match(), integer()) -> gleam@option:option(list(captured_value())).
match_placeholder_length(Attempt, Length) ->
    case (erlang:element(2, Attempt))(gleam@string:slice(erlang:element(4, Attempt), 0, Length)) of
        {ok, Value} ->
            match_after_placeholder(Attempt, Length, Value);

        {error, nil} ->
            match_placeholder(Attempt, Length - 1)
    end.

-spec match_placeholder(placeholder_match(), integer()) -> gleam@option:option(list(captured_value())).
-doc(~" Try the placeholder on the first `length` characters of the text, then on
 fewer. The placeholder takes the longest text that lets the rest of the
 word match.").
match_placeholder(Attempt, Length) ->
    case Length of
        0 ->
            none;

        _ ->
            match_placeholder_length(Attempt, Length)
    end.

-spec match_literal(binary(), list(step_segment()), binary(), list(captured_value())) -> gleam@option:option(list(captured_value())).
match_literal(Literal, Rest, Text, Captures) ->
    case gleam_stdlib:string_starts_with(Text, Literal) of
        true ->
            match_segments(Rest, gleam@string:drop_start(Text, string:length(Literal)), Captures);

        false ->
            none
    end.

-spec match_segments(list(step_segment()), binary(), list(captured_value())) -> gleam@option:option(list(captured_value())).
-doc(~" Match the segments of one pattern word against one word of step text.
 Returns the captures with the new values in front.").
match_segments(Segments, Text, Captures) ->
    case Segments of
        [] ->
            match_end(Text, Captures);

        [{literal_text, Literal} | Rest] ->
            match_literal(Literal, Rest, Text, Captures);

        [int_param | Rest@1] ->
            match_placeholder({placeholder_match, fun capture_int/1, Rest@1, Text, Captures}, string:length(Text));

        [float_param | Rest@2] ->
            match_placeholder({placeholder_match, fun capture_float/1, Rest@2, Text, Captures}, string:length(Text));

        [string_param | Rest@3] ->
            match_placeholder({placeholder_match, fun capture_string/1, Rest@3, Text, Captures}, string:length(Text));

        [word_param | Rest@4] ->
            match_placeholder({placeholder_match, fun capture_word/1, Rest@4, Text, Captures}, string:length(Text));

        [any_param | Rest@5] ->
            match_placeholder({placeholder_match, fun capture_any/1, Rest@5, Text, Captures}, string:length(Text))
    end.

-spec lookup_handler_at_node(step_trie_node(MLY), dream_test@gherkin@types:step_phase(), list(captured_value())) -> gleam@option:option(step_match(MLY)).
lookup_handler_at_node(Node, Phase, Captures) ->
    case gleam_stdlib:map_get(erlang:element(2, Node), Phase) of
        {ok, Handler} ->
            {some, {step_match, Handler, lists:reverse(Captures)}};

        {error, nil} ->
            none
    end.

-spec lookup_after_pattern_word(step_trie_node(MNC), list(captured_value()), list({list(step_segment()), step_trie_node(MNC)}), word_lookup()) -> gleam@option:option(step_match(MNC)).
lookup_after_pattern_word(Child, Captures, Others, Search) ->
    case lookup_in_node(Child, erlang:element(2, Search), erlang:element(4, Search), Captures) of
        {some, Found} ->
            {some, Found};

        none ->
            lookup_pattern_children(Others, Search)
    end.

-spec lookup_pattern_child(list(step_segment()), step_trie_node(MMV), list({list(step_segment()), step_trie_node(MMV)}), word_lookup()) -> gleam@option:option(step_match(MMV)).
lookup_pattern_child(Segments, Child, Others, Search) ->
    case match_segments(Segments, erlang:element(3, Search), erlang:element(5, Search)) of
        {some, Captures} ->
            lookup_after_pattern_word(Child, Captures, Others, Search);

        none ->
            lookup_pattern_children(Others, Search)
    end.

-spec lookup_pattern_children(list({list(step_segment()), step_trie_node(MMP)}), word_lookup()) -> gleam@option:option(step_match(MMP)).
lookup_pattern_children(Children, Search) ->
    case Children of
        [] ->
            none;

        [{Segments, Child} | Others] ->
            lookup_pattern_child(Segments, Child, Others, Search)
    end.

-spec lookup_after_literal_word(step_trie_node(MMJ), step_trie_node(MMJ), word_lookup()) -> gleam@option:option(step_match(MMJ)).
lookup_after_literal_word(Child, Node, Search) ->
    case lookup_in_node(Child, erlang:element(2, Search), erlang:element(4, Search), erlang:element(5, Search)) of
        {some, Found} ->
            {some, Found};

        none ->
            lookup_pattern_children(erlang:element(4, Node), Search)
    end.

-spec lookup_word(step_trie_node(MMD), dream_test@gherkin@types:step_phase(), binary(), list(binary()), list(captured_value())) -> gleam@option:option(step_match(MMD)).
-doc(~" Match one word: first the literal child, then the pattern children in
 priority order.").
lookup_word(Node, Phase, Word, Rest, Captures) ->
    Search = {word_lookup, Phase, Word, Rest, Captures},
    case gleam_stdlib:map_get(erlang:element(3, Node), Word) of
        {ok, Child} ->
            lookup_after_literal_word(Child, Node, Search);

        {error, nil} ->
            lookup_pattern_children(erlang:element(4, Node), Search)
    end.

-spec lookup_in_node(step_trie_node(MLS), dream_test@gherkin@types:step_phase(), list(binary()), list(captured_value())) -> gleam@option:option(step_match(MLS)).
lookup_in_node(Node, Phase, Words, Captures) ->
    case Words of
        [] ->
            lookup_handler_at_node(Node, Phase, Captures);

        [Word | Rest] ->
            lookup_word(Node, Phase, Word, Rest, Captures)
    end.

-spec lookup(step_trie(MLF), dream_test@gherkin@types:step_phase(), binary()) -> gleam@option:option(step_match(MLF)).
-doc(~" Look up a step in the trie.

 Searches for a handler of the given phase that matches the step text.
 Only handlers of that phase match. If more than one pattern matches,
 lookup takes the one with the highest priority (see the module
 documentation).

 Lookup follows the words of the step text through the trie. It goes back
 and tries another branch only when a branch does not match.

 ## Parameters

 - `trie`: The trie to search
 - `phase`: The phase of the step (`GivenPhase`, `WhenPhase` or `ThenPhase`)
 - `text`: Step text to match (e.g., \"I have 42 items\")

 ## Returns

 - `Some(StepMatch)`: Contains matched handler and captured values
 - `None`: No step definition matched

 ## Example

 ### Look up a step with a float capture <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/gherkin/step_trie/lookup.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/gherkin/step_trie
 import dream_test/gherkin/types.{ThenPhase}
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/types as dream_types
 import gleam/option.{Some}
 import gleam/result

 pub fn total_usd_captures_a_float() -> Result(
   dream_types.AssertionResult,
   String,
 ) {
   use trie <- result.try(
     step_trie.new()
     |> step_trie.insert(
       phase: ThenPhase,
       pattern: \"the total is ${float}USD\",
       handler: \"total_usd\",
     ),
   )

   step_trie.lookup(trie, ThenPhase, \"the total is $19.99USD\")
   |> should
   |> be_equal(
     Some(
       step_trie.StepMatch(handler: \"total_usd\", captures: [
         step_trie.CapturedFloat(19.99),
       ]),
     ),
   )
   |> or_fail_with(\"expected float capture for $19.99USD\")
 }
 ```
").
lookup(Trie, Phase, Text) ->
    Words = tokenize_step_text(Text),
    lookup_in_node(erlang:element(2, Trie), Phase, Words, []).

