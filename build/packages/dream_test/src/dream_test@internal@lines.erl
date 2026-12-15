-module(dream_test@internal@lines).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([continue_under/2, margin_after/1]).
-moduledoc(false).

-spec continue_lines(list(binary()), binary()) -> binary().
-doc(false).
continue_lines(Lines, Margin) ->
    case Lines of
        [] ->
            ~"";

        [~"" | Rest] ->
            <<"\n"/utf8, (continue_lines(Rest, Margin))/binary>>;

        [Line | Rest@1] ->
            <<<<<<"\n"/utf8, Margin/binary>>/binary, Line/binary>>/binary, (continue_lines(Rest@1, Margin))/binary>>
    end.

-spec continue_under(binary(), binary()) -> binary().
-doc(false).
continue_under(Text, Margin) ->
    case gleam@string:split_once(gleam@string:replace(Text, ~"\r\n", ~"\n"), ~"\n") of
        {ok, {First, Rest}} ->
            <<First/binary, (continue_lines(gleam@string:split(Rest, ~"\n"), Margin))/binary>>;

        {error, nil} ->
            Text
    end.

-spec margin_after(binary()) -> binary().
-doc(false).
margin_after(Label) ->
    gleam@string:repeat(~" ", string:length(Label)).

