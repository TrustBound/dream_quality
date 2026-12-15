-module(dream_test@coverage@report).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([ignored_range/3, ignored_first_line/1, ignored_last_line/1, ignored_reason/1, excluded_file/3, excluded_source_path/1, excluded_pattern/1, excluded_reason/1, new/1, file/2, add_ignored_ranges/2, ignored_ranges/1, add_excluded_files/2, excluded_files/1, add_inexact_line_files/2, inexact_line_files/1, files/1, source_path/1, lines/1, missed_ranges/1, hit_line_count/1, executable_line_count/1, total_hit_line_count/1, total_executable_line_count/1]).
-export_type([coverage_report/0, file_coverage/0, ignored_range/0, excluded_file/0, line_coverage/0]).
-moduledoc(~" Coverage data: which executable lines ran, and how often.

 A `CoverageReport` is what `coverage.finish` returns. The coverage table
 reporter renders one, and you can read one yourself to build your own
 output (for example, CI annotations or a custom summary).

 ## Reading a report

 ### Print the line counts of each file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/int
 import gleam/io
 import gleam/list

 pub fn print_summary(coverage_report: report.CoverageReport) -> Nil {
   list.each(report.files(coverage_report), print_file)
 }

 fn print_file(file: report.FileCoverage) -> Nil {
   io.println(
     report.source_path(file)
     <> \": \"
     <> int.to_string(report.hit_line_count(file))
     <> \"/\"
     <> int.to_string(report.executable_line_count(file)),
   )
 }
 ```

 ## Building a report

 `report.new` and `report.file` build a report from line counts you already
 have, so you can render it with the same table reporter.

 ## What was left out

 A report also holds what coverage left out, and why. `ignored_ranges`
 gives the lines of a file that `coverage:ignore` markers left out, with
 the text after each marker as the reason. `excluded_files` gives the
 files that `coverage.exclude` patterns left out, with the pattern and its
 reason. Use them to show exclusions in your own output.

 ## Available Functions

 | Category           | Functions                                             |
 |--------------------|-------------------------------------------------------|
 | **Build**          | `new`, `file`, `add_ignored_ranges`,                  |
 |                    | `add_excluded_files`                                  |
 | **Files**          | `files`, `source_path`, `lines`, `missed_ranges`      |
 | **Counts**         | `hit_line_count`, `executable_line_count`,            |
 |                    | `total_hit_line_count`, `total_executable_line_count` |
 | **Excluded**       | `ignored_ranges`, `excluded_files`                    |
 | **Line accuracy**  | `add_inexact_line_files`, `inexact_line_files`       |
 | **Ignored ranges** | `ignored_range`, `ignored_first_line`,                |
 |                    | `ignored_last_line`, `ignored_reason`                 |
 | **Excluded files** | `excluded_file`, `excluded_source_path`,              |
 |                    | `excluded_pattern`, `excluded_reason`                 |

 ## Import Style

 ### Import the report types <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type CoverageReport, LineCoverage}

 pub fn cart_report() -> CoverageReport {
   report.new([
     report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)]),
   ])
 }
 ```").

-opaque coverage_report() :: {coverage_report, list(file_coverage()), list(excluded_file()), list(binary())}.

-opaque file_coverage() :: {file_coverage, binary(), list(line_coverage()), list(ignored_range())}.

-opaque ignored_range() :: {ignored_range, integer(), integer(), gleam@option:option(binary())}.

-opaque excluded_file() :: {excluded_file, binary(), binary(), gleam@option:option(binary())}.

-type line_coverage() :: {line_coverage, integer(), integer()}.

-spec ignored_range(integer(), integer(), gleam@option:option(binary())) -> ignored_range().
-doc(~" Build an ignored line range.

 Use it to build a report yourself, for example to test your own output.
 `coverage.finish` builds these for you from `coverage:ignore` markers.

 ## Parameters

 - `first_line`: the first ignored line, 1-based
 - `last_line`: the last ignored line (equal to `first_line` for one line)
 - `reason`: the text after the marker, or `None` when the marker has no
   text

 ## Returns

 The ignored range.

 ## Example

 ### Build an ignored range with a reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/ignored_range.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type IgnoredRange}
 import gleam/option.{Some}

 pub fn debug_only_range() -> IgnoredRange {
   report.ignored_range(
     first_line: 40,
     last_line: 44,
     reason: Some(\"debug only\"),
   )
 }
 ```").
ignored_range(First_line, Last_line, Reason) ->
    {ignored_range, First_line, Last_line, Reason}.

-spec ignored_first_line(ignored_range()) -> integer().
-doc(~" The first line of an ignored range, 1-based.

 ## Example

 ### Read the first line of a range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/ignored_first_line.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{None}

 pub fn range_starts_at_line_forty() -> Int {
   report.ignored_range(first_line: 40, last_line: 44, reason: None)
   |> report.ignored_first_line()
   // -> 40
 }
 ```").
ignored_first_line(Range) ->
    erlang:element(2, Range).

-spec ignored_last_line(ignored_range()) -> integer().
-doc(~" The last line of an ignored range. It equals the first line when the
 range has one line.

 ## Example

 ### Read the last line of a range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/ignored_last_line.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{None}

 pub fn range_ends_at_line_forty_four() -> Int {
   report.ignored_range(first_line: 40, last_line: 44, reason: None)
   |> report.ignored_last_line()
   // -> 44
 }
 ```").
ignored_last_line(Range) ->
    erlang:element(3, Range).

-spec ignored_reason(ignored_range()) -> gleam@option:option(binary()).
-doc(~" The text after the marker of an ignored range, or `None` when the marker
 has no text.

 ## Example

 ### Read the reason of a range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/ignored_reason.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{type Option, Some}

 pub fn range_reason_is_debug_only() -> Option(String) {
   report.ignored_range(
     first_line: 40,
     last_line: 44,
     reason: Some(\"debug only\"),
   )
   |> report.ignored_reason()
   // -> Some(\"debug only\")
 }
 ```").
ignored_reason(Range) ->
    erlang:element(4, Range).

-spec excluded_file(binary(), binary(), gleam@option:option(binary())) -> excluded_file().
-doc(~" Build an excluded file.

 Use it to build a report yourself, for example to test your own output.
 `coverage.finish` builds these for you from `coverage.exclude` patterns.

 ## Parameters

 - `source_path`: the excluded file, for example
   `src/app/generated/db.gleam`
 - `pattern`: the first pattern that matches the file
 - `reason`: the reason given to `coverage.exclude_with_reason`, or `None`
   for `coverage.exclude`

 ## Returns

 The excluded file.

 ## Example

 ### Build an excluded file with a reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/excluded_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type ExcludedFile}
 import gleam/option.{Some}

 pub fn generated_database_file() -> ExcludedFile {
   report.excluded_file(
     source_path: \"src/app/generated/db.gleam\",
     pattern: \"src/app/generated/**\",
     reason: Some(\"generated code\"),
   )
 }
 ```").
excluded_file(Source_path, Pattern, Reason) ->
    {excluded_file, Source_path, Pattern, Reason}.

-spec excluded_source_path(excluded_file()) -> binary().
-doc(~" The path of an excluded file.

 ## Example

 ### Read the path of an excluded file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/excluded_source_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{None}

 pub fn excluded_path_is_generated_database() -> String {
   report.excluded_file(
     source_path: \"src/app/generated/db.gleam\",
     pattern: \"src/app/generated/**\",
     reason: None,
   )
   |> report.excluded_source_path()
   // -> \"src/app/generated/db.gleam\"
 }
 ```").
excluded_source_path(File) ->
    erlang:element(2, File).

-spec excluded_pattern(excluded_file()) -> binary().
-doc(~" The first exclude pattern that matches an excluded file.

 ## Example

 ### Read the pattern of an excluded file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/excluded_pattern.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{None}

 pub fn excluded_pattern_is_generated_folder() -> String {
   report.excluded_file(
     source_path: \"src/app/generated/db.gleam\",
     pattern: \"src/app/generated/**\",
     reason: None,
   )
   |> report.excluded_pattern()
   // -> \"src/app/generated/**\"
 }
 ```").
excluded_pattern(File) ->
    erlang:element(3, File).

-spec excluded_reason(excluded_file()) -> gleam@option:option(binary()).
-doc(~" The reason an excluded file was left out, or `None` when the pattern was
 given with `coverage.exclude`.

 ## Example

 ### Read the reason of an excluded file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/excluded_reason.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report
 import gleam/option.{type Option, Some}

 pub fn excluded_reason_is_generated_code() -> Option(String) {
   report.excluded_file(
     source_path: \"src/app/generated/db.gleam\",
     pattern: \"src/app/generated/**\",
     reason: Some(\"generated code\"),
   )
   |> report.excluded_reason()
   // -> Some(\"generated code\")
 }
 ```").
excluded_reason(File) ->
    erlang:element(4, File).

-spec new(list(file_coverage())) -> coverage_report().
-doc(~" Build a report from file coverages.

 Files keep the order you give.

 ## Example

 ### Build a report with one file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type CoverageReport, LineCoverage}

 pub fn report_with_one_file() -> CoverageReport {
   report.new([
     report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)]),
   ])
 }
 ```").
new(Files) ->
    {coverage_report, Files, [], []}.

-spec compare_lines(line_coverage(), line_coverage()) -> gleam@order:order().
compare_lines(Left, Right) ->
    gleam@int:compare(erlang:element(2, Left), erlang:element(2, Right)).

-spec file(binary(), list(line_coverage())) -> file_coverage().
-doc(~" Build the coverage of one source file.

 Lines are sorted by line number. A line number that appears more than once
 keeps every entry, so give each executable line once.

 ## Example

 ### Build a file with unsorted lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type FileCoverage, LineCoverage}

 pub fn cart_file_with_sorted_lines() -> FileCoverage {
   report.file(\"src/app/cart.gleam\", [
     LineCoverage(line: 4, calls: 0),
     LineCoverage(line: 3, calls: 2),
   ])
   // lines are stored as line 3, then line 4
 }
 ```").
file(Source_path, Lines) ->
    {file_coverage, Source_path, gleam@list:sort(Lines, fun compare_lines/2), []}.

-spec compare_ranges(ignored_range(), ignored_range()) -> gleam@order:order().
compare_ranges(Left, Right) ->
    gleam@int:compare(erlang:element(2, Left), erlang:element(2, Right)).

-spec add_ignored_ranges(file_coverage(), list(ignored_range())) -> file_coverage().
-doc(~" Add the line ranges that coverage markers left out of a file.

 The ranges are added to the ones the file already has, then sorted by
 first line. They do not change the counts: give `report.file` only the
 lines that are measured.

 ## Parameters

 - `file`: the file coverage to add the ranges to
 - `ranges`: the ignored line ranges, with their reasons

 ## Returns

 The file coverage with the ranges.

 ## Example

 ### Ignore lines of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/add_ignored_ranges.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type FileCoverage, LineCoverage}
 import gleam/option.{Some}

 pub fn cart_file_with_debug_lines_ignored() -> FileCoverage {
   report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)])
   |> report.add_ignored_ranges([
     report.ignored_range(
       first_line: 40,
       last_line: 44,
       reason: Some(\"debug only\"),
     ),
   ])
 }
 ```").
add_ignored_ranges(File, Ranges) ->
    {file_coverage, erlang:element(2, File), erlang:element(3, File), gleam@list:sort(lists:append(erlang:element(4, File), Ranges), fun compare_ranges/2)}.

-spec ignored_ranges(file_coverage()) -> list(ignored_range()).
-doc(~" The line ranges that coverage markers left out of a file, sorted by
 first line.

 `coverage.finish` fills them in for every file in the report, also for
 files that only `coverage.merge_lcov` covers.

 ## Example

 ### Read the ignored ranges of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/ignored_ranges.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type IgnoredRange}
 import gleam/option.{None}

 pub fn ignored_ranges_of_cart_file() -> List(IgnoredRange) {
   report.file(\"src/app/cart.gleam\", [])
   |> report.add_ignored_ranges([
     report.ignored_range(first_line: 71, last_line: 71, reason: None),
   ])
   |> report.ignored_ranges()
   // -> [report.ignored_range(first_line: 71, last_line: 71, reason: None)]
 }
 ```").
ignored_ranges(File) ->
    erlang:element(4, File).

-spec add_excluded_files(coverage_report(), list(excluded_file())) -> coverage_report().
-doc(~" Add the source files that exclude patterns left out of a report.

 The files are added after the ones the report already has, in the order
 given. They do not change the counts.

 ## Parameters

 - `report`: the report to add the files to
 - `files`: the excluded files, with their patterns and reasons

 ## Returns

 The report with the excluded files.

 ## Example

 ### Exclude a generated file from a report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/add_excluded_files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type CoverageReport, LineCoverage}
 import gleam/option.{Some}

 pub fn report_with_generated_file_excluded() -> CoverageReport {
   let cart_file =
     report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)])
   report.new([cart_file])
   |> report.add_excluded_files([
     report.excluded_file(
       source_path: \"src/app/generated/db.gleam\",
       pattern: \"src/app/generated/**\",
       reason: Some(\"generated code\"),
     ),
   ])
 }
 ```").
add_excluded_files(Report, Files) ->
    {coverage_report, erlang:element(2, Report), lists:append(erlang:element(3, Report), Files), erlang:element(4, Report)}.

-spec excluded_files(coverage_report()) -> list(excluded_file()).
-doc(~" The source files that exclude patterns left out of a report.

 `coverage.finish` gives them sorted by path.

 ## Example

 ### Read the excluded files of a report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/excluded_files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type ExcludedFile}
 import gleam/option.{None}

 pub fn excluded_files_of_report() -> List(ExcludedFile) {
   let generated_file =
     report.excluded_file(
       source_path: \"src/app/generated/db.gleam\",
       pattern: \"src/app/generated/**\",
       reason: None,
     )
   report.new([])
   |> report.add_excluded_files([generated_file])
   |> report.excluded_files()
   // -> [generated_file]
 }
 ```").
excluded_files(Report) ->
    erlang:element(3, Report).

-spec add_inexact_line_files(coverage_report(), list(binary())) -> coverage_report().
-doc(~" Mark source files whose line numbers may be off.

 `coverage.finish` adds every measured `.gleam` file that a Gleam version
 before 1.19 built. Those versions map only the first line of each function
 to its Gleam source line, so the other lines of a function can have the
 wrong number. Call it yourself when you build a report from other data.

 ## Parameters

 - `report`: the report to add to
 - `source_paths`: the source files, added after the files already marked

 ## Returns

 The report with the files marked.

 ## Example

 ### Mark a file as having inexact lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/add_inexact_line_files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type CoverageReport, LineCoverage}

 pub fn report_with_inexact_cart_lines() -> CoverageReport {
   let cart_file =
     report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)])
   report.new([cart_file])
   |> report.add_inexact_line_files([\"src/app/cart.gleam\"])
 }
 ```").
add_inexact_line_files(Report, Source_paths) ->
    {coverage_report, erlang:element(2, Report), erlang:element(3, Report), lists:append(erlang:element(4, Report), Source_paths)}.

-spec inexact_line_files(coverage_report()) -> list(binary()).
-doc(~" The source files whose line numbers may be off, because a Gleam version
 before 1.19 built them.

 `coverage.finish` gives them sorted by path. The list is empty when every
 measured file has exact line numbers. Use it to warn in your own output,
 as the coverage table does.

 ## Example

 ### Read the files with inexact lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/inexact_line_files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report

 pub fn inexact_line_files_of_report() -> List(String) {
   report.new([])
   |> report.add_inexact_line_files([\"src/app/cart.gleam\"])
   |> report.inexact_line_files()
   // -> [\"src/app/cart.gleam\"]
 }
 ```").
inexact_line_files(Report) ->
    erlang:element(4, Report).

-spec files(coverage_report()) -> list(file_coverage()).
-doc(~" The files of a report, in the order they were given.

 ## Example

 ### Read the files of a report <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/files.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type FileCoverage, LineCoverage}

 pub fn files_of_report() -> List(FileCoverage) {
   let cart_file =
     report.file(\"src/app/cart.gleam\", [LineCoverage(line: 3, calls: 1)])
   report.new([cart_file])
   |> report.files()
   // -> [cart_file]
 }
 ```").
files(Report) ->
    erlang:element(2, Report).

-spec source_path(file_coverage()) -> binary().
-doc(~" The path of the source file, for example `src/app/cart.gleam`.

 ## Example

 ### Read the path of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/source_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report

 pub fn source_path_of_cart_file() -> String {
   report.file(\"src/app/cart.gleam\", [])
   |> report.source_path()
   // -> \"src/app/cart.gleam\"
 }
 ```").
source_path(File) ->
    erlang:element(2, File).

-spec lines(file_coverage()) -> list(line_coverage()).
-doc(~" The executable lines of the file, sorted by line number.

 ## Example

 ### Read the lines of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/lines.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{type LineCoverage, LineCoverage}

 pub fn lines_of_file() -> List(LineCoverage) {
   report.file(\"src/a.gleam\", [LineCoverage(line: 3, calls: 1)])
   |> report.lines()
   // -> [LineCoverage(line: 3, calls: 1)]
 }
 ```").
lines(File) ->
    erlang:element(3, File).

-spec merge_ranges(list(integer()), gleam@option:option({integer(), integer()}), list({integer(), integer()})) -> list({integer(), integer()}).
merge_ranges(Numbers, Open_range, Ranges_reversed) ->
    case {Numbers, Open_range} of
        {[], none} ->
            lists:reverse(Ranges_reversed);

        {[], {some, Range}} ->
            lists:reverse([Range | Ranges_reversed]);

        {[Number | Rest], none} ->
            merge_ranges(Rest, {some, {Number, Number}}, []);

        {[Number@1 | Rest@1], {some, {First, Last}}} when Number@1 =:= (Last + 1) ->
            merge_ranges(Rest@1, {some, {First, Number@1}}, Ranges_reversed);

        {[Number@2 | Rest@2], {some, Range@1}} ->
            merge_ranges(Rest@2, {some, {Number@2, Number@2}}, [Range@1 | Ranges_reversed])
    end.

-spec line_number(line_coverage()) -> integer().
line_number(Line) ->
    erlang:element(2, Line).

-spec line_was_missed(line_coverage()) -> boolean().
line_was_missed(Line) ->
    erlang:element(3, Line) =:= 0.

-spec missed_ranges(file_coverage()) -> list({integer(), integer()}).
-doc(~" The lines of a file that did not run, as ranges of line numbers.

 Consecutive line numbers merge into one range. A single line is a range
 whose first and last line are the same.

 ## Parameters

 - `file`: the file to read

 ## Returns

 `#(first_line, last_line)` pairs, sorted by line number.

 ## Example

 ### Find the missed line ranges <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/missed_ranges.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{LineCoverage}

 pub fn missed_ranges_of_file() -> List(#(Int, Int)) {
   report.file(\"src/a.gleam\", [
     LineCoverage(line: 1, calls: 0),
     LineCoverage(line: 2, calls: 0),
     LineCoverage(line: 3, calls: 1),
     LineCoverage(line: 5, calls: 0),
   ])
   |> report.missed_ranges()
   // -> [#(1, 2), #(5, 5)]
 }
 ```").
missed_ranges(File) ->
    _pipe = erlang:element(3, File),
    _pipe@1 = gleam@list:filter(_pipe, fun line_was_missed/1),
    _pipe@2 = gleam@list:map(_pipe@1, fun line_number/1),
    merge_ranges(_pipe@2, none, []).

-spec line_was_hit(line_coverage()) -> boolean().
line_was_hit(Line) ->
    erlang:element(3, Line) > 0.

-spec hit_line_count(file_coverage()) -> integer().
-doc(~" Count the lines of a file that ran at least once.

 ## Example

 ### Count the lines that ran <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/hit_line_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{LineCoverage}

 pub fn one_line_was_hit() -> Int {
   report.file(\"src/a.gleam\", [
     LineCoverage(line: 1, calls: 3),
     LineCoverage(line: 2, calls: 0),
   ])
   |> report.hit_line_count()
   // -> 1
 }
 ```").
hit_line_count(File) ->
    gleam@list:count(erlang:element(3, File), fun line_was_hit/1).

-spec executable_line_count(file_coverage()) -> integer().
-doc(~" Count the executable lines of a file.

 Blank lines, comments and type definitions are not executable, so they
 are not counted.

 ## Example

 ### Count the executable lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/executable_line_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{LineCoverage}

 pub fn two_lines_are_executable() -> Int {
   report.file(\"src/a.gleam\", [
     LineCoverage(line: 1, calls: 3),
     LineCoverage(line: 2, calls: 0),
   ])
   |> report.executable_line_count()
   // -> 2
 }
 ```").
executable_line_count(File) ->
    erlang:length(erlang:element(3, File)).

-spec add_hit_lines(integer(), file_coverage()) -> integer().
add_hit_lines(Total, File) ->
    Total + hit_line_count(File).

-spec total_hit_line_count(coverage_report()) -> integer().
-doc(~" Count the lines that ran, over every file in a report.

 ## Example

 ### Count the lines that ran in all files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/total_hit_line_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{LineCoverage}

 pub fn hit_lines_in_all_files() -> Int {
   let cart_file =
     report.file(\"src/app/cart.gleam\", [
       LineCoverage(line: 3, calls: 1),
       LineCoverage(line: 4, calls: 0),
     ])
   let types_file =
     report.file(\"src/app/types.gleam\", [LineCoverage(line: 1, calls: 2)])
   report.new([cart_file, types_file])
   |> report.total_hit_line_count()
   // -> 2
 }
 ```").
total_hit_line_count(Report) ->
    gleam@list:fold(erlang:element(2, Report), 0, fun add_hit_lines/2).

-spec add_executable_lines(integer(), file_coverage()) -> integer().
add_executable_lines(Total, File) ->
    Total + executable_line_count(File).

-spec total_executable_line_count(coverage_report()) -> integer().
-doc(~" Count the executable lines, over every file in a report.

 ## Example

 ### Count the executable lines in all files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/report/total_executable_line_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/report.{LineCoverage}

 pub fn executable_lines_in_all_files() -> Int {
   let cart_file =
     report.file(\"src/app/cart.gleam\", [
       LineCoverage(line: 3, calls: 1),
       LineCoverage(line: 4, calls: 0),
     ])
   let types_file =
     report.file(\"src/app/types.gleam\", [LineCoverage(line: 1, calls: 2)])
   report.new([cart_file, types_file])
   |> report.total_executable_line_count()
   // -> 3
 }
 ```").
total_executable_line_count(Report) ->
    gleam@list:fold(erlang:element(2, Report), 0, fun add_executable_lines/2).

