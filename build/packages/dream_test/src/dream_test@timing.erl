-module(dream_test@timing).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([format_duration_ms/1, format_duration_us/1, now_ms/0, now_us/0]).
-moduledoc(~" Human-readable duration formatting for test timing.

 Provides utilities for measuring and displaying test execution times
 in a human-friendly format that scales appropriately.

 ## Duration Scaling

 | Duration          | Display Format |
 |-------------------|----------------|
 | < 1ms             | `0.42ms`       |
 | 1ms - 999ms       | `42ms`         |
 | 1s - 59s          | `1.2s`         |
 | 1m - 59m          | `2m 30s`       |
 | >= 1h             | `1h 15m`       |

 ## Example

 ### Format one and a half seconds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/timing/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/timing
 import dream_test/types.{type AssertionResult}

 pub fn formats_one_and_a_half_seconds() -> Result(AssertionResult, String) {
   timing.format_duration_ms(1500)
   |> should
   |> be_equal(\"1.5s\")
   |> or_fail_with(\"expected 1.5s\")
 }
 ```").

-spec format_hours_minutes(integer()) -> binary().
format_hours_minutes(Ms) ->
    Total_minutes = Ms div 60000,
    Hours = Total_minutes div 60,
    Minutes = Total_minutes rem 60,
    case Minutes of
        0 ->
            <<(erlang:integer_to_binary(Hours))/binary, "h"/utf8>>;

        M ->
            <<<<<<(erlang:integer_to_binary(Hours))/binary, "h "/utf8>>/binary, (erlang:integer_to_binary(M))/binary>>/binary, "m"/utf8>>
    end.

-spec format_minutes_seconds(integer()) -> binary().
format_minutes_seconds(Ms) ->
    Total_seconds = Ms div 1000,
    Minutes = Total_seconds div 60,
    Seconds = Total_seconds rem 60,
    case Seconds of
        0 ->
            <<(erlang:integer_to_binary(Minutes))/binary, "m"/utf8>>;

        S ->
            <<<<<<(erlang:integer_to_binary(Minutes))/binary, "m "/utf8>>/binary, (erlang:integer_to_binary(S))/binary>>/binary, "s"/utf8>>
    end.

-spec format_float_one_decimal(float()) -> binary().
-doc(~" The value with one decimal place, rounded. The callers never pass a
 negative value.").
format_float_one_decimal(Value) ->
    Tenths = erlang:round(Value * 10.0),
    <<<<(erlang:integer_to_binary(Tenths div 10))/binary, "."/utf8>>/binary, (erlang:integer_to_binary(Tenths rem 10))/binary>>.

-spec format_seconds(integer()) -> binary().
format_seconds(Ms) ->
    Seconds_float = erlang:float(Ms) / 1000.0,
    <<(format_float_one_decimal(Seconds_float))/binary, "s"/utf8>>.

-spec format_duration_ms(integer()) -> binary().
-doc(~" Format a duration in milliseconds as a human-readable string.

 Automatically scales to the most appropriate unit:
 - Milliseconds for durations under 1 second
 - Seconds (with decimal) for durations under 1 minute
 - Minutes and seconds for durations under 1 hour
 - Hours and minutes for longer durations

 ## Example

 ### Format a duration in milliseconds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/timing/format_duration_ms.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/timing
 import dream_test/types.{type AssertionResult}

 pub fn formats_forty_two_milliseconds() -> Result(AssertionResult, String) {
   // Arrange & Act
   let formatted = timing.format_duration_ms(42)

   // Assert
   formatted
   |> should
   |> be_equal(\"42ms\")
   |> or_fail_with(\"expected 42ms\")
 }
 ```

 ## Parameters

 - `duration_ms`: Duration in milliseconds

 ## Returns

 A human-readable duration string (for example `\"42ms\"` or `\"1.5s\"`).
").
format_duration_ms(Duration_ms) ->
    case Duration_ms of
        Ms when Ms =< 0 ->
            ~"0ms";

        Ms@1 when Ms@1 < 1000 ->
            <<(erlang:integer_to_binary(Ms@1))/binary, "ms"/utf8>>;

        Ms@2 when Ms@2 < 60000 ->
            format_seconds(Ms@2);

        Ms@3 when Ms@3 < 3600000 ->
            format_minutes_seconds(Ms@3);

        Ms@4 ->
            format_hours_minutes(Ms@4)
    end.

-spec format_sub_millisecond(integer()) -> binary().
format_sub_millisecond(Us) ->
    Ms_float = erlang:float(Us) / 1000.0,
    <<(format_float_one_decimal(Ms_float))/binary, "ms"/utf8>>.

-spec format_duration_us(integer()) -> binary().
-doc(~" Format a duration in microseconds as a human-readable string.

 Similar to `format_duration_ms` but accepts microseconds.
 Useful when working with high-precision timing.

 ## Examples

 ### Format a duration in microseconds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/timing/format_duration_us.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/timing
 import dream_test/types.{type AssertionResult}

 pub fn formats_half_a_millisecond() -> Result(AssertionResult, String) {
   timing.format_duration_us(500)
   |> should
   |> be_equal(\"0.5ms\")
   |> or_fail_with(\"expected 0.5ms\")
 }
 ```

 ## Parameters

 - `duration_us`: Duration in microseconds

 ## Returns

 A human-readable duration string (for example `\"0.5ms\"` or `\"42ms\"`).
 A negative duration gives `\"0.0ms\"`, the same as `0`.").
format_duration_us(Duration_us) ->
    case Duration_us of
        Us when Us < 0 ->
            ~"0.0ms";

        Us@1 when Us@1 < 1000 ->
            format_sub_millisecond(Us@1);

        Us@2 ->
            format_duration_ms(Us@2 div 1000)
    end.

-spec now_ms() -> integer().
-doc(~" Get the current monotonic time in milliseconds.

 Use this to measure elapsed time between two points.
 Monotonic time is not affected by system clock changes.

 ## Example

 ### Read the monotonic clock in milliseconds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/timing/now_ms.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/timing
 import dream_test/types.{type AssertionResult}

 pub fn now_ms_never_goes_back() -> Result(AssertionResult, String) {
   let first = timing.now_ms()
   let second = timing.now_ms()
   let is_monotonic = second >= first

   is_monotonic
   |> should
   |> be_equal(True)
   |> or_fail_with(\"expected now_ms to be monotonic\")
 }
 ```

 ## Returns

 A monotonic timestamp in milliseconds.").
now_ms() ->
    dream_test_timing_ffi:monotonic_time_ms().

-spec now_us() -> integer().
-doc(~" Get the current monotonic time in microseconds.

 Higher precision version of `now_ms()` for sub-millisecond timing.

 ## Example

 ### Read the monotonic clock in microseconds <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/timing/now_us.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/timing
 import dream_test/types.{type AssertionResult}

 pub fn now_us_never_goes_back() -> Result(AssertionResult, String) {
   let first = timing.now_us()
   let second = timing.now_us()
   let is_monotonic = second >= first

   is_monotonic
   |> should
   |> be_equal(True)
   |> or_fail_with(\"expected now_us to be monotonic\")
 }
 ```

 ## Returns

 A monotonic timestamp in microseconds.").
now_us() ->
    dream_test_timing_ffi:monotonic_time_us().

