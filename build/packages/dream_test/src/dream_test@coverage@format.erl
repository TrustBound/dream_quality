-module(dream_test@coverage@format).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([percent/2, line_counts/2, line_range/2, missed_lines/1, ignored_range/1, excluded_file/1, file_count/1, excluded_summary/1, escape_markup/1]).
-moduledoc(~" Text for the parts of a coverage report.

 The coverage table, the Markdown summary and the HTML report use these
 functions, so they write percents, line ranges and exclusions the same
 way. A custom
 reporter can use them to match that text.

 ### Write a percent <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn ninety_percent() -> String {
   format.percent(hit: 18, total: 20)
   // -> \"90.0%\"
 }
 ```

 Percents round down, so `100.0%` means every line ran.

 ## Available Functions

 | Category       | Functions                                         |
 |----------------|---------------------------------------------------|
 | **Counts**     | `percent`, `line_counts`, `file_count`            |
 | **Lines**      | `line_range`, `missed_lines`                      |
 | **Exclusions** | `ignored_range`, `excluded_file`, `excluded_summary` |
 | **Markup**     | `escape_markup`                                   |

 ## Import Style

 ### Import the format module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn all_lines_ran() -> String {
   format.percent(hit: 20, total: 20)
   // -> \"100.0%\"
 }
 ```").

-spec tenths_text(integer()) -> binary().
tenths_text(Tenths) ->
    <<<<<<(erlang:integer_to_binary(Tenths div 10))/binary, "."/utf8>>/binary, (erlang:integer_to_binary(Tenths rem 10))/binary>>/binary, "%"/utf8>>.

-spec percent(integer(), integer()) -> binary().
-doc(~" Write `hit / total` as a percent with one decimal place.

 The percent rounds down, so `100.0%` means every line ran. With no
 executable lines, the text is `-`.

 ## Parameters

 - `hit`: the executable lines that ran
 - `total`: the executable lines

 ## Returns

 The percent text, for example `96.6%`.

 ## Example

 ### Write a percent that rounds down <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/percent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn percent_rounds_down() -> String {
   format.percent(hit: 58, total: 60)
   // -> \"96.6%\"
 }
 ```").
percent(Hit, Total) ->
    case Total of
        0 ->
            ~"-";

        _ ->
            tenths_text(case Total of
                0 ->
                    0;

                _value ->
                    (Hit * 1000) div _value
            end)
    end.

-spec line_counts(integer(), integer()) -> binary().
-doc(~" Write the lines that ran and the executable lines as `hit/total`.

 ## Parameters

 - `hit`: the executable lines that ran
 - `total`: the executable lines

 ## Returns

 The counts text, for example `18/20`.

 ## Example

 ### Write the line counts <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/line_counts.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn eighteen_of_twenty() -> String {
   format.line_counts(hit: 18, total: 20)
   // -> \"18/20\"
 }
 ```").
line_counts(Hit, Total) ->
    <<<<(erlang:integer_to_binary(Hit))/binary, "/"/utf8>>/binary, (erlang:integer_to_binary(Total))/binary>>.

-spec line_range(integer(), integer()) -> binary().
-doc(~" Write a range of line numbers.

 ## Parameters

 - `first`: the first line of the range
 - `last`: the last line of the range

 ## Returns

 `first-last`, or only the number when the range has one line.

 ## Example

 ### Write a line range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/line_range.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn lines_twelve_to_thirteen() -> String {
   format.line_range(first: 12, last: 13)
   // -> \"12-13\"
 }
 ```").
line_range(First, Last) ->
    case First =:= Last of
        true ->
            erlang:integer_to_binary(First);

        false ->
            <<<<(erlang:integer_to_binary(First))/binary, "-"/utf8>>/binary, (erlang:integer_to_binary(Last))/binary>>
    end.

-spec range_text({integer(), integer()}) -> binary().
range_text(Range) ->
    line_range(erlang:element(1, Range), erlang:element(2, Range)).

-spec missed_lines(dream_test@coverage@report:file_coverage()) -> list(binary()).
-doc(~" Write the lines of a file that did not run, as ranges.

 ## Parameters

 - `file`: the file to read

 ## Returns

 One text per range of `report.missed_ranges`, in line order.

 ## Example

 ### Write the missed lines of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/missed_lines.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format
 import dream_test/coverage/report.{LineCoverage}

 pub fn missed_lines_of_file() -> List(String) {
   report.file(\"src/a.gleam\", [
     LineCoverage(line: 12, calls: 0),
     LineCoverage(line: 13, calls: 0),
     LineCoverage(line: 20, calls: 0),
   ])
   |> format.missed_lines()
   // -> [\"12-13\", \"20\"]
 }
 ```").
