%%% The PATH of the test BEAM, for a stand-in program in front of it.

-module(stand_in_ps_ffi).
-export([get_path/0]).

get_path() ->
    case os:getenv("PATH") of
        false -> <<"">>;
        Path -> list_to_binary(Path)
    end.
