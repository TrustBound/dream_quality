-module(dream_test@coverage@cobertura).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([render/2]).
-moduledoc(~" Coverage as Cobertura XML.

 GitLab, Jenkins and Azure DevOps read Cobertura XML to show coverage in
 merge requests and build pages. `coverage.cobertura_path` writes this
 XML to a file when coverage finishes. Call `render` yourself to get the
 text without a file.

 ### Write the Cobertura XML to a file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/cobertura/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_cobertura_xml() -> CoverageConfig {
   coverage.new()
   |> coverage.cobertura_path(\"build/coverage/cobertura.xml\")
 }
 ```

 ## Shape

 The XML follows the `coverage-04.dtd` shape:

 - `<sources>` holds one `<source>.</source>`, the project root.
 - Each `filename` is the source path relative to the project root, for
   example `src/app/cart.gleam`. A CI tool joins it to the source to find
   the file.
 - Each directory is a `<package>`, sorted by directory. Its name is the directory with `/`
   changed to `.`, for example `src.app`.
 - Each source file is a `<class>`. Its name is the file name.
 - Each executable line is a `<line>` with its `hits`.
 - Rates have four decimal places and round down. Branch counts are `0`,
   because coverage measures lines only.

 ## Import Style

 ### Import the Cobertura module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/cobertura/module_import_style.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/cobertura
 import dream_test/coverage/report

 pub fn empty_report_xml() -> String {
   cobertura.render(report: report.new([]), timestamp: 0)
 }
 ```").

-spec ten_thousandths_text(integer()) -> binary().
ten_thousandths_text(Value) ->
    <<<<(erlang:integer_to_binary(Value div 10000))/binary, "."/utf8>>/binary, (gleam@string:pad_start(erlang:integer_to_binary(Value rem 10000), 4, ~"0"))/binary>>.

-spec line_rate(integer(), integer()) -> binary().
-doc(~" `hit / total` with four decimal places, rounded down. No executable
 lines gives `1.0000`, because no line was missed.").
line_rate(Hit, Total) ->
    case Total of
        0 ->
            ~"1.0000";

        _ ->
            ten_thousandths_text(case Total of
                0 ->
                    0;

                _value ->
                    (Hit * 10000) div _value
            end)
    end.

-spec render_line(dream_test@coverage@report:line_coverage()) -> binary().
render_line(Line) ->
    <<<<<<<<"            <line number=\""/utf8, (erlang:integer_to_binary(erlang:element(2, Line)))/binary>>/binary, "\" hits=\""/utf8>>/binary, (erlang:integer_to_binary(erlang:element(3, Line)))/binary>>/binary, "\"/>\n"/utf8>>.

-spec split_path(binary()) -> {list(binary()), list(binary())}.
-doc(~" The directory segments, and a list that holds only the file name.").
split_path(Path) ->
    Segments = gleam@string:split(Path, ~"/"),
    gleam@list:split(Segments, erlang:length(Segments) - 1).

-spec file_name(binary()) -> binary().
-doc(~" The file name of a source path: the part after the last `/`.").
file_name(Path) ->
    erlang:list_to_binary(erlang:element(2, split_path(Path))).

-spec render_class(dream_test@coverage@report:file_coverage()) -> binary().
render_class(File) ->
    Path = dream_test@coverage@report:source_path(File),
    Name = file_name(Path),
    erlang:list_to_binary([~"        <class name=\"", dream_test@coverage@format:escape_markup(Name), ~"\" filename=\"", dream_test@coverage@format:escape_markup(Path), ~"\" line-rate=\"", line_rate(dream_test@coverage@report:hit_line_count(File), dream_test@coverage@report:executable_line_count(File)), ~"\" branch-rate=\"0\" complexity=\"0\">\n", ~"          <methods/>\n", ~"          <lines>\n", erlang:list_to_binary(gleam@list:map(dream_test@coverage@report:lines(File), fun render_line/1)), ~"          </lines>\n", ~"        </class>\n"]).

-spec directory(dream_test@coverage@report:file_coverage()) -> binary().
-doc(~" The directory part of a source path, or `.` for a file at the root.").
directory(File) ->
    case erlang:element(1, split_path(dream_test@coverage@report:source_path(File))) of
        [] ->
            ~".";

        Directory_segments ->
            gleam@string:join(Directory_segments, ~"/")
    end.

-spec render_package(list(dream_test@coverage@report:file_coverage())) -> binary().
-doc(~" The files of one directory, next to each other after
 `compare_by_directory`.").
render_package(Files) ->
    Measured = dream_test@coverage@report:new(Files),
    Hit = dream_test@coverage@report:total_hit_line_count(Measured),
    Total = dream_test@coverage@report:total_executable_line_count(Measured),
    Name = begin
        _pipe = Files,
        _pipe@1 = gleam@list:map(_pipe, fun directory/1),
        _pipe@2 = gleam@list:unique(_pipe@1),
        _pipe@3 = erlang:list_to_binary(_pipe@2),
        gleam@string:replace(_pipe@3, ~"/", ~".")
    end,
    erlang:list_to_binary([~"    <package name=\"", dream_test@coverage@format:escape_markup(Name), ~"\" line-rate=\"", line_rate(Hit, Total), ~"\" branch-rate=\"0\" complexity=\"0\">\n", ~"      <classes>\n", erlang:list_to_binary(gleam@list:map(Files, fun render_class/1)), ~"      </classes>\n", ~"    </package>\n"]).

-spec compare_by_directory(dream_test@coverage@report:file_coverage(), dream_test@coverage@report:file_coverage()) -> gleam@order:order().
-doc(~" Sort by directory, then by path, so each directory is one package.").
compare_by_directory(Left, Right) ->
    _pipe = gleam@string:compare(directory(Left), directory(Right)),
    gleam@order:break_tie(_pipe, gleam@string:compare(dream_test@coverage@report:source_path(Left), dream_test@coverage@report:source_path(Right))).

-spec render(dream_test@coverage@report:coverage_report(), integer()) -> binary().
-doc(~" Render a coverage report as Cobertura XML.

 ## Parameters

 - `report`: the report to render
 - `timestamp`: the `timestamp` attribute, in milliseconds since the Unix
   epoch. `coverage.finish` gives the time it writes the file.

 ## Returns

 The XML document, with a newline at the end.

 ## Example

 ### Render a report as Cobertura XML <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/cobertura/render.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage/cobertura
 import dream_test/coverage/report.{LineCoverage}

 pub fn half_covered_xml() -> String {
   report.new([
     report.file(\"src/a.gleam\", [
       LineCoverage(line: 1, calls: 1),
       LineCoverage(line: 2, calls: 0),
     ]),
   ])
   |> cobertura.render(timestamp: 0)
   // -> <?xml version=\"1.0\" ?>
   //    <!DOCTYPE coverage SYSTEM \"http://cobertura.sourceforge.net/xml/coverage-04.dtd\">
   //    <coverage line-rate=\"0.5000\" branch-rate=\"0\" lines-covered=\"1\" lines-valid=\"2\" branches-covered=\"0\" branches-valid=\"0\" complexity=\"0\" version=\"dream_test\" timestamp=\"0\">
   //      <sources>
   //        <source>.</source>
   //      </sources>
   //      <packages>
   //        <package name=\"src\" line-rate=\"0.5000\" branch-rate=\"0\" complexity=\"0\">
   //          <classes>
   //            <class name=\"a.gleam\" filename=\"src/a.gleam\" line-rate=\"0.5000\" branch-rate=\"0\" complexity=\"0\">
   //              <methods/>
   //              <lines>
   //                <line number=\"1\" hits=\"1\"/>
   //                <line number=\"2\" hits=\"0\"/>
   //              </lines>
   //            </class>
   //          </classes>
   //        </package>
   //      </packages>
   //    </coverage>
 }
 ```").
render(Coverage_report, Timestamp) ->
    Hit = dream_test@coverage@report:total_hit_line_count(Coverage_report),
    Total = dream_test@coverage@report:total_executable_line_count(Coverage_report),
    Packages = begin
        _pipe = Coverage_report,
        _pipe@1 = dream_test@coverage@report:files(_pipe),
        _pipe@2 = gleam@list:sort(_pipe@1, fun compare_by_directory/2),
        _pipe@3 = gleam@list:chunk(_pipe@2, fun directory/1),
        gleam@list:map(_pipe@3, fun render_package/1)
    end,
    erlang:list_to_binary([~"<?xml version=\"1.0\" ?>\n", ~"<!DOCTYPE coverage SYSTEM \"http://cobertura.sourceforge.net/xml/coverage-04.dtd\">\n", ~"<coverage line-rate=\"", line_rate(Hit, Total), ~"\" branch-rate=\"0\" lines-covered=\"", erlang:integer_to_binary(Hit), ~"\" lines-valid=\"", erlang:integer_to_binary(Total), ~"\" branches-covered=\"0\" branches-valid=\"0\" complexity=\"0\" version=\"dream_test\" timestamp=\"", erlang:integer_to_binary(Timestamp), ~"\">\n", ~"  <sources>\n", ~"    <source>.</source>\n", ~"  </sources>\n", ~"  <packages>\n", erlang:list_to_binary(Packages), ~"  </packages>\n", ~"</coverage>\n"]).

