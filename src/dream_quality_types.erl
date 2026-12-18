%%% What the reader of the types needs from the system.

-module(dream_quality_types).
-export([get_unique_name/0]).

%% A name that no other run uses: the process of the system, and a number
%% that is new in this process.
get_unique_name() ->
    unicode:characters_to_binary(
      io_lib:format("~s_~b", [os:getpid(), erlang:unique_integer([positive])])).
