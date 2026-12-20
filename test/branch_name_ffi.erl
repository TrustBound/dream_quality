-module(branch_name_ffi).
-export([load_branch_name/0]).

%% The branch of the checkout: DREAM_QUALITY_BRANCH when a workflow sets
%% it, as the workflow that publishes a tag does; the head branch of a pull
%% request on GitHub Actions; the pushed branch there; or the branch that
%% Git has checked out. GitHub checks out a detached commit, so Git alone
%% cannot name the branch there.
load_branch_name() ->
    load_first_name(["DREAM_QUALITY_BRANCH", "GITHUB_HEAD_REF", "GITHUB_REF_NAME"]).

load_first_name([]) ->
    Name = os:cmd("git symbolic-ref --quiet --short HEAD"),
    string:trim(unicode:characters_to_binary(Name));
load_first_name([Variable | Rest]) ->
    case os:getenv(Variable) of
        false -> load_first_name(Rest);
        "" -> load_first_name(Rest);
        Name -> unicode:characters_to_binary(Name)
    end.
