-module(dream_quality_test_ffi).
-export([set_env/2]).

%% Sets a variable of the environment of this BEAM, which each program
%% that the tool starts gets.
set_env(Name, Value) ->
    true = os:putenv(unicode:characters_to_list(Name), unicode:characters_to_list(Value)),
    nil.
