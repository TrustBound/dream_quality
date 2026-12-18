%%% The parts of the processes of the system that Gleam has no function
%%% for: the id of the process of the tool, and its environment.

-module(dream_quality_processes).
-export([get_own_id/0, has_given_git_settings/0]).

%% The id of the operating system process of this BEAM, as a binary.
get_own_id() ->
    list_to_binary(os:getpid()).

%% Whether Git gave settings of its command line (`git -c`) or of the
%% environment (GIT_CONFIG_COUNT). The programs that the tool starts do not
%% get them, so the tool does not know those settings.
has_given_git_settings() ->
    os:getenv("GIT_CONFIG_PARAMETERS") =/= false
        orelse os:getenv("GIT_CONFIG_COUNT") =/= false.