missed_lines(File) ->
    gleam@list:map(dream_test@coverage@report:missed_ranges(File), fun range_text/1).

-spec reason_suffix(gleam@option:option(binary())) -> binary().
reason_suffix(Reason) ->
    case Reason of
        {some, Text} ->
            <<<<" ("/utf8, Text/binary>>/binary, ")"/utf8>>;

        none ->
            ~""
    end.

-spec ignored_range(dream_test@coverage@report:ignored_range()) -> binary().
-doc(~" Write the lines that an ignore marker left out, with the reason.

 ## Parameters

 - `range`: the ignored range

 ## Returns

 The range, then the reason in parentheses when the marker has one.

 ## Example

 ### Write an ignored range with its reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/ignored_range.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format
 import dream_test/coverage/report
 import gleam/option.{Some}

 pub fn debug_only_range_text() -> String {
   report.ignored_range(
     first_line: 40,
     last_line: 44,
     reason: Some(\"debug only\"),
   )
   |> format.ignored_range()
   // -> \"40-44 (debug only)\"
 }
 ```").
ignored_range(Range) ->
    <<(line_range(dream_test@coverage@report:ignored_first_line(Range), dream_test@coverage@report:ignored_last_line(Range)))/binary, (reason_suffix(dream_test@coverage@report:ignored_reason(Range)))/binary>>.

-spec excluded_file(dream_test@coverage@report:excluded_file()) -> binary().
-doc(~" Write why a pattern left a file out.

 ## Parameters

 - `file`: the excluded file

 ## Returns

 `excluded: matches` and the pattern, then the reason in parentheses when
 the pattern has one.

 ## Example

 ### Write an excluded file with its reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/excluded_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format
 import dream_test/coverage/report
 import gleam/option.{Some}

 pub fn generated_file_text() -> String {
   report.excluded_file(
     source_path: \"src/app/generated/db.gleam\",
     pattern: \"src/app/generated/**\",
     reason: Some(\"generated code\"),
   )
   |> format.excluded_file()
   // -> \"excluded: matches src/app/generated/** (generated code)\"
 }
 ```").
excluded_file(File) ->
    <<<<"excluded: matches "/utf8, (dream_test@coverage@report:excluded_pattern(File))/binary>>/binary, (reason_suffix(dream_test@coverage@report:excluded_reason(File)))/binary>>.

-spec count_text(integer(), binary()) -> binary().
count_text(Count, Noun) ->
    case Count of
        1 ->
            <<"1 "/utf8, Noun/binary>>;

        _ ->
            <<<<<<(erlang:integer_to_binary(Count))/binary, " "/utf8>>/binary, Noun/binary>>/binary, "s"/utf8>>
    end.

-spec file_count(integer()) -> binary().
-doc(~" Write a count of files: `1 file`, `2 files`.

 ## Parameters

 - `count`: how many files

 ## Returns

 The count and the word `file`, plural when the count is not 1.

 ## Example

 ### Write a file count <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/file_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn two_files() -> String {
   format.file_count(2)
   // -> \"2 files\"
 }
 ```").
file_count(Count) ->
    count_text(Count, ~"file").

-spec lines_in_files_text(integer(), integer()) -> binary().
lines_in_files_text(Line_count, Files) ->
    <<<<(count_text(Line_count, ~"line"))/binary, " in "/utf8>>/binary, (file_count(Files))/binary>>.

-spec add_range_line_count(integer(), dream_test@coverage@report:ignored_range()) -> integer().
add_range_line_count(Total, Range) ->
    ((Total + dream_test@coverage@report:ignored_last_line(Range)) - dream_test@coverage@report:ignored_first_line(Range)) + 1.

-spec add_ignored_line_count(integer(), dream_test@coverage@report:file_coverage()) -> integer().
add_ignored_line_count(Total, File) ->
    gleam@list:fold(dream_test@coverage@report:ignored_ranges(File), Total, fun add_range_line_count/2).

-spec has_ignored_ranges(dream_test@coverage@report:file_coverage()) -> boolean().
has_ignored_ranges(File) ->
    not gleam@list:is_empty(dream_test@coverage@report:ignored_ranges(File)).

-spec excluded_summary(dream_test@coverage@report:coverage_report()) -> gleam@option:option(binary()).
-doc(~" Count what a report left out.

 ## Parameters

 - `report`: the report to read

 ## Returns

 - `Some` with the excluded files and the ignored lines, for example
   `Excluded: 1 file, 6 lines in 1 file`
 - `None` when the report left nothing out

 ## Example

 ### Write the summary of a report with no exclusions <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/excluded_summary.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format
 import dream_test/coverage/report
 import gleam/option.{type Option}

 pub fn nothing_was_excluded() -> Option(String) {
   report.new([])
   |> format.excluded_summary()
   // -> None
 }
 ```").
excluded_summary(Coverage_report) ->
    Excluded_count = erlang:length(dream_test@coverage@report:excluded_files(Coverage_report)),
    Files_with_ranges = gleam@list:filter(dream_test@coverage@report:files(Coverage_report), fun has_ignored_ranges/1),
    Line_count = gleam@list:fold(Files_with_ranges, 0, fun add_ignored_line_count/2),
    Ranges_text = lines_in_files_text(Line_count, erlang:length(Files_with_ranges)),
    case {Excluded_count, Line_count} of
        {0, 0} ->
            none;

        {_, 0} ->
            {some, <<"Excluded: "/utf8, (file_count(Excluded_count))/binary>>};

        {0, _} ->
            {some, <<"Excluded: "/utf8, Ranges_text/binary>>};

        {_, _} ->
            {some, <<<<<<"Excluded: "/utf8, (file_count(Excluded_count))/binary>>/binary, ", "/utf8>>/binary, Ranges_text/binary>>}
    end.

-spec escape_markup(binary()) -> binary().
-doc(~" Escape the five characters that HTML and XML give a meaning to.

 `&` becomes `&amp;`, `<` becomes `&lt;`, `>` becomes `&gt;`, `\"`
 becomes `&quot;` and `'` becomes `&apos;`. The result is safe in element
 text and in quoted attribute values. The Cobertura XML and the HTML report
 escape every path, reason and source line with it.

 ## Parameters

 - `text`: the text to escape

 ## Returns

 The escaped text.

 ## Example

 ### Escape markup characters <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/format/escape_markup.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/format

 pub fn escaped_comparison() -> String {
   format.escape_markup(\"a < b && c\")
   // -> \"a &lt; b &amp;&amp; c\"
 }
 ```").
escape_markup(Text) ->
    _pipe = Text,
    _pipe@1 = gleam@string:replace(_pipe, ~"&", ~"&amp;"),
    _pipe@2 = gleam@string:replace(_pipe@1, ~"<", ~"&lt;"),
    _pipe@3 = gleam@string:replace(_pipe@2, ~">", ~"&gt;"),
    _pipe@4 = gleam@string:replace(_pipe@3, ~"\"", ~"&quot;"),
    gleam@string:replace(_pipe@4, ~"'", ~"&apos;").

