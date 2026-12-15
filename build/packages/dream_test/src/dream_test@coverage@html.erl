-module(dream_test@coverage@html).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([page_path/1, index/1, combined/2, source_page/2]).
-export_type([file_links/0, source_page/0]).
-moduledoc(~" Coverage as HTML: an index and one page per source file, or one
 combined page.

 `coverage.html_path` writes the index and the source pages to a
 directory when coverage finishes. Open `index.html` in a browser.
 `coverage.html_file` writes the combined page to one file. Either or
 both can be on. Call the functions here yourself to build the pages in
 a custom pipeline, for example to serve them from a development server.

 ### Write the HTML pages to files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_html_pages() -> CoverageConfig {
   coverage.new()
   |> coverage.html_path(\"build/coverage/html\")
   |> coverage.html_file(\"build/coverage/all.html\")
 }
 ```

 ## Pages

 - `index.html` has a row per file like the coverage table: lines, cover,
   missing lines and ignored lines. Excluded files have a row with their
   pattern and reason. A `Total` row and the `Excluded:` summary follow.
   Each file name links to its page.
 - Each source page shows every line of the source with its line number
   and hit count. A row has the class `hit`, `missed`, `not-executable` or
   `ignored`. An ignored row has a `title` with its reason, and the page
   lists the ignored ranges above the source.
 - The combined page has the same table as `index.html`, then the same
   annotated source of each file, in the order of the table. Each file is
   in a `<section>` with an `id`, and each file name in the table links to
   its section.

 The pages are self-contained: the CSS is inline, there is no JavaScript
 and nothing loads from another place. The colours follow the light or
 dark setting of the browser. The `Cover` cell is green at `100.0%`,
 yellow from `50.0%` and red below `50.0%`. Every path, reason and source
 line is escaped.

 ## Page paths

 A source page is at `files/<source path>.html` in the directory, for
 example `files/src/app/cart.gleam.html`. Letters, digits, `.`, `_` and
 `-` stay as they are. Each other character becomes `~` and the two hex
 digits of each of its UTF-8 bytes, for example a space becomes `~20`. A
 `.` or `..` part, a folder part that ends in `.html`, and an empty part
 (from a path that starts with `/`) are changed too, so no two source
 paths get the same page, and no page leaves the `files` folder.

 ## Section ids

 The `id` of a section on the combined page is `file-` and the source
 path, with the same character rule as page paths. A `/` also becomes
 `~2F`. For example, `src/app/my cart.gleam` has the id
 `file-src~2Fapp~2Fmy~20cart.gleam`. A `~` in a path becomes `~7E`, so
 no two source paths get the same id.

 ## Available Functions

 | Category  | Functions                         |
 |-----------|-----------------------------------|
 | **Pages** | `index`, `source_page`, `combined` |
 | **Paths** | `page_path`                       |

 ## Import Style

 ### Import the HTML module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/html

 pub fn page_of_cart_file() -> String {
   html.page_path(\"src/app/cart.gleam\")
   // -> \"files/src/app/cart.gleam.html\"
 }
 ```").

-type file_links() :: page_links | section_links.

-type source_page() :: {source_page, gleam@dict:dict(integer(), integer()), gleam@dict:dict(integer(), gleam@option:option(binary()))}.

-spec excluded_summary(dream_test@coverage@report:coverage_report()) -> binary().
excluded_summary(Coverage_report) ->
    case dream_test@coverage@format:excluded_summary(Coverage_report) of
        {some, Summary} ->
            <<<<"<p>"/utf8, (dream_test@coverage@format:escape_markup(Summary))/binary>>/binary, "</p>\n"/utf8>>;

        none ->
            ~""
    end.

-spec class_attribute(binary()) -> binary().
class_attribute(Class) ->
    case Class of
        ~"" ->
            ~"";

        _ ->
            <<<<" class=\""/utf8, Class/binary>>/binary, "\""/utf8>>
    end.

-spec cell(binary(), binary()) -> binary().
cell(Text, Class) ->
    <<<<<<<<"<td"/utf8, (class_attribute(Class))/binary>>/binary, ">"/utf8>>/binary, (dream_test@coverage@format:escape_markup(Text))/binary>>/binary, "</td>"/utf8>>.

-spec percent_class(integer(), integer()) -> binary().
-doc(~" Green at 100%, yellow from 50%, red below 50%. A file with no executable
 lines counts as fully covered.").
percent_class(Hit, Total) ->
    case {Hit =:= Total, (Hit * 2) >= Total} of
        {true, _} ->
            ~"complete";

        {false, true} ->
            ~"partial";

        {false, false} ->
            ~"low"
    end.

-spec percent_cell(integer(), integer()) -> binary().
percent_cell(Hit, Total) ->
    cell(dream_test@coverage@format:percent(Hit, Total), <<"number "/utf8, (percent_class(Hit, Total))/binary>>).

-spec counts_cell(integer(), integer()) -> binary().
counts_cell(Hit, Total) ->
    cell(dream_test@coverage@format:line_counts(Hit, Total), ~"number").

-spec row(list(binary())) -> binary().
row(Cells) ->
    <<<<"<tr>"/utf8, (erlang:list_to_binary(Cells))/binary>>/binary, "</tr>\n"/utf8>>.

-spec excluded_file_row(dream_test@coverage@report:excluded_file()) -> binary().
excluded_file_row(File) ->
    row([cell(dream_test@coverage@report:excluded_source_path(File), ~""), cell(~"", ~""), cell(~"", ~""), cell(~"", ~""), cell(dream_test@coverage@format:excluded_file(File), ~"")]).

-spec encode_bytes(bitstring(), binary()) -> binary().
encode_bytes(Bytes, Encoded) ->
    case Bytes of
        <<Byte, Rest/binary>> ->
            encode_bytes(Rest, <<<<Encoded/binary, "~"/utf8>>/binary, (gleam@string:pad_start(gleam@int:to_base16(Byte), 2, ~"0"))/binary>>);

        _ ->
            Encoded
    end.

-spec is_safe_character(integer()) -> boolean().
-doc(~" Letters, digits, `.`, `_` and `-`.").
is_safe_character(Code) ->
    case Code of
        _ when (Code >= 97) andalso (Code =< 122) ->
            true;

        _ when (Code >= 65) andalso (Code =< 90) ->
            true;

        _ when (Code >= 48) andalso (Code =< 57) ->
            true;

        46 ->
            true;

        95 ->
            true;

        45 ->
            true;

        _ ->
            false
    end.

-spec encode_codepoint(integer()) -> binary().
encode_codepoint(Codepoint) ->
    case is_safe_character(gleam_stdlib:identity(Codepoint)) of
        true ->
            gleam_stdlib:utf_codepoint_list_to_string([Codepoint]);

        false ->
            encode_bytes(<<Codepoint/utf8>>, ~"")
    end.

-spec encode_characters(binary()) -> binary().
encode_characters(Text) ->
    erlang:list_to_binary(gleam@list:map(gleam@string:to_utf_codepoints(Text), fun encode_codepoint/1)).

-spec section_id(binary()) -> binary().
-doc(~" The id of the section of a source file on the combined page.").
section_id(Source_path) ->
    <<"file-"/utf8, (encode_characters(Source_path))/binary>>.

-spec encode_part(binary()) -> binary().
encode_part(Part) ->
    case Part of
        ~"" ->
            ~"~";

        ~"." ->
            ~"~2E";

        ~".." ->
            ~"~2E~2E";

        _ ->
            encode_characters(Part)
    end.

-spec encode_folder(binary()) -> binary().
-doc(~" A folder part that ends in `.html` gets its last `.` escaped, so it never
 has the name of a page.").
encode_folder(Part) ->
    case gleam_stdlib:string_ends_with(Part, ~".html") of
        true ->
            <<(encode_characters(gleam@string:drop_end(Part, 5)))/binary, "~2Ehtml"/utf8>>;

        false ->
            encode_part(Part)
    end.

-spec page_path(binary()) -> binary().
-doc(~" The path of the page of a source file, relative to the HTML directory.

 The index links to this path, and `coverage.html_path` writes each
 source page here. The module docs list how the path is made safe.

 ## Parameters

 - `source_path`: the source path, from `report.source_path`

 ## Returns

 The page path, for example `files/src/app/cart.gleam.html`.

 ## Example

 ### Find the page path of a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/page_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/html

 pub fn page_path_with_space() -> String {
   html.page_path(\"src/app/my cart.gleam\")
   // -> \"files/src/app/my~20cart.gleam.html\"
 }
 ```").
page_path(Source_path) ->
    Parts = gleam@string:split(Source_path, ~"/"),
    {Folders, File_name} = gleam@list:split(Parts, erlang:length(Parts) - 1),
    Encoded = lists:append(gleam@list:map(Folders, fun encode_folder/1), gleam@list:map(File_name, fun encode_part/1)),
    <<<<"files/"/utf8, (gleam@string:join(Encoded, ~"/"))/binary>>/binary, ".html"/utf8>>.

-spec file_link(file_links(), binary()) -> binary().
file_link(Links, Source_path) ->
    case Links of
        page_links ->
            page_path(Source_path);

        section_links ->
            <<"#"/utf8, (section_id(Source_path))/binary>>
    end.

-spec file_row(dream_test@coverage@report:file_coverage(), file_links()) -> binary().
file_row(File, Links) ->
    Source_path = dream_test@coverage@report:source_path(File),
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    row([<<<<<<<<"<td><a href=\""/utf8, (dream_test@coverage@format:escape_markup(file_link(Links, Source_path)))/binary>>/binary, "\">"/utf8>>/binary, (dream_test@coverage@format:escape_markup(Source_path))/binary>>/binary, "</a></td>"/utf8>>, counts_cell(Hit, Total), percent_cell(Hit, Total), cell(gleam@string:join(dream_test@coverage@format:missed_lines(File), ~", "), ~""), cell(gleam@string:join(gleam@list:map(dream_test@coverage@report:ignored_ranges(File), fun dream_test@coverage@format:ignored_range/1), ~", "), ~"")]).

-spec file_rows(list(dream_test@coverage@report:file_coverage()), file_links(), list(binary())) -> binary().
file_rows(Files, Links, Rows_reversed) ->
    case Files of
        [] ->
            erlang:list_to_binary(lists:reverse(Rows_reversed));

        [File | Rest] ->
            file_rows(Rest, Links, [file_row(File, Links) | Rows_reversed])
    end.

-spec summary_table(dream_test@coverage@report:coverage_report(), file_links()) -> binary().
-doc(~" The table of files with a total row, and the summary of excluded files.").
summary_table(Coverage_report, Links) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Coverage_report),
    Total = dream_test@coverage@report:total_executable_line_count(Coverage_report),
    erlang:list_to_binary([~"<table>\n", ~"<thead><tr><th>File</th><th class=\"number\">Lines</th><th class=\"number\">Cover</th><th>Missing</th><th>Excluded</th></tr></thead>\n", ~"<tbody>\n", file_rows(dream_test@coverage@report:files(Coverage_report), Links, []), erlang:list_to_binary(gleam@list:map(dream_test@coverage@report:excluded_files(Coverage_report), fun excluded_file_row/1)), ~"</tbody>\n", ~"<tfoot>", row([cell(~"Total", ~""), counts_cell(Hit, Total), percent_cell(Hit, Total), cell(~"", ~""), cell(~"", ~"")]), ~"</tfoot>\n", ~"</table>\n", excluded_summary(Coverage_report)]).

-spec document(binary(), list(binary())) -> binary().
document(Title, Body) ->
    erlang:list_to_binary([~"<!DOCTYPE html>\n", ~"<html lang=\"en\">\n", ~"<head>\n", ~"<meta charset=\"utf-8\">\n", ~"<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n", ~"<title>", dream_test@coverage@format:escape_markup(Title), ~"</title>\n", ~"<style>\n", gleam@string:join([~":root { color-scheme: light dark; --text: #1f2328; --background: #ffffff; --border: #d0d7de; --muted: #59636e; --hit: #dafbe1; --missed: #ffebe9; --ignored: #eaeef2; --complete: #1a7f37; --partial: #9a6700; --low: #cf222e; }", ~"@media (prefers-color-scheme: dark) { :root { --text: #e6edf3; --background: #0d1117; --border: #30363d; --muted: #9198a1; --hit: #12261e; --missed: #301418; --ignored: #1c2128; --complete: #3fb950; --partial: #d29922; --low: #f85149; } }", ~"body { margin: 16px; font-family: system-ui, sans-serif; color: var(--text); background: var(--background); }", ~"a { color: inherit; }", ~"table { border-collapse: collapse; }", ~"th, td { padding: 2px 8px; border-bottom: 1px solid var(--border); text-align: left; vertical-align: top; }", ~".number { text-align: right; }", ~".complete { color: var(--complete); }", ~".partial { color: var(--partial); }", ~".low { color: var(--low); }", ~".source td { border-bottom: 0; font-family: ui-monospace, monospace; white-space: pre; }", ~".source td.number { color: var(--muted); }", ~"tr.hit { background: var(--hit); }", ~"tr.missed { background: var(--missed); }", ~"tr.ignored { background: var(--ignored); }"], ~"\n"), ~"\n</style>\n", ~"</head>\n", ~"<body>\n", erlang:list_to_binary(Body), ~"</body>\n", ~"</html>\n"]).

-spec index(dream_test@coverage@report:coverage_report()) -> binary().
-doc(~" Render the index page of a coverage report.

 ## Parameters

 - `report`: the report to render

 ## Returns

 A complete HTML document. Each file name links to `page_path` of that
 file, relative to the index.

 ## Example

 ### Render the index page <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/index.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/html
 import dream_test/coverage/report.{LineCoverage}

 pub fn index_page() -> String {
   report.new([
     report.file(\"src/a.gleam\", [LineCoverage(line: 1, calls: 1)]),
   ])
   |> html.index()
   // -> \"<!DOCTYPE html>\\n<html lang=\\\"en\\\">\\n...\"
 }
 ```").
index(Coverage_report) ->
    document(~"Coverage", [~"<h1>Coverage</h1>\n", summary_table(Coverage_report, page_links)]).

-spec ignored_title(gleam@option:option(binary())) -> binary().
ignored_title(Reason) ->
    case Reason of
        {some, Text} ->
            <<"ignored: "/utf8, (dream_test@coverage@format:escape_markup(Text))/binary>>;

        none ->
            ~"ignored"
    end.

-spec line_state(source_page(), integer()) -> {binary(), binary()}.
-doc(~" The row attributes and the hit count text of one line.").
line_state(Page, Line_number) ->
    case {gleam_stdlib:map_get(erlang:element(2, Page), Line_number), gleam_stdlib:map_get(erlang:element(3, Page), Line_number)} of
        {{ok, 0}, _} ->
            {~" class=\"missed\"", ~"0"};

        {{ok, Calls}, _} ->
            {~" class=\"hit\"", erlang:integer_to_binary(Calls)};

        {{error, nil}, {ok, Reason}} ->
            {<<<<" class=\"ignored\" title=\""/utf8, (ignored_title(Reason))/binary>>/binary, "\""/utf8>>, ~"ignored"};

        {{error, nil}, {error, nil}} ->
            {~" class=\"not-executable\"", ~""}
    end.

-spec source_row(source_page(), integer(), binary()) -> binary().
source_row(Page, Line_number, Text) ->
    {Attributes, Count} = line_state(Page, Line_number),
    <<<<<<<<<<<<<<<<"<tr"/utf8, Attributes/binary>>/binary, "><td class=\"number\">"/utf8>>/binary, (erlang:integer_to_binary(Line_number))/binary>>/binary, "</td><td class=\"number\">"/utf8>>/binary, Count/binary>>/binary, "</td><td>"/utf8>>/binary, (dream_test@coverage@format:escape_markup(Text))/binary>>/binary, "</td></tr>\n"/utf8>>.

-spec source_rows(source_page(), list(binary()), integer(), integer(), list(binary())) -> binary().
source_rows(Page, Lines, Line_number, Line_count, Rows_reversed) ->
    case {Line_number > Line_count, Lines} of
        {true, _} ->
            erlang:list_to_binary(lists:reverse(Rows_reversed));

        {false, [Text | Rest]} ->
            source_rows(Page, Rest, Line_number + 1, Line_count, [source_row(Page, Line_number, Text) | Rows_reversed]);

        {false, []} ->
            source_rows(Page, [], Line_number + 1, Line_count, [source_row(Page, Line_number, ~"") | Rows_reversed])
    end.

-spec ignored_summary(list(dream_test@coverage@report:ignored_range())) -> binary().
ignored_summary(Ranges) ->
    case Ranges of
        [] ->
            ~"";

        _ ->
            <<<<"<p>Ignored: "/utf8, (dream_test@coverage@format:escape_markup(gleam@string:join(gleam@list:map(Ranges, fun dream_test@coverage@format:ignored_range/1), ~", ")))/binary>>/binary, "</p>\n"/utf8>>
    end.

-spec max_line(integer(), dream_test@coverage@report:line_coverage()) -> integer().
max_line(Line_count, Line) ->
    gleam@int:max(Line_count, erlang:element(2, Line)).

-spec source_lines(binary()) -> list(binary()).
-doc(~" The lines of the source. A newline at the end does not start a line.").
source_lines(Source) ->
    Lines = gleam@string:split(Source, ~"\n"),
    case gleam_stdlib:string_ends_with(Source, ~"\n") of
        true ->
            gleam@list:take(Lines, erlang:length(Lines) - 1);

        false ->
            Lines
    end.

-spec add_range_lines(gleam@dict:dict(integer(), gleam@option:option(binary())), integer(), integer(), gleam@option:option(binary())) -> gleam@dict:dict(integer(), gleam@option:option(binary())).
add_range_lines(Ignored, Line_number, Last_line, Reason) ->
    case Line_number > Last_line of
        true ->
            Ignored;

        false ->
            add_range_lines(gleam@dict:insert(Ignored, Line_number, Reason), Line_number + 1, Last_line, Reason)
    end.

-spec add_range(gleam@dict:dict(integer(), gleam@option:option(binary())), dream_test@coverage@report:ignored_range()) -> gleam@dict:dict(integer(), gleam@option:option(binary())).
add_range(Ignored, Range) ->
    add_range_lines(Ignored, dream_test@coverage@report:ignored_first_line(Range), dream_test@coverage@report:ignored_last_line(Range), dream_test@coverage@report:ignored_reason(Range)).

-spec line_entry(dream_test@coverage@report:line_coverage()) -> {integer(), integer()}.
line_entry(Line) ->
    {erlang:element(2, Line), erlang:element(3, Line)}.

-spec annotated_source(dream_test@coverage@report:file_coverage(), binary(), binary()) -> binary().
-doc(~" The heading, the counts, the ignored ranges and the source rows of one
 file. `heading` is the tag of the heading, for example `h1`.").
annotated_source(File, Source, Heading) ->
    Source_path = dream_test@coverage@report:source_path(File),
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    Page = {source_page, maps:from_list(gleam@list:map(dream_test@coverage@report:lines(File), fun line_entry/1)), gleam@list:fold(dream_test@coverage@report:ignored_ranges(File), maps:new(), fun add_range/2)},
    Source_lines = source_lines(Source),
    Line_count = gleam@list:fold(dream_test@coverage@report:lines(File), erlang:length(Source_lines), fun max_line/2),
    erlang:list_to_binary([<<<<"<"/utf8, Heading/binary>>/binary, ">"/utf8>>, dream_test@coverage@format:escape_markup(Source_path), <<<<"</"/utf8, Heading/binary>>/binary, ">\n"/utf8>>, ~"<p>Lines: ", dream_test@coverage@format:line_counts(Hit, Total), ~". Cover: <span class=\"", percent_class(Hit, Total), ~"\">", dream_test@coverage@format:percent(Hit, Total), ~"</span>.</p>\n", ignored_summary(dream_test@coverage@report:ignored_ranges(File)), ~"<table class=\"source\">\n", ~"<thead><tr><th class=\"number\">Line</th><th class=\"number\">Hits</th><th>Source</th></tr></thead>\n", ~"<tbody>\n", source_rows(Page, Source_lines, 1, Line_count, []), ~"</tbody>\n", ~"</table>\n"]).

-spec file_section(dream_test@coverage@report:file_coverage(), gleam@dict:dict(binary(), binary())) -> binary().
file_section(File, Sources) ->
    Source_path = dream_test@coverage@report:source_path(File),
    Source = gleam@result:unwrap(gleam_stdlib:map_get(Sources, Source_path), ~""),
    <<<<<<<<"<section id=\""/utf8, (section_id(Source_path))/binary>>/binary, "\">\n"/utf8>>/binary, (annotated_source(File, Source, ~"h2"))/binary>>/binary, "</section>\n"/utf8>>.

-spec file_sections(list(dream_test@coverage@report:file_coverage()), gleam@dict:dict(binary(), binary()), list(binary())) -> binary().
file_sections(Files, Sources, Sections_reversed) ->
    case Files of
        [] ->
            erlang:list_to_binary(lists:reverse(Sections_reversed));

        [File | Rest] ->
            file_sections(Rest, Sources, [file_section(File, Sources) | Sections_reversed])
    end.

-spec combined(dream_test@coverage@report:coverage_report(), gleam@dict:dict(binary(), binary())) -> binary().
-doc(~" Render the combined page of a coverage report: the table of the index,
 then the annotated source of every file, on one page.

 ## Parameters

 - `report`: the report to render
 - `sources`: the text of each source file, by its source path from
   `report.source_path`. A file that is not in `sources` is shown with
   no source text, so each line has only its number and hit count.

 ## Returns

 A complete HTML document. Each file name in the table links to the
 section of that file on the same page. The module docs list how the
 section ids are made.

 ## Example

 ### Render one page with all files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/combined.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/html
 import dream_test/coverage/report.{LineCoverage}
 import gleam/dict

 pub fn combined_page() -> String {
   let coverage_report =
     report.new([
       report.file(\"src/a.gleam\", [LineCoverage(line: 1, calls: 1)]),
     ])
   html.combined(
     report: coverage_report,
     sources: dict.from_list([#(\"src/a.gleam\", \"pub fn a() { 1 }\\n\")]),
   )
   // -> \"<!DOCTYPE html>\\n<html lang=\\\"en\\\">\\n...\"
 }
 ```").
combined(Coverage_report, Sources) ->
    document(~"Coverage", [~"<h1>Coverage</h1>\n", summary_table(Coverage_report, section_links), file_sections(dream_test@coverage@report:files(Coverage_report), Sources, [])]).

-spec index_link(binary()) -> binary().
index_link(Source_path) ->
    Depth = erlang:length(gleam@string:split(page_path(Source_path), ~"/")) - 1,
    <<(gleam@string:repeat(~"../", Depth))/binary, "index.html"/utf8>>.

-spec source_page(dream_test@coverage@report:file_coverage(), binary()) -> binary().
-doc(~" Render the page of one source file.

 ## Parameters

 - `file`: the coverage of the file, from `report.files`
 - `source`: the text of the source file

 ## Returns

 A complete HTML document with a link back to the index, the counts of
 the file, its ignored ranges, and a row per source line. When the
 coverage names a line after the last line of `source`, that line is
 shown with no text.

 ## Example

 ### Render the page of one file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html/source_page.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/html
 import dream_test/coverage/report.{LineCoverage}

 pub fn source_page_of_file() -> String {
   report.file(\"src/a.gleam\", [LineCoverage(line: 1, calls: 2)])
   |> html.source_page(source: \"pub fn a() { 1 }\\n\")
   // -> \"<!DOCTYPE html>\\n<html lang=\\\"en\\\">\\n...\"
 }
 ```").
source_page(File, Source) ->
    Source_path = dream_test@coverage@report:source_path(File),
    document(<<Source_path/binary, " - Coverage"/utf8>>, [~"<p><a href=\"", index_link(Source_path), ~"\">All files</a></p>\n", annotated_source(File, Source, ~"h1")]).

