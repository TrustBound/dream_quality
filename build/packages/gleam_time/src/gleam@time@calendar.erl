-module(gleam@time@calendar).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([local_offset/0, month_to_string/1, month_to_int/1, month_from_int/1, is_leap_year/1, is_valid_date/1, is_valid_time_of_day/1, naive_date_compare/2, day_of_week/1, parse_rfc3339_full_date/1, to_rfc3339_full_date/1]).
-export_type([date/0, time_of_day/0, day_of_week/0, month/0]).
-moduledoc(~" This module is for working with the Gregorian calendar, established by
 Pope Gregory XIII in 1582!

 ## When should you use this module?

 > **tldr:** You probably want to use [`gleam/time/timestamp`](./timestamp.html)
 > instead!

 Calendar time is difficult to work with programmatically, it is the source
 of most time-related bugs in software. Compared to _epoch time_, which the
 `gleam/time/timestamp` module uses, there are many disadvantages to
 calendar time:

 - They are ambiguous if you don't know what time-zone is being used.

 - A time-zone database is required to understand calendar time even when
   you have the time zone. These are large and your program has to
   continously be updated as new versions of the database are published.

 - The type permits invalid states. e.g. `days` could be set to the number
   32, but this should not be possible!

 - There is not a single unique canonical value for each point in time,
   thanks to time zones. Two different `Date` + `TimeOfDay` value pairs
   could represent the same point in time. This means that you can't check
   for time equality with `==` when using calendar types.

 - They are computationally complex, using a more memory to represent and
   requiring a lot more CPU time to manipulate.

 There are also advantages to calendar time:

 - Calendar time is how human's talk about time, so if you want to show a
   time or take a time from a human user then calendar time will make it
   easier for them.

 - They can represent more abstract time periods such as \"New Year's Day\".
   This may seem like an exact window of time at first, but really the
   definition of \"New Year's Day\" is more fuzzy than that. When it starts
   and ends will depend where in the world you are, so if you want to refer
   to a day as a global concept instead of a fixed window of time for that
   day in a specific location, then calendar time can represent that.

 So when should you use calendar time? These are our recommendations:

 - Default to `gleam/time/timestamp`, which is epoch time. It is
   unambiguous, efficient, and significantly less likely to result in logic
   bugs.

 - When writing time to a database or other data storage use epoch time,
   using whatever epoch format it supports. For example, PostgreSQL
   `timestamp` and `timestampz` are both epoch time, and `timestamp` is
   preferred as it is more straightforward to use as your application is
   also using epoch time.

 - When communicating with other computer systems continue to use epoch
   time. For example, when sending times to another program you could
   encode time as UNIX timestamps (seconds since 00:00:00 UTC on 1 January
   1970).

 - When communicating with humans use epoch time internally, and convert
   to-and-from calendar time at the last moment, when iteracting with the
   human user. It may also help the users to also show the time as a fuzzy
   duration from the present time, such as \"about 4 days ago\".

 - When representing \"fuzzy\" human time concepts that don't exact periods
   in time, such as \"one month\" (varies depending on which month, which
   year, and in which time zone) and \"Christmas Day\" (varies depending on
   which year and time zone) then use calendar time.

 Any time you do use calendar time you should be extra careful! It is very
 easy to make mistake with. Avoid it where possible.

 ## Time zone offsets

 This package includes the `utc_offset` value and the `local_offset`
 function, which are the offset for the UTC time zone and get the time
 offset the computer running the program is configured to respectively.

 If you need to use other offsets in your program then you will need to get
 them from somewhere else, such as from a package which loads the
 [IANA Time Zone Database](https://www.iana.org/time-zones), or from the
 website visitor's web browser, which your frontend can send for you.

 ## Use in APIs

 If you are making an API such as a HTTP JSON API you are encouraged to use
 Unix timestamps instead of calendar times.").

-type date() :: {date, integer(), month(), integer()}.

-type time_of_day() :: {time_of_day, integer(), integer(), integer(), integer()}.

-type day_of_week() :: monday | tuesday | wednesday | thursday | friday | saturday | sunday.

-type month() :: january | february | march | april | may | june | july | august | september | october | november | december.

-spec local_offset() -> gleam@time@duration:duration().
-doc(~" Get the offset for the computer's currently configured time zone.

 Note this may not be the time zone that is correct to use for your user.
 For example, if you are making a web application that runs on a server you
 want _their_ computer's time zone, not yours.

 This is the _current local_ offset, not the current local time zone. This
 means that while it will result in the expected outcome for the current
 time, it may result in unexpected output if used with other timestamps. For
 example: a timestamp that would locally be during daylight savings time if
 is it not currently daylight savings time when this function is called.
").
local_offset() ->
    gleam@time@duration:seconds(gleam_time_ffi:local_time_offset_seconds()).

-spec month_to_string(month()) -> binary().
-doc(~" Returns the English name for a month.

 # Examples

 ```gleam
 month_to_string(April)
 // -> \"April\"
 ```").
month_to_string(Month) ->
    case Month of
        january ->
            ~"January";

        february ->
            ~"February";

        march ->
            ~"March";

        april ->
            ~"April";

        may ->
            ~"May";

        june ->
            ~"June";

        july ->
            ~"July";

        august ->
            ~"August";

        september ->
            ~"September";

        october ->
            ~"October";

        november ->
            ~"November";

        december ->
            ~"December"
    end.

-spec month_to_int(month()) -> integer().
-doc(~" Returns the number for the month, where January is 1 and December is 12.

 # Examples

 ```gleam
 month_to_int(January)
 // -> 1
 ```").
month_to_int(Month) ->
    case Month of
        january ->
            1;

        february ->
            2;

        march ->
            3;

        april ->
            4;

        may ->
            5;

        june ->
            6;

        july ->
            7;

        august ->
            8;

        september ->
            9;

        october ->
            10;

        november ->
            11;

        december ->
            12
    end.

-spec month_from_int(integer()) -> {ok, month()} | {error, nil}.
-doc(~" Returns the month for a given number, where January is 1 and December is 12.

 # Examples

 ```gleam
 month_from_int(1)
 // -> Ok(January)
 ```").
month_from_int(Month) ->
    case Month of
        1 ->
            {ok, january};

        2 ->
            {ok, february};

        3 ->
            {ok, march};

        4 ->
            {ok, april};

        5 ->
            {ok, may};

        6 ->
            {ok, june};

        7 ->
            {ok, july};

        8 ->
            {ok, august};

        9 ->
            {ok, september};

        10 ->
            {ok, october};

        11 ->
            {ok, november};

        12 ->
            {ok, december};

        _ ->
            {error, nil}
    end.

-spec is_leap_year(integer()) -> boolean().
-doc(~" Determines if a given year is a leap year.

 A leap year occurs every 4 years, except for years divisible by 100,
 unless they are also divisible by 400.

 # Examples

 ```gleam
 is_leap_year(2024)
 // -> True
 ```

 ```gleam
 is_leap_year(2023)
 // -> False
 ```
").
is_leap_year(Year) ->
    case (Year rem 400) =:= 0 of
        true ->
            true;

        false ->
            case (Year rem 100) =:= 0 of
                true ->
                    false;

                false ->
                    (Year rem 4) =:= 0
            end
    end.

-spec is_valid_date(date()) -> boolean().
-doc(~" Checks if a given date is valid.

 This function properly accounts for leap years when validating February days.
 A leap year occurs every 4 years, except for years divisible by 100,
 unless they are also divisible by 400.

 # Examples

 ```gleam
 is_valid_date(Date(2023, April, 15))
 // -> True
 ```

 ```gleam
 is_valid_date(Date(2023, April, 31))
 // -> False
 ```

 ```gleam
 is_valid_date(Date(2024, February, 29))
 // -> True (2024 is a leap year)
 ```
").
is_valid_date(Date) ->
    {date, Year, Month, Day} = Date,
    case Day < 1 of
        true ->
            false;

        false ->
            case Month of
                january ->
                    Day =< 31;

                march ->
                    Day =< 31;

                may ->
                    Day =< 31;

                july ->
                    Day =< 31;

                august ->
                    Day =< 31;

                october ->
                    Day =< 31;

                december ->
                    Day =< 31;

                april ->
                    Day =< 30;

                june ->
                    Day =< 30;

                september ->
                    Day =< 30;

                november ->
                    Day =< 30;

                february ->
                    Max_february_days = case is_leap_year(Year) of
                        true ->
                            29;

                        false ->
                            28
                    end,
                    Day =< Max_february_days
            end
    end.

-spec is_valid_time_of_day(time_of_day()) -> boolean().
-doc(~" Checks if a time of day is valid.

 Validates that hours are 0-23, minutes are 0-59, seconds are 0-59,
 and nanoseconds are 0-999,999,999.

 # Examples

 ```gleam
 is_valid_time_of_day(TimeOfDay(12, 30, 45, 123456789))
 // -> True
 ```
").
is_valid_time_of_day(Time) ->
    {time_of_day, Hours, Minutes, Seconds, Nanoseconds} = Time,
    (((((((Hours >= 0) andalso (Hours =< 23)) andalso (Minutes >= 0)) andalso (Minutes =< 59)) andalso (Seconds >= 0)) andalso (Seconds =< 59)) andalso (Nanoseconds >= 0)) andalso (Nanoseconds =< 999999999).

-spec naive_date_compare(date(), date()) -> gleam@order:order().
-doc(~" Naively compares two dates without any time zone information, returning an
 order.

 ## Correctness

 This function compares dates without any time zone information, only using
 the rules for the gregorian calendar. This is typically sufficient, but be
 aware that in reality some time zones will change their calendar date
 occasionally. This can result in days being skipped, out of order, or
 happening multiple times.

 If you need real-world correct time ordering then use the
 `gleam/time/timestamp` module instead.
").
naive_date_compare(One, Other) ->
    _pipe = gleam@int:compare(erlang:element(2, One), erlang:element(2, Other)),
    _pipe@1 = gleam@order:lazy_break_tie(_pipe, fun() ->
        gleam@int:compare(month_to_int(erlang:element(3, One)), month_to_int(erlang:element(3, Other)))
    end),
    gleam@order:lazy_break_tie(_pipe@1, fun() ->
        gleam@int:compare(erlang:element(4, One), erlang:element(4, Other))
    end).

-spec date_to_gregorian_days(date()) -> integer().
-doc(~" Computes the number of days starting from year 0, January 1st.
").
date_to_gregorian_days(Date) ->
    {date, Year, Month, Day} = Date,
    Month@1 = month_to_int(Month),
    Year@1 = case Month@1 =< 2 of
        true ->
            Year - 1;

        false ->
            Year
    end,
    Month@2 = case Month@1 > 2 of
        true ->
            Month@1 - 3;

        false ->
            Month@1 + 9
    end,
    Era = case Year@1 >= 0 of
        true ->
            case 400 of
                0 ->
                    0;

                _value ->
                    Year@1 div _value
            end;

        false ->
            case 400 of
                0 ->
                    0;

                _value@1 ->
                    (Year@1 - 399) div _value@1
            end
    end,
    Year_of_era = Year@1 - (Era * 400),
    Day_of_year = (case 5 of
        0 ->
            0;

        _value@2 ->
            ((153 * Month@2) + 2) div _value@2
    end + Day) - 1,
    Day_of_era = (((365 * Year_of_era) + (Year_of_era div 4)) - (Year_of_era div 100)) + Day_of_year,
    ((Era * 146097) + Day_of_era) + 60.

-spec mod_7(integer()) -> integer().
mod_7(N) ->
    case N rem 7 of
        R when R < 0 ->
            mod_7(R + 7);

        R@1 ->
            R@1
    end.

-spec day_of_week(date()) -> day_of_week().
-doc(~" Returns the day of the week of the given date in the gregorian calendar.
").
day_of_week(Date) ->
    case mod_7(date_to_gregorian_days(Date) + 5) of
        0 ->
            monday;

        1 ->
            tuesday;

        2 ->
            wednesday;

        3 ->
            thursday;

        4 ->
            friday;

        5 ->
            saturday;

        _ ->
            sunday
    end.

-spec parse_rfc3339_full_date(binary()) -> {ok, date()} | {error, nil}.
-doc(~" Parse a [RFC 3339 formatted full-date string][spec]. That is, `yyyy-mm-dd`.

 [spec]: https://datatracker.ietf.org/doc/html/rfc3339#section-5.6

 ```gleam
 assert calendar.parse_rfc3339_full_date(\"2004-11-25\")
   == Ok(calendar.Date(year: 2004, month: calendar.November, day: 25))
 ```

 Invalid dates will return an error.

 ```gleam
 assert calendar.parse_rfc3339_full_date(\"2004-13-00\") == Error(Nil)
 ```

 RFC 3339 specifies that the year must be 4 digits, so other years will
 return an error. Future versions may relax this constraint and permit
 earlier or later dates.

 ```gleam
 assert calendar.parse_rfc3339_full_date(\"999-01-01\") == Error(Nil)
 ```
").
parse_rfc3339_full_date(Input) ->
    gleam@bool:guard(erlang:byte_size(Input) =/= 10, {error, nil}, fun() ->
        case <<Input/binary>> of
            <<Y1, Y2, Y3, Y4, "-"/utf8, M1, M2, "-"/utf8, D1, D2>> when ((((((((Y1 >= 48) andalso (Y1 =< 57)) andalso ((Y2 >= 48) andalso (Y2 =< 57))) andalso ((Y3 >= 48) andalso (Y3 =< 57))) andalso ((Y4 >= 48) andalso (Y4 =< 57))) andalso ((M1 >= 48) andalso (M1 =< 57))) andalso ((M2 >= 48) andalso (M2 =< 57))) andalso ((D1 >= 48) andalso (D1 =< 57))) andalso ((D2 >= 48) andalso (D2 =< 57)) ->
                Year = (((((Y1 - 48) * 1000) + ((Y2 - 48) * 100)) + ((Y3 - 48) * 10)) + Y4) - 48,
                Month = (((M1 - 48) * 10) + M2) - 48,
                Day = (((D1 - 48) * 10) + D2) - 48,
                gleam@result:'try'(month_from_int(Month), fun(Month@1) ->
                    Date = {date, Year, Month@1, Day},
                    case is_valid_date(Date) of
                        true ->
                            {ok, Date};

                        false ->
                            {error, nil}
                    end
                end);

            _ ->
                {error, nil}
        end
    end).

-spec n2(integer()) -> binary().
n2(Number) ->
    case Number < 10 of
        true ->
            <<"0"/utf8, (erlang:integer_to_binary(Number))/binary>>;

        false ->
            erlang:integer_to_binary(Number)
    end.

-spec n4(integer()) -> binary().
n4(Number) ->
    case nil of
        _ when Number < 10 ->
            <<"000"/utf8, (erlang:integer_to_binary(Number))/binary>>;

        _ when Number < 100 ->
            <<"00"/utf8, (erlang:integer_to_binary(Number))/binary>>;

        _ when Number < 1000 ->
            <<"0"/utf8, (erlang:integer_to_binary(Number))/binary>>;

        _ ->
            erlang:integer_to_binary(Number)
    end.

-spec to_rfc3339_full_date(date()) -> binary().
-doc(~" Render a [RFC 3339 formatted fill-date string][spec]. That is, `yyyy-mm-dd`.

 ```gleam
 let date = calendar.Date(year: 2004, month: calendar.November, day: 25)
 assert calendar.to_rfc3339_full_date(date) == \"2004-11-25\"
 ```

 RFC 3339 specifies that the year must be 4 digits, so dates with negative
 years or with years greater than 9999 will produce strings that cannot be
 parsed by `parse_rfc3339_full_date`.
").
to_rfc3339_full_date(Date) ->
    <<<<<<<<(case erlang:element(2, Date) of
        0 ->
            ~"0000";

        Year when Year < 0 ->
            <<"-"/utf8, (n4(0 - Year))/binary>>;

        Year@1 ->
            n4(Year@1)
    end)/binary, "-"/utf8>>/binary, (n2(month_to_int(erlang:element(3, Date))))/binary>>/binary, "-"/utf8>>/binary, (n2(erlang:element(4, Date)))/binary>>.

