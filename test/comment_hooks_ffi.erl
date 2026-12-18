-module(comment_hooks_ffi).
-export([get_erl/0, get_headings/0, count_ask/0, get_asks/0, reset_asks/0]).

%% The full path of the erl program of this BEAM, which a hook script can
%% start with no PATH.
get_erl() ->
    unicode:characters_to_binary(filename:join([code:root_dir(), "bin", "erl"])).

%% The headings of the variable HEADINGS, split at |, or none.
get_headings() ->
    case os:getenv("HEADINGS") of
        false -> [];
        Text -> [unicode:characters_to_binary(H) || H <- string:split(Text, "|", all)]
    end.

%% Counts one question in this process, and answers that Git removes the
%% comments.
count_ask() ->
    put(comment_asks, get_asks() + 1),
    true.

get_asks() ->
    case get(comment_asks) of
        undefined -> 0;
        Count -> Count
    end.

reset_asks() ->
    erase(comment_asks),
    nil.
