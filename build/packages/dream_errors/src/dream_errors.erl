-module(dream_errors).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([message/1, cause/1, map_cause/2, kind_name/1]).
-export_type([error/1]).
-moduledoc(~" The shared error type of the Dream ecosystem.

 Each Dream package maps its own error to `Error(cause)`, and keeps its
 own error whole as the `cause`. An app then matches on one type, and a
 log still gets the exact error of the package.

 The `message` of each variant is text for developers and logs. It is
 never text for the users of an app: it can name tables, constraints,
 hosts and keys. Show your own text to users.

 ### Map a package error <a href=\"https://github.com/TrustBound/dream_errors/blob/1.0.0/test/snippets/to_error.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_errors.{type Error, Conflict, NotFound, Unavailable}

 /// The error of a store package.
 pub type StoreError {
   KeyMissing(key: String)
   KeyTaken(key: String)
   StoreDown(reason: String)
 }

 /// Maps a store error to the shared error, with the store error as the cause.
 pub fn to_error(error: StoreError) -> Error(StoreError) {
   case error {
     KeyMissing(key:) -> NotFound(\"no value for key \" <> key)
     KeyTaken(key:) -> Conflict(\"the key \" <> key <> \" has a value\", error)
     StoreDown(reason:) -> Unavailable(\"the store is down: \" <> reason, error)
   }
 }
 ```").

-type error(DJT) :: {not_found, binary()} | {retry, binary(), DJT, gleam@option:option(integer())} | {conflict, binary(), DJT} | {invalid, binary(), DJT} | {unavailable, binary(), DJT} | {timeout, binary(), DJT} | {failed, binary(), DJT}.

-spec message(error(any())) -> binary().
-doc(~" The message of an error: text for developers and logs, never for the
 users of an app.").
message(Error) ->
    erlang:element(2, Error).

-spec cause(error(DJW)) -> gleam@option:option(DJW).
-doc(~" The package's own error, or `None` for `NotFound`, which has no cause.").
cause(Error) ->
    case Error of
        {not_found, _} ->
            none;

        {retry, _, Cause, _} ->
            {some, Cause};

        {conflict, _, Cause} ->
            {some, Cause};

        {invalid, _, Cause} ->
            {some, Cause};

        {unavailable, _, Cause} ->
            {some, Cause};

        {timeout, _, Cause} ->
            {some, Cause};

        {failed, _, Cause} ->
            {some, Cause}
    end.

-spec map_cause(error(DJZ), fun((DJZ) -> DKB)) -> error(DKB).
-doc(~" Changes the cause of an error with `with`, and keeps the variant, the
 message and the `after_seconds` of a `Retry`. A `NotFound` stays the
 same, because it has no cause.").
map_cause(Error, With) ->
    case Error of
        {not_found, Message} ->
            {not_found, Message};

        {retry, Message@1, Cause, After_seconds} ->
            {retry, Message@1, With(Cause), After_seconds};

        {conflict, Message@2, Cause@1} ->
            {conflict, Message@2, With(Cause@1)};

        {invalid, Message@3, Cause@2} ->
            {invalid, Message@3, With(Cause@2)};

        {unavailable, Message@4, Cause@3} ->
            {unavailable, Message@4, With(Cause@3)};

        {timeout, Message@5, Cause@4} ->
            {timeout, Message@5, With(Cause@4)};

        {failed, Message@6, Cause@5} ->
            {failed, Message@6, With(Cause@5)}
    end.

-spec kind_name(error(any())) -> binary().
-doc(~" The name of the variant in snake case, for logs and metrics:
 `\"not_found\"`, `\"retry\"`, `\"conflict\"`, `\"invalid\"`, `\"unavailable\"`,
 `\"timeout\"` or `\"failed\"`.").
kind_name(Error) ->
    case Error of
        {not_found, _} ->
            ~"not_found";

        {retry, _, _, _} ->
            ~"retry";

        {conflict, _, _} ->
            ~"conflict";

        {invalid, _, _} ->
            ~"invalid";

        {unavailable, _, _} ->
            ~"unavailable";

        {timeout, _, _} ->
            ~"timeout";

        {failed, _, _} ->
            ~"failed"
    end.

