-module(dream_test@coverage).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/0, source_directory/2, lcov_path/2, json_path/2, cobertura_path/2, markdown_path/2, html_path/2, html_file/2, no_lcov/1, show_missing/1, minimum_percent/2, minimum_percent_per_file/2, merge_lcov/2, exclude/2, exclude_with_reason/3, show_excluded/1, require_exclusion_reasons/1, color/1, sort_by_coverage/1, hide_complete/1, shows_missing/1, shows_excluded/1, uses_color/1, sorts_by_coverage/1, hides_complete/1, minimum/1, minimum_per_file/1, lcov_file/1, start/1, finish/1, check_minimum/2, check_minimum_per_file/2, file_below_minimum/4, below_minimum_source_path/1, below_minimum_hit/1, below_minimum_total/1, below_minimum_lines_needed/1]).
-export_type([coverage_config/0, exclude_pattern/0, coverage_session/0, covered_module/0, prepared_run/0, measurement/0, coverage_error/0, file_below_minimum/0, load_cause/0, instrument_cause/0, analysis_cause/0, combined_run/0, html_run/0, output/0, file_marks/0, comment_syntax/0, source_line/0, marker_kind/0, open_block/0, pending_line/0, marker_scan/0, marker_read/0, cursor/0, token/0, token_kind/0, external_scan/0, lcov_record/0, lcov_position/0, path_type/0]).
-moduledoc(~" Line coverage for the code under test.

 Coverage uses the native line counters of the BEAM. When a run starts,
 every module built from your source directory is loaded again with a
 counter on each line. When the run ends, the runner reads how many times
 each line ran, prints a table, and writes an LCOV file that editors and CI
 services can read.

 Native line counters need Erlang/OTP 27 or later with the JIT (the
 default on x86-64 and ARM64). On another runtime, `start` fails with
 `NativeCoverageUnsupported`.

 ## With the dream_test runner

 Coverage is opt-in. Turn it on from your test `main`:

 ### Turn on coverage in the test main <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_with_runner.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/reporters/bdd
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe}

 pub fn main() -> RunReport {
   runner.new([tests()])
   |> runner.results_reporters([bdd.new()])
   |> runner.coverage(
     coverage.new()
     |> coverage.show_missing()
     |> coverage.minimum_percent(80.0),
   )
   |> runner.exit_on_failure()
   |> runner.run()
 }

 fn tests() -> TestSuite {
   describe(\"app\", [])
 }
 ```

 To measure coverage only in some runs (for example in CI), use
 `runner.coverage_from_environment` in place of `runner.coverage`. It turns
 coverage on only when the `DREAM_TEST_COVERAGE` environment variable is
 `1` or `true`:

 ### Run with coverage from the environment <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/scripts/examples.sh#L23\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```sh
 DREAM_TEST_COVERAGE=1 gleam test
 ```

 ## Without the dream_test runner

 `start`, `finish` and `check_minimum` run coverage around any code, for
 example another test runner. Render the result with
 `dream_test/reporters/coverage`, or read it with
 `dream_test/coverage/report`.

 ### Measure coverage around your own test run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_without_runner.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import app/cart
 import dream_test/coverage
 import dream_test/reporters/coverage as coverage_reporter
 import gleam/bool
 import gleam/io

 pub fn measure_and_print_coverage() -> Nil {
   let config = coverage.new()
   let assert Ok(session) = coverage.start(config)
   let tests_passed = run_my_tests()
   let assert Ok(coverage_report) = coverage.finish(session)
   io.println(\"Tests passed: \" <> bool.to_string(tests_passed))
   io.print(coverage_reporter.render(report: coverage_report, config: config))
 }

 fn run_my_tests() -> Bool {
   cart.total([10, 20]) == 30
 }
 ```

 ## What is measured

 Modules built from the `.gleam` and `.erl` files under the source
 directory. The source directory is `src` by default. It can be a folder
 inside `src`, `test` or `dev` (for example `src/app`), because module names
 start at those folders: `src/app/cart.gleam` is module `app@cart`.

 `coverage.exclude` removes files from the run, for example generated
 code. An excluded module gets no line counters and is not in the table,
 the LCOV file or the minimum.

 Only lines that can run are counted. When the compiler proves that code
 can never run, for example a private function that nothing calls, or the
 JavaScript-only body of a function that has an Erlang `@external`, that
 code has no counter and is not in the table.

 The line of a function with an `@external(erlang, ...)` attribute is not
 counted either. Gleam compiles such a function to a wrapper that calls
 the Erlang function, but Gleam code never calls the wrapper: the
 compiler calls the Erlang function directly. Coverage finds these
 functions in two steps, so a line that can run is never left out:

 1. It reads the name and line of each function that the Gleam source
    declares with an `@external(erlang, ...)` attribute.
 2. When it adds the line counters, it takes the function with that name
    and line from the `.beam` file. Only when that function has exactly
    the wrapper shape of Gleam 1.19 does it get no counter: one clause,
    and a body that is one call to another module with the same
    parameters in the same order, all on the function's line.

 A function written on one line whose body only calls an external
 compiles to the same code as a wrapper, but it has no `@external`
 attribute, so its line is counted.

 ## Ignoring lines

 Comment markers leave lines of a source file out of coverage. Put each
 marker on its own line. `gleam format` moves a comment at the end of a
 code line to the next line, so a marker after code is not supported.

 ### Leave lines out with ignore markers <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_ignore_markers.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import gleam/io
 import gleam/string

 pub fn log(message: String) -> Nil {
   // coverage:ignore
   io.println(message)
 }

 // coverage:ignore-start debug helpers
 pub fn dump(value: a) -> a {
   echo value
 }

 // coverage:ignore-end

 // coverage:ignore-function only old callers use this
 /// Converts the old record format.
 @deprecated(\"Use convert instead\")
 pub fn convert_legacy(record: String) -> String {
   string.replace(record, \";\", \",\")
 }
 ```

 - `// coverage:ignore` ignores the next line that holds code. Blank lines
   and comment lines between the marker and the code are skipped. Another
   marker before that line, or the end of the file, is an error.
 - `// coverage:ignore-start` and `// coverage:ignore-end` ignore every
   line from the start marker to the end marker.
 - `// coverage:ignore-function` ignores every line from the marker to the
   last line of the function after it. Blank lines, comments, doc comments
   and attributes such as `@external(...)` or `@deprecated(...)` can be
   between the marker and `fn`. In an `.erl` file, put the marker above the
   first clause; attributes such as `-spec` can be between them, and every
   clause up to the dot that ends the function is ignored.
 - In `.erl` files, write the markers after `%` or `%%`, for example
   `%% coverage:ignore`.
 - Text after a marker is its reason. `coverage.show_excluded` prints it,
   and `coverage.require_exclusion_reasons` makes it required.

 An ignored line is not in the table, the Missing column, the LCOV file or
 the minimum. Line counts on it from `coverage.merge_lcov` are dropped too.
 Markers are read from each measured file, and from each file that a
 merged LCOV file covers.

 An ignore-start marker without an ignore-end marker, an ignore-end marker
 without an ignore-start marker, an ignore-start marker inside an ignored
 block, an ignore-function marker that no complete function follows,
 and an ignore marker that another marker or the end of the file follows
 before a line of code are errors. The error gives the file and the line.

 Markers match exact source lines only on Gleam 1.19 and later. See
 \"Line accuracy\".

 ## Showing what is excluded

 An exclusion is never silent. When a pattern excludes a file or a marker
 ignores a line, a count line follows the total:

 ### The count line <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_excluded.txt#L6\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 Excluded: 1 file, 6 lines in 1 file
 ```

 `coverage.show_excluded` adds an `Excluded` column with the ignored lines
 and their reasons, and a row for each excluded file:

 ### The Excluded column <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_excluded.txt#L2-L6\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 File                        Lines  Cover  Excluded
 src/app/cart.gleam          18/20  90.0%  40-44 (debug only), 71
 src/app/generated/db.gleam  excluded: matches src/app/generated/** (generated code)
 Total                       18/20  90.0%
 Excluded: 1 file, 6 lines in 1 file
 ```

 Give a pattern a reason with `coverage.exclude_with_reason`. Give a
 marker a reason with text after it. `coverage.require_exclusion_reasons`
 fails the run when a pattern or a marker has no reason.

 ## Table options

 - `coverage.color()` prints the table in colour: the `Cover` cell is
   green at `100.0%`, red below the minimum and yellow in between (with no
   valid minimum: yellow from `50.0%`, red below it), and the
   `Missing` column is red. With a valid
   `coverage.minimum_percent_per_file`, the file rows use that minimum,
   and the total row keeps `coverage.minimum_percent`.
 - `coverage.sort_by_coverage()` lists the lowest coverage first.
 - `coverage.hide_complete()` leaves out files where every line ran. The
   total still counts them, and a line says how many were left out:

 ### The table with the complete files hidden <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/outputs/coverage_table_hidden.txt#L2-L5\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```text
 File                Lines  Cover
 src/app/cart.gleam  18/20  90.0%
 Total               58/60  96.6%
 Hidden: 2 files at 100.0%
 ```

 ## Other file formats

 Coverage always writes LCOV unless `coverage.no_lcov()` is set. It can
 also write the same report in other formats when it finishes:

 ### Write the report in every format <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_other_formats.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_every_format() -> CoverageConfig {
   coverage.new()
   |> coverage.json_path(\"build/coverage/coverage.json\")
   |> coverage.cobertura_path(\"build/coverage/cobertura.xml\")
   |> coverage.markdown_path(\"build/coverage/coverage.md\")
   |> coverage.html_path(\"build/coverage/html\")
   |> coverage.html_file(\"build/coverage/all.html\")
 }
 ```

 - JSON: a summary per file, with missing lines, ignored lines and
   excluded files (`dream_test/coverage/json_summary`).
 - Cobertura XML: for GitLab, Jenkins and Azure DevOps
   (`dream_test/coverage/cobertura`).
 - Markdown: a table for `$GITHUB_STEP_SUMMARY` or a pull request comment
   (`dream_test/coverage/markdown`).
 - HTML: an index page and a page per source file that shows each line
   with its hit count (`dream_test/coverage/html`).
 - Combined HTML: the same table and annotated source on one page
   (`dream_test/coverage/html`).

 A file that cannot be written fails coverage with a `Coverage failed`
 message that names the format and the path.

 ## Coverage from other BEAM instances

 Code that runs in another BEAM instance is not measured by the test
 run, for example an application server that integration tests start as
 a separate OS process. That server can measure itself with `start` and
 `finish`, write an LCOV file when it stops, and the test run adds the
 file to its own report with `merge_lcov`.

 In the server, start coverage before it serves requests, and call
 `finish` in its stop path, before the BEAM halts. `finish` writes the
 LCOV file:

 ### Measure a server and write its LCOV file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_server.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import app/cart
 import dream_test/coverage
 import gleam/int
 import gleam/io
 import gleam/list

 pub fn main() -> Nil {
   let config =
     coverage.new()
     |> coverage.lcov_path(\"build/coverage/servers/app.info\")
   let assert Ok(session) = coverage.start(config)
   serve_requests([[10, 20], [5]])
   let assert Ok(_) = coverage.finish(session)
   Nil
 }

 fn serve_requests(requests: List(List(Int))) -> Nil {
   list.each(requests, fn(prices) {
     io.println(\"Cart total: \" <> int.to_string(cart.total(prices)))
   })
 }
 ```

 In the test run, delete the old file before the server starts, stop the
 server before the tests end, and merge the file:

 ### Merge the server LCOV file into the test run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_test_run.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/file
 import dream_test/matchers.{succeed}
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult, type RunReport}
 import dream_test/unit.{after_all, before_all, describe, it}
 import gleam/result

 pub fn app_tests() -> TestSuite {
   describe(\"app\", [
     before_all(fn() {
       file.delete(\"build/coverage/servers/app.info\")
       |> result.map_error(file.error_to_string)
     }),
     before_all(start_server),
     after_all(stop_server_and_wait_for_exit),
     it(\"serves the home page\", get_home_page),
   ])
 }

 pub fn main() -> RunReport {
   runner.new([app_tests()])
   |> runner.coverage(
     coverage.new()
     |> coverage.merge_lcov(\"build/coverage/servers/*.info\"),
   )
   |> runner.run()
 }

 fn start_server() -> Result(Nil, String) {
   // Start the server as a separate OS process here.
   Ok(Nil)
 }

 fn stop_server_and_wait_for_exit() -> Result(Nil, String) {
   // Send the stop request and wait until the server has exited here.
   Ok(Nil)
 }

 fn get_home_page() -> Result(AssertionResult, String) {
   // Request the home page and check the response here.
   Ok(succeed())
 }
 ```

 - Start the server from the project root, the same directory the tests
   run in, so the paths in its LCOV file are the paths in the project.
 - A BEAM that is killed (for example with `SIGKILL`, or with `SIGTERM`
   and no handler) does not run `finish`, so the file is not written.
   Stop the server through its own stop path, for example a stop request
   or the end of its standard input.
 - Delete the old file before the server starts. Then a server that did
   not write its file fails the test run with `NoLcovFilesMatched`, and
   the counts of an earlier run are never merged.
 - Give each server its own file name, and stop each server before the
   test run finishes, because `merge_lcov` reads the files then.

 ## Line accuracy

 Line numbers come from the compiled `.beam` file. Gleam 1.19 and later map
 every line to its Gleam source line. Older Gleam versions map only the first
 line of each function, so lines inside a function can drift.

 Coverage finds the files that an older Gleam version built: their
 `.beam` file was compiled from generated Erlang source, and a 1.19 build
 is not. `report.inexact_line_files` lists them, and the coverage table
 prints a warning that names them.

 ## Limits

 - More than one run can measure in one BEAM instance at the same time,
   but each module can be in only one run. A `start` that includes a
   module of a run that has not finished fails with
   `ModuleAlreadyMeasured`. After `finish`, a module can be measured again,
   and its counts start from zero.
 - A process that is already in a function of a module when `start` runs
   keeps running the version without counters. Its calls to other
   functions in the same module are not counted. A call made with the
   module name (`module.function` in Gleam, `module:function` in Erlang),
   by that process or any other, runs the version with counters.
 - `start` never stops a process. When a process still runs an older
   version of a module, from a code reload before the run, `start` fails
   with `OldCodeInUse`.
 - After `finish`, the modules keep their counters until they are loaded
   again. The counters cost a little time on each line, and nothing reads
   them.

 ## Errors and versions

 `CoverageError` and its cause types get new variants only in major
 versions, so a `case` that handles every variant keeps compiling across
 minor and patch releases.

 ## Available Functions

 | Category     | Functions                                                 |
 |--------------|-----------------------------------------------------------|
 | **Settings** | `new`, `source_directory`, `lcov_path`, `no_lcov`,        |
 |              | `json_path`, `cobertura_path`, `markdown_path`,           |
 |              | `html_path`, `html_file`,                                 |
 |              | `show_missing`, `minimum_percent`,                        |
 |              | `minimum_percent_per_file`, `merge_lcov`,                 |
 |              | `exclude`, `exclude_with_reason`, `show_excluded`,        |
 |              | `require_exclusion_reasons`                               |
 | **Table**    | `color`, `sort_by_coverage`, `hide_complete`              |
 | **Read**     | `shows_missing`, `shows_excluded`, `uses_color`,          |
 |              | `sorts_by_coverage`, `hides_complete`, `lcov_file`,       |
 |              | `minimum`, `minimum_per_file`                             |
 | **Run**      | `start`, `finish`, `check_minimum`,                       |
 |              | `check_minimum_per_file`                                  |

 ## Import Style

 ### Import the coverage module <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/module_import.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn default_settings() -> coverage.CoverageConfig {
   coverage.new()
 }
 ```").

-opaque coverage_config() :: {coverage_config, binary(), gleam@option:option(binary()), boolean(), gleam@option:option(float()), gleam@option:option(float()), list(binary()), list(exclude_pattern()), boolean(), boolean(), boolean(), boolean(), boolean(), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary()), gleam@option:option(binary())}.

-type exclude_pattern() :: {exclude_pattern, binary(), gleam@option:option(binary())}.

-opaque coverage_session() :: {coverage_session, coverage_config(), measurement(), list(covered_module()), list(dream_test@coverage@report:excluded_file()), gleam@dict:dict(binary(), file_marks()), list(binary())}.

-type covered_module() :: {covered_module, binary(), binary()}.

-type prepared_run() :: {prepared_run, coverage_config(), list(covered_module()), list(dream_test@coverage@report:excluded_file()), gleam@dict:dict(binary(), file_marks())}.

-type measurement() :: any().

-type coverage_error() :: {source_directory_not_found, binary()} | {source_directory_outside_source_root, binary()} | {no_source_files, binary()} | {native_coverage_unsupported, binary(), binary()} | {compiler_not_loaded, load_cause(), binary()} | {module_already_measured, binary(), binary()} | {module_not_loaded, binary(), binary(), load_cause(), binary()} | {module_not_instrumented, binary(), binary(), instrument_cause(), binary()} | {module_not_analysed, binary(), binary(), analysis_cause(), binary()} | session_already_finished | {lcov_write_failed, binary(), dream_test@file:file_error()} | {json_write_failed, binary(), dream_test@file:file_error()} | {cobertura_write_failed, binary(), dream_test@file:file_error()} | {markdown_write_failed, binary(), dream_test@file:file_error()} | {html_write_failed, binary(), dream_test@file:file_error()} | {html_source_read_failed, binary(), dream_test@file:file_error()} | {html_delete_failed, binary(), dream_test@file:file_error()} | {html_file_write_failed, binary(), dream_test@file:file_error()} | {html_file_source_read_failed, binary(), dream_test@file:file_error()} | {invalid_minimum_percent, float()} | {invalid_minimum_percent_per_file, float()} | {invalid_environment_value, binary(), binary()} | {below_minimum_percent, integer(), integer(), float(), integer()} | {files_below_minimum_percent, float(), list(file_below_minimum())} | {no_lcov_files_matched, binary()} | {lcov_read_failed, binary(), dream_test@file:file_error()} | {malformed_lcov, binary(), integer(), binary(), binary()} | {lcov_source_not_found, binary(), binary()} | {exclude_matched_nothing, binary(), binary()} | {every_source_file_excluded, binary()} | {source_read_failed, binary(), dream_test@file:file_error()} | {ignore_start_without_end, binary(), integer()} | {ignore_end_without_start, binary(), integer()} | {nested_ignore_start, binary(), integer(), integer()} | {ignore_function_without_function, binary(), integer()} | {ignore_line_without_code, binary(), integer()} | {exclude_without_reason, binary()} | {ignore_marker_without_reason, binary(), integer(), binary()}.

-opaque file_below_minimum() :: {file_below_minimum, binary(), integer(), integer(), integer()}.

-type load_cause() :: module_not_built | on_load_failed | bad_beam_file | embedded_mode.

-type instrument_cause() :: no_debug_info | encrypted_debug_info | debug_info_unreadable | already_instrumented | recompile_failed | old_code_in_use | instrumented_load_failed.

-type analysis_cause() :: not_instrumented.

-type combined_run() :: {combined_run, binary(), dream_test@coverage@report:coverage_report()}.

-type html_run() :: {html_run, binary(), dream_test@coverage@report:coverage_report()}.

-type output() :: lcov_output | json_output | cobertura_output | markdown_output.

-type file_marks() :: {file_marks, gleam@dict:dict(integer(), binary()), list({binary(), integer()})}.

-type comment_syntax() :: gleam_comments | erlang_comments.

-type source_line() :: {marker, marker_kind(), binary(), binary()} | code_line | other_line.

-type marker_kind() :: ignore_line | ignore_start | ignore_end | ignore_function.

-type open_block() :: {open_block, integer(), binary()}.

-type pending_line() :: {pending_line, integer(), binary()}.

-type marker_scan() :: {marker_scan, binary(), comment_syntax(), integer(), gleam@dict:dict(integer(), binary()), gleam@option:option(open_block()), gleam@option:option(pending_line()), boolean()}.

-type marker_read() :: {marker_read, binary(), boolean()}.

-type cursor() :: {cursor, binary(), integer()}.

-type token() :: {token, token_kind(), integer()}.

-type token_kind() :: {word, binary()} | {symbol, binary()} | end_of_text.

-type external_scan() :: {external_scan, cursor(), boolean(), list({binary(), integer()})}.

-type lcov_record() :: {lcov_record, binary(), list({integer(), integer()}), lcov_position(), binary()}.

-type lcov_position() :: {lcov_position, binary(), integer()}.

-type path_type() :: absolute | relative | volumerelative.

-spec new() -> coverage_config().
-doc(~" Create the default coverage settings.

 - Source directory: `src`
 - LCOV file: `build/coverage/lcov.info`
 - JSON, Cobertura, Markdown and HTML files: not written
 - Missing lines: not shown
 - Excluded files and ignored lines: not listed, only counted
 - Exclusion reasons: not required
 - Minimum: none

 ## Example

 ### Run the tests with default coverage <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type RunReport}
 import dream_test/unit.{describe}

 pub fn run_tests_with_default_coverage() -> RunReport {
   runner.new([tests()])
   |> runner.coverage(coverage.new())
   |> runner.run()
 }

 fn tests() -> TestSuite {
   describe(\"app\", [])
 }
 ```").
new() ->
    {coverage_config, ~"src", {some, ~"build/coverage/lcov.info"}, false, none, none, [], [], false, false, false, false, false, none, none, none, none, none}.

-spec source_directory(coverage_config(), binary()) -> coverage_config().
-doc(~" Measure the modules built from a different source directory.

 The path is relative to the directory that `gleam test` runs in. It must
 be `src`, `test` or `dev`, or a folder inside one of them, for example
 `src/app`.

 ## Parameters

 - `config`: the settings to change
 - `path`: the directory to measure

 ## Returns

 The updated settings.

 ## Example

 ### Measure a folder inside src <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/source_directory.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn measure_the_app_folder() -> CoverageConfig {
   coverage.new()
   |> coverage.source_directory(\"src/app\")
 }
 ```").
source_directory(Config, Path) ->
    {coverage_config, Path, erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec lcov_path(coverage_config(), binary()) -> coverage_config().
-doc(~" Write the LCOV file to a different path.

 Parent directories are created when needed.

 ## Parameters

 - `config`: the settings to change
 - `path`: the LCOV file to write

 ## Returns

 The updated settings.

 ## Example

 ### Write the LCOV file to another path <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/lcov_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_lcov_to_unit_file() -> CoverageConfig {
   coverage.new()
   |> coverage.lcov_path(\"build/coverage/unit.lcov\")
 }
 ```").
lcov_path(Config, Path) ->
    {coverage_config, erlang:element(2, Config), {some, Path}, erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec json_path(coverage_config(), binary()) -> coverage_config().
-doc(~" Write a JSON summary to this path when coverage finishes.

 See `dream_test/coverage/json_summary` for the schema. The file holds the same files and lines as the LCOV
 file: excluded files and ignored lines are left out of the counts.
 Parent directories are created when needed. Off by default.

 ## Parameters

 - `config`: the settings to change
 - `path`: the file to write

 ## Returns

 The updated settings.

 ## Example

 ### Write a JSON summary <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/json_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_json_summary() -> CoverageConfig {
   coverage.new()
   |> coverage.json_path(\"build/coverage/coverage.json\")
 }
 ```").
json_path(Config, Path) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), {some, Path}, erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec cobertura_path(coverage_config(), binary()) -> coverage_config().
-doc(~" Write Cobertura XML to this path when coverage finishes.

 GitLab, Jenkins and Azure DevOps read this format. See
 `dream_test/coverage/cobertura` for the shape. The file holds the same files and lines as the LCOV
 file: excluded files and ignored lines are left out of the counts.
 Parent directories are created when needed. Off by default.

 ## Parameters

 - `config`: the settings to change
 - `path`: the file to write

 ## Returns

 The updated settings.

 ## Example

 ### Write Cobertura XML <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/cobertura_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_cobertura_xml() -> CoverageConfig {
   coverage.new()
   |> coverage.cobertura_path(\"build/coverage/cobertura.xml\")
 }
 ```").
cobertura_path(Config, Path) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), {some, Path}, erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec markdown_path(coverage_config(), binary()) -> coverage_config().
-doc(~" Write a Markdown table to this path when coverage finishes.

 On GitHub Actions, give the path in `$GITHUB_STEP_SUMMARY` to show
 the table on the run page. See `dream_test/coverage/markdown`. The file holds the same files and lines as the LCOV
 file: excluded files and ignored lines are left out of the counts.
 Parent directories are created when needed. Off by default.

 ## Parameters

 - `config`: the settings to change
 - `path`: the file to write

 ## Returns

 The updated settings.

 ## Example

 ### Write a Markdown table <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/markdown_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_markdown_table() -> CoverageConfig {
   coverage.new()
   |> coverage.markdown_path(\"build/coverage/coverage.md\")
 }
 ```").
markdown_path(Config, Path) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), {some, Path}, erlang:element(17, Config), erlang:element(18, Config)}.

-spec html_path(coverage_config(), binary()) -> coverage_config().
-doc(~" Write an HTML report to this directory when coverage finishes.

 The directory gets an `index.html` with a row per file, and a page per
 source file that shows each line with its hit count. Open `index.html`
 in a browser. See `dream_test/coverage/html` for the pages and their
 paths. The pages hold the same files and lines as the LCOV file:
 excluded files and ignored lines are left out of the counts. Folders are
 created when needed. Off by default.

 Before it writes the pages, coverage deletes the folder
 `<directory>/files` and everything in it, so a page of a source file that
 was removed or renamed does not stay. Coverage deletes only that one
 folder. It does not delete the directory itself or other files in it, so
 keep your own files out of `<directory>/files`. If the folder cannot be
 deleted, coverage fails with `HtmlDeleteFailed`.

 ## Parameters

 - `config`: the settings to change
 - `directory`: the directory to write the pages to

 ## Returns

 The updated settings.

 ## Example

 ### Write HTML pages to a directory <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_html_pages() -> CoverageConfig {
   coverage.new()
   |> coverage.html_path(\"build/coverage/html\")
 }
 ```").
html_path(Config, Directory) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), {some, Directory}, erlang:element(18, Config)}.

-spec html_file(coverage_config(), binary()) -> coverage_config().
-doc(~" Write the HTML report as one combined page to this file when coverage
 finishes.

 The page has the table of `coverage.html_path`'s `index.html`, then the
 annotated source of every file, in the order of the table. Each file
 name in the table links to the source of that file on the same page.
 The page is self-contained, so you can attach it to a CI run or send it
 as one file. See `dream_test/coverage/html` for the page. Folders are
 created when needed, and a file from an earlier run is written over. Off
 by default.

 `coverage.html_path` and `coverage.html_file` can both be on. Coverage
 writes the HTML directory first, then this file.

 ## Parameters

 - `config`: the settings to change
 - `path`: the file to write the page to

 ## Returns

 The updated settings.

 ## Example

 ### Write one combined HTML page <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/html_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn write_one_html_page() -> CoverageConfig {
   coverage.new()
   |> coverage.html_file(\"build/coverage/all.html\")
 }
 ```").
html_file(Config, Path) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), {some, Path}}.

-spec no_lcov(coverage_config()) -> coverage_config().
-doc(~" Do not write an LCOV file. The table is still printed.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### Turn off the LCOV file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/no_lcov.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn skip_the_lcov_file() -> CoverageConfig {
   coverage.new()
   |> coverage.no_lcov()
 }
 ```").
no_lcov(Config) ->
    {coverage_config, erlang:element(2, Config), none, erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec show_missing(coverage_config()) -> coverage_config().
-doc(~" Add a `Missing` column to the table that lists the lines that did not run.

 Consecutive line numbers are merged into ranges (`258-260`). Long lists
 wrap onto more lines in the same column. Off by default.

 The LCOV file always holds every line with its count, so this setting does
 not change it.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### List the lines that did not run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/show_missing.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn list_missing_lines() -> CoverageConfig {
   coverage.new()
   |> coverage.show_missing()
 }
 ```").
show_missing(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), true, erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec minimum_percent(coverage_config(), float()) -> coverage_config().
-doc(~" Fail the run when total coverage is below a percent.

 The value must be from `0.0` to `100.0` and is rounded to one decimal
 place. Coverage passes when it is equal to the minimum or above it. The
 check is exact: 1999 of 2500 lines (79.96%) fails a minimum of `80.0`.

 With the runner, a failure prints a `Coverage failed` block after the
 table, and `runner.exit_on_failure` then exits with status 1.

 ## Parameters

 - `config`: the settings to change
 - `percent`: the minimum total coverage, from `0.0` to `100.0`

 ## Returns

 The updated settings. An out-of-range value is reported by
 `coverage.start` and `coverage.check_minimum` as `InvalidMinimumPercent`.

 ## Example

 ### Require 80 percent total coverage <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/minimum_percent.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn require_eighty_percent() -> CoverageConfig {
   coverage.new()
   |> coverage.minimum_percent(80.0)
 }
 ```").
minimum_percent(Config, Percent) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), {some, Percent}, erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec minimum_percent_per_file(coverage_config(), float()) -> coverage_config().
-doc(~" Fail the run when any measured file is below a percent.

 Use it when one file with few tests must not hide behind a high total.
 Every measured file must reach the minimum. Files that `coverage.exclude`
 left out and files with no executable lines pass. Lines that markers
 ignore do not count.

 The value must be from `0.0` to `100.0` and is rounded to one decimal
 place. The check is exact and the same as `coverage.minimum_percent`: a
 file passes when it is equal to the minimum or above it. It works with
 `coverage.minimum_percent` or without it.

 With the runner, a failure prints a `Coverage failed` block after the
 table that lists every file below the minimum, and
 `runner.exit_on_failure` then exits with status 1. When the total is
 below `coverage.minimum_percent` too, a separate block reports the total
 first.

 ## Parameters

 - `config`: the settings to change
 - `percent`: the minimum coverage of each file, from `0.0` to `100.0`

 ## Returns

 The updated settings. An out-of-range value is reported by
 `coverage.start` and `coverage.check_minimum_per_file` as
 `InvalidMinimumPercentPerFile`.

 ## Example

 ### Require a minimum for each file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/minimum_percent_per_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn require_seventy_percent_in_each_file() -> CoverageConfig {
   coverage.new()
   |> coverage.minimum_percent(90.0)
   |> coverage.minimum_percent_per_file(70.0)
 }
 ```").
minimum_percent_per_file(Config, Percent) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), {some, Percent}, erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec merge_lcov(coverage_config(), binary()) -> coverage_config().
-doc(~" Add the coverage in other LCOV files to this run's report.

 Use it when code runs in other BEAM instances, for example servers that
 integration tests start, or helper nodes. Each of those writes an LCOV
 file (with `coverage.finish`, or any tool that writes LCOV). When this run
 finishes, every file that matches `pattern` is read and its line counts
 are added, per file and line, to this run's counts. The table, the LCOV
 output and `coverage.minimum_percent` then use the combined totals. The
 module docs show how a server writes its file, in \"Coverage from other
 BEAM instances\".

 Call it more than once to merge more than one pattern. Each pattern must
 match at least one file, so a run that silently produced no coverage is
 reported instead of hidden. Paths in the LCOV files (`SF:` lines) are read
 from the directory the tests run in, and each must be a file in the
 project. An absolute `SF:` path is an error. `.` parts and empty parts
 are removed, as they are from measured and excluded paths, so
 `./src//app.gleam` and `src/app.gleam` are one file, and
 `coverage.exclude` matches both.

 ## Parameters

 - `config`: the settings to change
 - `pattern`: a wildcard pattern for the LCOV files, for example
   `build/coverage/parts/*.info`

 ## Returns

 The updated settings.

 ## Example

 ### Merge the LCOV files of servers <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/merge_lcov.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn merge_server_coverage() -> CoverageConfig {
   coverage.new()
   |> coverage.merge_lcov(\"build/coverage/servers/*.info\")
 }
 ```").
merge_lcov(Config, Pattern) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), lists:append(erlang:element(7, Config), [Pattern]), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec add_exclude_pattern(coverage_config(), exclude_pattern()) -> coverage_config().
add_exclude_pattern(Config, Exclude_pattern) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), lists:append(erlang:element(8, Config), [Exclude_pattern]), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec exclude(coverage_config(), binary()) -> coverage_config().
-doc(~" Leave the source files that match a pattern out of coverage.

 Use it for code that tests do not need to cover, for example generated
 code. An excluded module gets no line counters, and it is not in the table,
 the LCOV file or `coverage.minimum_percent`. Line counts for it from
 `coverage.merge_lcov` are dropped too.

 Patterns are wildcards relative to the directory the tests run in, the
 same as `coverage.merge_lcov`. They are matched against the paths of the
 `.gleam` and `.erl` files in the source directory, for example
 `src/app/cart.gleam`. `*` matches inside one folder, and `**` matches any
 number of folders.

 To say why the files are left out, use `coverage.exclude_with_reason`.

 Call it more than once to exclude more than one pattern. Each pattern must
 match at least one source file, and at least one source file must be left
 to measure. Otherwise `coverage.start` returns an error, so a pattern with
 a typo, or one left behind after the files moved, is reported instead of
 hidden.

 ## Parameters

 - `config`: the settings to change
 - `pattern`: a wildcard pattern for the source files, for example
   `src/app/generated/**` or `src/**/*_ffi.erl`

 ## Returns

 The updated settings.

 ## Example

 ### Exclude generated and FFI files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/exclude.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn exclude_generated_and_ffi_files() -> CoverageConfig {
   coverage.new()
   |> coverage.exclude(\"src/app/generated/**\")
   |> coverage.exclude(\"src/**/*_ffi.erl\")
 }
 ```").
exclude(Config, Pattern) ->
    add_exclude_pattern(Config, {exclude_pattern, Pattern, none}).

-spec non_empty_text(binary()) -> gleam@option:option(binary()).
-doc(~" The trimmed text, or `None` when nothing is left.").
non_empty_text(Text) ->
    case gleam@string:trim(Text) of
        ~"" ->
            none;

        Trimmed ->
            {some, Trimmed}
    end.

-spec exclude_with_reason(coverage_config(), binary(), binary()) -> coverage_config().
-doc(~" Leave the source files that match a pattern out of coverage, and say why.

 The same as `coverage.exclude`, with a reason. `coverage.show_excluded`
 prints the reason next to each excluded file, and
 `dream_test/coverage/report.excluded_files` gives it to your own reporter.
 With `coverage.require_exclusion_reasons`, every pattern must come from
 this function.

 ## Parameters

 - `config`: the settings to change
 - `pattern`: a wildcard pattern for the source files, the same as for
   `coverage.exclude`
 - `reason`: why the files are left out, for example `\"generated code\"`.
   Spaces at the start and the end are removed. A reason that is empty
   after that counts as no reason.

 ## Returns

 The updated settings.

 ## Example

 ### Exclude generated code with a reason <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/exclude_with_reason.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn exclude_generated_code_with_reason() -> CoverageConfig {
   coverage.new()
   |> coverage.exclude_with_reason(
     pattern: \"src/app/generated/**\",
     reason: \"generated from the database schema\",
   )
 }
 ```").
exclude_with_reason(Config, Pattern, Reason) ->
    add_exclude_pattern(Config, {exclude_pattern, Pattern, non_empty_text(Reason)}).

-spec show_excluded(coverage_config()) -> coverage_config().
-doc(~" List what coverage left out, and why, in the table.

 Adds an `Excluded` column with the lines that ignore markers left out of
 each file, as ranges with the text after the marker in brackets, for
 example `40-44 (debug only), 71`. Adds a row for each file that an exclude
 pattern left out, for example
 `src/app/generated/db.gleam  excluded: matches src/app/generated/**`.
 Off by default.

 The `Excluded:` count line under the total is printed whether this is on
 or off, so an exclusion is never silent.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### List what coverage left out <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/show_excluded.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn list_excluded_files_and_lines() -> CoverageConfig {
   coverage.new()
   |> coverage.show_excluded()
 }
 ```").
show_excluded(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), true, erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec require_exclusion_reasons(coverage_config()) -> coverage_config().
-doc(~" Fail the run when an exclusion does not say why.

 When this is on:

 - every pattern must come from `coverage.exclude_with_reason`. A pattern
   from `coverage.exclude` makes `coverage.start` return
   `ExcludeWithoutReason`.
 - every `coverage:ignore`, `coverage:ignore-start` and
   `coverage:ignore-function` marker must have text after it, for example
   `// coverage:ignore-start debug only`. A marker without text gives
   `IgnoreMarkerWithoutReason` with the file and the line. A
   `coverage:ignore-end` marker needs no text, because the start marker
   holds the reason.

 Markers of measured files are checked by `coverage.start`. Markers of
 files that only `coverage.merge_lcov` covers are checked by
 `coverage.finish`. Off by default.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### Require a reason for each exclusion <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/require_exclusion_reasons.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn require_a_reason_for_each_exclusion() -> CoverageConfig {
   coverage.new()
   |> coverage.exclude_with_reason(
     pattern: \"src/app/generated/**\",
     reason: \"generated code\",
   )
   |> coverage.require_exclusion_reasons()
 }
 ```").
require_exclusion_reasons(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), true, erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec color(coverage_config()) -> coverage_config().
-doc(~" Print the coverage table in colour.

 The `Cover` cell of each row is green at `100.0%`, red below
 `coverage.minimum_percent`, and yellow in between. With no minimum, or an
 invalid one, a fixed rule applies: yellow from `50.0%`, red below
 `50.0%`. A `-` cell (no executable lines) stays plain. The
 `Missing` column is red. Off by default, like `bdd.color()`, so output
 that goes to a file or a CI log has no escape codes.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### Print the table in colour <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/color.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn print_missing_lines_in_colour() -> CoverageConfig {
   coverage.new()
   |> coverage.show_missing()
   |> coverage.color()
 }
 ```").
color(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), true, erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec sort_by_coverage(coverage_config()) -> coverage_config().
-doc(~" List the files with the lowest coverage first.

 Files are sorted by the share of their lines that ran, lowest first.
 Files with the same share are sorted by path. A file with no executable
 lines counts as fully covered. Rows for excluded files stay after the
 measured files. Off by default: files keep the order of the report, which
 is by path for a report from `coverage.finish`.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### List the lowest coverage first <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/sort_by_coverage.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn list_lowest_coverage_first() -> CoverageConfig {
   coverage.new()
   |> coverage.sort_by_coverage()
 }
 ```").
sort_by_coverage(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), true, erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec hide_complete(coverage_config()) -> coverage_config().
-doc(~" Leave out the rows of files where every line ran.

 A file is left out only when it has executable lines and all of them
 ran, so it would show `100.0%`. The total, the minimum and the LCOV file
 still count it. A line after the total says how many files were left
 out, for example `Hidden: 12 files at 100.0%`, so the table never hides
 them silently. Off by default.

 ## Parameters

 - `config`: the settings to change

 ## Returns

 The updated settings.

 ## Example

 ### Hide fully covered files <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/hide_complete.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageConfig}

 pub fn hide_fully_covered_files() -> CoverageConfig {
   coverage.new()
   |> coverage.hide_complete()
 }
 ```").
hide_complete(Config) ->
    {coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), erlang:element(8, Config), erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), true, erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}.

-spec shows_missing(coverage_config()) -> boolean().
-doc(~" Whether `coverage.show_missing` is on.

 Reporters read this to decide whether to list the lines that did not run.

 ## Example

 ### Read the show_missing setting <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/shows_missing.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn show_missing_is_on() -> Bool {
   coverage.new()
   |> coverage.show_missing()
   |> coverage.shows_missing()
   // -> True
 }
 ```").
shows_missing(Config) ->
    erlang:element(4, Config).

-spec shows_excluded(coverage_config()) -> boolean().
-doc(~" Whether `coverage.show_excluded` is on.

 Reporters read this to decide whether to list what coverage left out.

 ## Example

 ### Read the show_excluded setting <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/shows_excluded.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn show_excluded_is_on() -> Bool {
   coverage.new()
   |> coverage.show_excluded()
   |> coverage.shows_excluded()
   // -> True
 }
 ```").
shows_excluded(Config) ->
    erlang:element(9, Config).

-spec uses_color(coverage_config()) -> boolean().
-doc(~" Whether `coverage.color` is on.

 Reporters read this to decide whether to print ANSI colour codes.

 ## Example

 ### Read the color setting <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/uses_color.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn color_is_on() -> Bool {
   coverage.new()
   |> coverage.color()
   |> coverage.uses_color()
   // -> True
 }
 ```").
uses_color(Config) ->
    erlang:element(11, Config).

-spec sorts_by_coverage(coverage_config()) -> boolean().
-doc(~" Whether `coverage.sort_by_coverage` is on.

 Reporters read this to decide whether to list the lowest coverage first.

 ## Example

 ### Read the sort_by_coverage setting <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/sorts_by_coverage.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn sort_by_coverage_is_on() -> Bool {
   coverage.new()
   |> coverage.sort_by_coverage()
   |> coverage.sorts_by_coverage()
   // -> True
 }
 ```").
sorts_by_coverage(Config) ->
    erlang:element(12, Config).

-spec hides_complete(coverage_config()) -> boolean().
-doc(~" Whether `coverage.hide_complete` is on.

 Reporters read this to decide whether to leave out files where every
 line ran.

 ## Example

 ### Read the hide_complete setting <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/hides_complete.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn hide_complete_is_on() -> Bool {
   coverage.new()
   |> coverage.hide_complete()
   |> coverage.hides_complete()
   // -> True
 }
 ```").
hides_complete(Config) ->
    erlang:element(13, Config).

-spec minimum(coverage_config()) -> gleam@option:option(float()).
-doc(~" The minimum from `coverage.minimum_percent`, if any.

 The value is returned as given, even when it is not from 0.0 to 100.0.
 `coverage.check_minimum` reports an invalid value.

 ## Parameters

 - `config`: the settings to read

 ## Returns

 `Some(percent)` when a minimum is set, otherwise `None`.

 ## Example

 ### Read the total minimum <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/minimum.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import gleam/option.{type Option}

 pub fn minimum_is_eighty() -> Option(Float) {
   coverage.new()
   |> coverage.minimum_percent(80.0)
   |> coverage.minimum()
   // -> Some(80.0)
 }
 ```").
minimum(Config) ->
    erlang:element(5, Config).

-spec minimum_per_file(coverage_config()) -> gleam@option:option(float()).
-doc(~" The minimum coverage of each file, from
 `coverage.minimum_percent_per_file`.

 The value is returned as given, even when it is not from 0.0 to 100.0.
 `coverage.check_minimum_per_file` reports an invalid value.

 ## Parameters

 - `config`: the settings to read

 ## Returns

 `Some(percent)` when a per-file minimum is set, otherwise `None`.

 ## Example

 ### Read the minimum for each file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/minimum_per_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import gleam/option.{type Option}

 pub fn minimum_per_file_is_seventy() -> Option(Float) {
   coverage.new()
   |> coverage.minimum_percent_per_file(70.0)
   |> coverage.minimum_per_file()
   // -> Some(70.0)
 }
 ```").
minimum_per_file(Config) ->
    erlang:element(6, Config).

-spec lcov_file(coverage_config()) -> gleam@option:option(binary()).
-doc(~" The LCOV file that `coverage.finish` writes, if any.

 ## Example

 ### Read the default LCOV file <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/lcov_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage
 import gleam/option.{type Option}

 pub fn default_lcov_file() -> Option(String) {
   coverage.new()
   |> coverage.lcov_file()
   // -> Some(\"build/coverage/lcov.info\")
 }
 ```").
lcov_file(Config) ->
    erlang:element(3, Config).

-spec is_meaningful_segment(binary()) -> boolean().
is_meaningful_segment(Segment) ->
    (Segment /= ~"") andalso (Segment /= ~".").

-spec path_segments(binary()) -> list(binary()).
path_segments(Path) ->
    _pipe = Path,
    _pipe@1 = gleam@string:split(_pipe, ~"/"),
    gleam@list:filter(_pipe@1, fun is_meaningful_segment/1).

-spec gleam_module_name(list(binary()), binary()) -> binary().
gleam_module_name(Prefix, Relative_path) ->
    Module_path = begin
        _pipe = Relative_path,
        _pipe@1 = gleam@string:drop_end(_pipe, string:length(~".gleam")),
        gleam@string:split(_pipe@1, ~"/")
    end,
    gleam@string:join(lists:append(Prefix, Module_path), ~"@").

-spec erlang_module_name(binary()) -> binary().
erlang_module_name(Relative_path) ->
    _pipe = Relative_path,
    _pipe@1 = filename:basename(_pipe),
    gleam@string:drop_end(_pipe@1, string:length(~".erl")).

-spec module_name(list(binary()), binary()) -> binary().
-doc(~" The BEAM module name of a file, from its path relative to the source
 directory. Gleam: `/` becomes `@` (`app/cart.gleam` is `app@cart`).
 Erlang: the file name without its extension.").
module_name(Prefix, Relative_path) ->
    case gleam_stdlib:string_ends_with(Relative_path, ~".erl") of
        true ->
            erlang_module_name(Relative_path);

        false ->
            gleam_module_name(Prefix, Relative_path)
    end.

-spec covered_modules(binary(), list(binary()), list(binary()), list(covered_module())) -> list(covered_module()).
covered_modules(Source_directory, Prefix, Source_files, Accumulated_reversed) ->
    case Source_files of
        [] ->
            lists:reverse(Accumulated_reversed);

        [Relative_path | Rest] ->
            Module = {covered_module, module_name(Prefix, Relative_path), gleam@string:join(lists:append(path_segments(Source_directory), [Relative_path]), ~"/")},
            covered_modules(Source_directory, Prefix, Rest, [Module | Accumulated_reversed])
    end.

-spec excluded_file({binary(), exclude_pattern()}) -> dream_test@coverage@report:excluded_file().
excluded_file(Entry) ->
    {Source_path, Exclude_pattern} = Entry,
    dream_test@coverage@report:excluded_file(Source_path, erlang:element(2, Exclude_pattern), erlang:element(3, Exclude_pattern)).

-spec compare_excluded_paths({binary(), exclude_pattern()}, {binary(), exclude_pattern()}) -> gleam@order:order().
compare_excluded_paths(Left, Right) ->
    gleam@string:compare(erlang:element(1, Left), erlang:element(1, Right)).

-spec is_gleam_file(binary()) -> boolean().
is_gleam_file(Source_path) ->
    gleam_stdlib:string_ends_with(Source_path, ~".gleam").

-spec inexact_line_files(list(binary())) -> list(binary()).
-doc(~" The `.gleam` files among the files built from Erlang source (Gleam before
 1.19), whose line numbers may be off. An `.erl` file is always built from
 Erlang source, and its line numbers are exact.").
inexact_line_files(Erlang_source_paths) ->
    _pipe = Erlang_source_paths,
    _pipe@1 = gleam@list:filter(_pipe, fun is_gleam_file/1),
    gleam@list:sort(_pipe@1, fun gleam@string:compare/2).

-spec file_erlang_externals(binary(), file_marks()) -> list({binary(), integer()}).
file_erlang_externals(_, Marks) ->
    erlang:element(3, Marks).

-spec start_with_modules(prepared_run()) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_modules(Run) ->
    case dream_test_coverage_ffi:start_measuring(erlang:element(3, Run), gleam@dict:map_values(erlang:element(5, Run), fun file_erlang_externals/2)) of
        {ok, {Measurement, Erlang_source_paths}} ->
            {ok, {coverage_session, erlang:element(2, Run), Measurement, erlang:element(3, Run), erlang:element(4, Run), erlang:element(5, Run), inexact_line_files(Erlang_source_paths)}};

        {error, Error} ->
            {error, Error}
    end.

-spec add_external(external_scan(), {binary(), integer()}, cursor()) -> external_scan().
add_external(Scan, External, Cursor) ->
    {external_scan, Cursor, false, [External | erlang:element(4, Scan)]}.

-spec is_word_character(binary()) -> boolean().
is_word_character(Character) ->
    ((Character =:= ~"_") orelse (string:lowercase(Character) /= string:uppercase(Character))) orelse gleam@result:is_ok(gleam_stdlib:parse_int(Character)).

-spec take_word(binary(), binary()) -> {binary(), binary()}.
-doc(~" Split the text into the word at its start (letters, digits and `_`) and
 the text after the word.").
take_word(Text, Word) ->
    First = gleam@string:slice(Text, 0, 1),
    case is_word_character(First) of
        true ->
            take_word(gleam@string:drop_start(Text, 1), <<Word/binary, First/binary>>);

        false ->
            {Word, Text}
    end.

-spec word_or_symbol(cursor(), {binary(), binary()}) -> {token(), cursor()}.
word_or_symbol(Cursor, Word) ->
    case Word of
        {~"", Text} ->
            {{token, {symbol, gleam@string:slice(Text, 0, 1)}, erlang:element(3, Cursor)}, {cursor, gleam@string:drop_start(Text, 1), erlang:element(3, Cursor)}};

        {Name, Rest} ->
            {{token, {word, Name}, erlang:element(3, Cursor)}, {cursor, Rest, erlang:element(3, Cursor)}}
    end.

-spec after_character(cursor()) -> cursor().
-doc(~" Skip one character, and count it when it is a line break.").
after_character(Cursor) ->
    case erlang:element(2, Cursor) of
        <<"\n"/utf8, Rest/binary>> ->
            {cursor, Rest, erlang:element(3, Cursor) + 1};

        Text ->
            {cursor, gleam@string:drop_start(Text, 1), erlang:element(3, Cursor)}
    end.

-spec after_quoted(cursor()) -> cursor().
-doc(~" Skip to the character after the closing `\"`. A backslash escapes the
 character after it.").
after_quoted(Cursor) ->
    case erlang:element(2, Cursor) of
        ~"" ->
            Cursor;

        <<"\""/utf8, Rest/binary>> ->
            {cursor, Rest, erlang:element(3, Cursor)};

        <<"\\"/utf8, Rest@1/binary>> ->
            after_quoted(after_character({cursor, Rest@1, erlang:element(3, Cursor)}));

        _ ->
            after_quoted(after_character(Cursor))
    end.

-spec after_comment(cursor()) -> cursor().
after_comment(Cursor) ->
    case gleam@string:split_once(erlang:element(2, Cursor), ~"\n") of
        {ok, {_, Rest}} ->
            {cursor, Rest, erlang:element(3, Cursor) + 1};

        {error, nil} ->
            {cursor, ~"", erlang:element(3, Cursor)}
    end.

-spec next_token(cursor()) -> {token(), cursor()}.
next_token(Cursor) ->
    case erlang:element(2, Cursor) of
        ~"" ->
            {{token, end_of_text, erlang:element(3, Cursor)}, Cursor};

        <<"\n"/utf8, Rest/binary>> ->
            next_token({cursor, Rest, erlang:element(3, Cursor) + 1});

        <<" "/utf8, Rest@1/binary>> ->
            next_token({cursor, Rest@1, erlang:element(3, Cursor)});

        <<"\t"/utf8, Rest@1/binary>> ->
            next_token({cursor, Rest@1, erlang:element(3, Cursor)});

        <<"//"/utf8, Rest@2/binary>> ->
            next_token(after_comment({cursor, Rest@2, erlang:element(3, Cursor)}));

        <<"\""/utf8, Rest@3/binary>> ->
            next_token(after_quoted({cursor, Rest@3, erlang:element(3, Cursor)}));

        <<"->"/utf8, Rest@4/binary>> ->
            {{token, {symbol, ~"->"}, erlang:element(3, Cursor)}, {cursor, Rest@4, erlang:element(3, Cursor)}};

        Text ->
            word_or_symbol(Cursor, take_word(Text, ~""))
    end.

-spec read_to_close(cursor(), binary(), binary(), integer()) -> {token(), cursor()}.
-doc(~" Read tokens up to the bracket that closes at `depth` 0. Each `open`
 adds 1 to the depth and each `close` takes 1 away, so a start depth of
 -1 reads past the first `open` too. Returns the closing token, or the
 end-of-text token when the bracket never closes.").
read_to_close(Cursor, Open, Close, Depth) ->
    {Token, After} = next_token(Cursor),
    case erlang:element(2, Token) of
        end_of_text ->
            {Token, After};

        {symbol, Symbol} when (Symbol =:= Close) andalso (Depth =:= 0) ->
            {Token, After};

        {symbol, Symbol@1} when Symbol@1 =:= Close ->
            read_to_close(After, Open, Close, Depth - 1);

        {symbol, Symbol@2} when Symbol@2 =:= Open ->
            read_to_close(After, Open, Close, Depth + 1);

        _ ->
            read_to_close(After, Open, Close, Depth)
    end.

-spec after_attribute_arguments(cursor()) -> cursor().
after_attribute_arguments(Cursor) ->
    {Token, After} = next_token(Cursor),
    case erlang:element(2, Token) of
        {symbol, ~"("} ->
            erlang:element(2, read_to_close(After, ~"(", ~")", 0));

        _ ->
            Cursor
    end.

-spec after_external_attribute(external_scan(), cursor()) -> external_scan().
-doc(~" Read the arguments of an `@external` attribute. `cursor` is after its
 `(`. The first argument names the target.").
after_external_attribute(Scan, Cursor) ->
    {Target, _} = next_token(Cursor),
    After_arguments = erlang:element(2, read_to_close(Cursor, ~"(", ~")", 0)),
    case erlang:element(2, Target) of
        {word, ~"erlang"} ->
            {external_scan, After_arguments, true, erlang:element(4, Scan)};

        _ ->
            {external_scan, After_arguments, erlang:element(3, Scan), erlang:element(4, Scan)}
    end.

-spec scan_externals(external_scan()) -> list({binary(), integer()}).
scan_externals(Scan) ->
    {First, After_first} = next_token(erlang:element(2, Scan)),
    {Second, After_second} = next_token(After_first),
    {Third, After_third} = next_token(After_second),
    case {erlang:element(2, First), erlang:element(2, Second), erlang:element(2, Third)} of
        {end_of_text, _, _} ->
            lists:reverse(erlang:element(4, Scan));

        {{symbol, ~"@"}, {word, ~"external"}, {symbol, ~"("}} ->
            scan_externals(after_external_attribute(Scan, After_third));

        {{symbol, ~"@"}, {word, _}, _} ->
            scan_externals({external_scan, after_attribute_arguments(After_second), erlang:element(3, Scan), erlang:element(4, Scan)});

        {{word, ~"pub"}, {word, ~"fn"}, {word, Name}} when erlang:element(3, Scan) ->
            scan_externals(add_external(Scan, {Name, erlang:element(3, First)}, After_third));

        {{word, ~"fn"}, {word, Name@1}, _} when erlang:element(3, Scan) ->
            scan_externals(add_external(Scan, {Name@1, erlang:element(3, First)}, After_second));

        {_, _, _} ->
            scan_externals({external_scan, After_first, false, erlang:element(4, Scan)})
    end.

-spec erlang_externals(comment_syntax(), binary()) -> list({binary(), integer()}).
-doc(~" The name and line of each function that a Gleam file declares with an
 `@external(erlang, ...)` attribute. The line is the line of the `pub` or
 `fn` keyword that starts the declaration, which is the line the compiler
 gives the function. An `.erl` file has none.").
erlang_externals(Syntax, Text) ->
    case Syntax of
        gleam_comments ->
            scan_externals({external_scan, {cursor, gleam@string:replace(Text, ~"\r", ~""), 1}, false, []});

        erlang_comments ->
            []
    end.

-spec ignore_line(marker_scan(), binary()) -> marker_scan().
ignore_line(Scan, Text) ->
    {marker_scan, erlang:element(2, Scan), erlang:element(3, Scan), erlang:element(4, Scan), gleam@dict:insert(erlang:element(5, Scan), erlang:element(4, Scan), Text), erlang:element(6, Scan), erlang:element(7, Scan), erlang:element(8, Scan)}.

-spec ignore_range(marker_scan(), integer(), binary()) -> marker_scan().
-doc(~" Ignore every line from the scan's line to `last_line`. The scan stays on
 `last_line`.").
ignore_range(Scan, Last_line, Text) ->
    Ignored = ignore_line(Scan, Text),
    case erlang:element(4, Scan) < Last_line of
        true ->
            ignore_range({marker_scan, erlang:element(2, Ignored), erlang:element(3, Ignored), erlang:element(4, Scan) + 1, erlang:element(5, Ignored), erlang:element(6, Ignored), erlang:element(7, Ignored), erlang:element(8, Ignored)}, Last_line, Text);

        false ->
            Ignored
    end.

-spec closing_line({token(), cursor()}) -> {ok, integer()} | {error, nil}.
closing_line(Close) ->
    case erlang:element(2, erlang:element(1, Close)) of
        end_of_text ->
            {error, nil};

        _ ->
            {ok, erlang:element(3, erlang:element(1, Close))}
    end.

-spec gleam_return_type_last_line(cursor(), integer()) -> {ok, integer()} | {error, nil}.
-doc(~" Read the return type, if there is one, then the body in braces. An
 external function has no body: it ends at the last token of its return
 type, or at its parameters.").
gleam_return_type_last_line(Cursor, Last_line) ->
    {Token, After} = next_token(Cursor),
    {Following, _} = next_token(After),
    case {erlang:element(2, Token), erlang:element(2, Following)} of
        {{symbol, ~"{"}, _} ->
            closing_line(read_to_close(After, ~"{", ~"}", 0));

        {{word, ~"fn"}, {symbol, ~"("}} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{word, ~"pub"}, _} ->
            {ok, Last_line};

        {{word, ~"fn"}, _} ->
            {ok, Last_line};

        {{word, ~"type"}, _} ->
            {ok, Last_line};

        {{word, ~"const"}, _} ->
            {ok, Last_line};

        {{word, ~"import"}, _} ->
            {ok, Last_line};

        {{word, _}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~"->"}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~"."}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~","}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~"#"}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~"("}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {{symbol, ~")"}, _} ->
            gleam_return_type_last_line(After, erlang:element(3, Token));

        {_, _} ->
            {ok, Last_line}
    end.

-spec gleam_after_parameters({token(), cursor()}) -> {ok, integer()} | {error, nil}.
gleam_after_parameters(Close) ->
    case erlang:element(2, erlang:element(1, Close)) of
        end_of_text ->
            {error, nil};

        _ ->
            gleam_return_type_last_line(erlang:element(2, Close), erlang:element(3, erlang:element(1, Close)))
    end.

-spec gleam_function_last_line(cursor()) -> {ok, integer()} | {error, nil}.
-doc(~" Skip attributes such as `@external(...)` and `@deprecated(...)`, then
 read a `fn` or `pub fn` up to its parameters.").
gleam_function_last_line(Cursor) ->
    {First, After_first} = next_token(Cursor),
    {Second, After_second} = next_token(After_first),
    case {erlang:element(2, First), erlang:element(2, Second)} of
        {{symbol, ~"@"}, {word, _}} ->
            gleam_function_last_line(after_attribute_arguments(After_second));

        {{word, ~"pub"}, {word, ~"fn"}} ->
            gleam_after_parameters(read_to_close(After_second, ~"(", ~")", -1));

        {{word, ~"fn"}, _} ->
            gleam_after_parameters(read_to_close(After_first, ~"(", ~")", -1));

        {_, _} ->
            {error, nil}
    end.

-spec function_last_line(comment_syntax(), binary()) -> {ok, integer()} | {error, nil}.
-doc(~" The line, counted from 1 at the start of `source`, where the function
 after a `coverage:ignore-function` marker ends. `Error(Nil)` when the code
 after the marker is not a complete function.").
function_last_line(Syntax, Source) ->
    case Syntax of
        gleam_comments ->
            gleam_function_last_line({cursor, Source, 1});

        erlang_comments ->
            dream_test_coverage_ffi:erlang_function_last_line(Source)
    end.

-spec without_leading_percents(binary()) -> binary().
without_leading_percents(Text) ->
    case Text of
        <<"%"/utf8, Rest/binary>> ->
            without_leading_percents(Rest);

        _ ->
            Text
    end.

-spec marker_line(binary(), binary()) -> source_line().
marker_line(Word, Text) ->
    case Word of
        ~"coverage:ignore" ->
            {marker, ignore_line, Word, Text};

        ~"coverage:ignore-start" ->
            {marker, ignore_start, Word, Text};

        ~"coverage:ignore-end" ->
            {marker, ignore_end, Word, Text};

        ~"coverage:ignore-function" ->
            {marker, ignore_function, Word, Text};

        _ ->
            other_line
    end.

-spec comment_line(binary()) -> source_line().
-doc(~" A comment is a marker when its first word is a marker name. The rest of
 the comment is the marker's text.").
comment_line(Body) ->
    Words = begin
        _pipe = Body,
        _pipe@1 = gleam@string:replace(_pipe, ~"\t", ~" "),
        _pipe@2 = gleam@string:trim(_pipe@1),
        gleam@string:split_once(_pipe@2, ~" ")
    end,
    case Words of
        {ok, {Word, Text}} ->
            marker_line(Word, gleam@string:trim(Text));

        {error, nil} ->
            marker_line(gleam@string:trim(Body), ~"")
    end.

-spec classify_line(comment_syntax(), binary()) -> source_line().
classify_line(Syntax, Line) ->
    case {Syntax, gleam@string:trim(Line)} of
        {_, ~""} ->
            other_line;

        {gleam_comments, <<"///"/utf8, _/binary>>} ->
            other_line;

        {gleam_comments, <<"//"/utf8, Body/binary>>} ->
            comment_line(Body);

        {erlang_comments, <<"%"/utf8, Body@1/binary>>} ->
            comment_line(without_leading_percents(Body@1));

        {_, _} ->
            code_line
    end.

-spec next_line(marker_scan(), list(binary())) -> {ok, gleam@dict:dict(integer(), binary())} | {error, coverage_error()}.
next_line(Scan, Rest) ->
    scan_lines({marker_scan, erlang:element(2, Scan), erlang:element(3, Scan), erlang:element(4, Scan) + 1, erlang:element(5, Scan), erlang:element(6, Scan), erlang:element(7, Scan), erlang:element(8, Scan)}, Rest).

-spec ignore_function_then_continue(marker_scan(), binary(), list(binary())) -> {ok, gleam@dict:dict(integer(), binary())} | {error, coverage_error()}.
-doc(~" Ignore the marker line and every line of the function after it, then go
 on from the line after the function.").
ignore_function_then_continue(Scan, Text, Rest) ->
    Source = begin
        _pipe = Rest,
        _pipe@1 = gleam@string:join(_pipe, ~"\n"),
        gleam@string:replace(_pipe@1, ~"\r", ~"")
    end,
    case function_last_line(erlang:element(3, Scan), Source) of
        {ok, Offset} ->
            _pipe@2 = Scan,
            _pipe@3 = ignore_range(_pipe@2, erlang:element(4, Scan) + Offset, Text),
            next_line(_pipe@3, gleam@list:drop(Rest, Offset));

        {error, nil} ->
            {error, {ignore_function_without_function, erlang:element(2, Scan), erlang:element(4, Scan)}}
    end.

-spec scan_source_line(marker_scan(), source_line(), list(binary())) -> {ok, gleam@dict:dict(integer(), binary())} | {error, coverage_error()}.
scan_source_line(Scan, Source_line, Rest) ->
    case {Source_line, erlang:element(6, Scan), erlang:element(7, Scan)} of
        {{marker, ignore_start, _, _}, {some, Open}, _} ->
            {error, {nested_ignore_start, erlang:element(2, Scan), erlang:element(4, Scan), erlang:element(2, Open)}};

        {{marker, _, _, _}, none, {some, Pending}} ->
            {error, {ignore_line_without_code, erlang:element(2, Scan), erlang:element(2, Pending)}};

        {{marker, ignore_start, _, Text}, none, none} ->
            _pipe = begin
                _record = ignore_line(Scan, Text),
                {marker_scan, erlang:element(2, _record), erlang:element(3, _record), erlang:element(4, _record), erlang:element(5, _record), {some, {open_block, erlang:element(4, Scan), Text}}, erlang:element(7, _record), erlang:element(8, _record)}
            end,
            next_line(_pipe, Rest);

        {{marker, ignore_end, _, _}, none, _} ->
            {error, {ignore_end_without_start, erlang:element(2, Scan), erlang:element(4, Scan)}};

        {{marker, ignore_end, _, _}, {some, Open@1}, _} ->
            _pipe@1 = begin
                _record@1 = ignore_line(Scan, erlang:element(3, Open@1)),
                {marker_scan, erlang:element(2, _record@1), erlang:element(3, _record@1), erlang:element(4, _record@1), erlang:element(5, _record@1), none, erlang:element(7, _record@1), erlang:element(8, _record@1)}
            end,
            next_line(_pipe@1, Rest);

        {_, {some, Open@2}, _} ->
            next_line(ignore_line(Scan, erlang:element(3, Open@2)), Rest);

        {{marker, ignore_function, _, Text@1}, none, _} ->
            ignore_function_then_continue(Scan, Text@1, Rest);

        {{marker, ignore_line, _, Text@2}, none, _} ->
            _pipe@2 = {marker_scan, erlang:element(2, Scan), erlang:element(3, Scan), erlang:element(4, Scan), erlang:element(5, Scan), erlang:element(6, Scan), {some, {pending_line, erlang:element(4, Scan), Text@2}}, erlang:element(8, Scan)},
            next_line(_pipe@2, Rest);

        {code_line, none, {some, Pending@1}} ->
            _pipe@3 = begin
                _record@2 = ignore_line(Scan, erlang:element(3, Pending@1)),
                {marker_scan, erlang:element(2, _record@2), erlang:element(3, _record@2), erlang:element(4, _record@2), erlang:element(5, _record@2), erlang:element(6, _record@2), none, erlang:element(8, _record@2)}
            end,
            next_line(_pipe@3, Rest);

        {code_line, none, none} ->
            next_line(Scan, Rest);

        {other_line, none, _} ->
            next_line(Scan, Rest)
    end.

-spec scan_line_then_continue(marker_scan(), binary(), list(binary())) -> {ok, gleam@dict:dict(integer(), binary())} | {error, coverage_error()}.
-doc(~" With `require_reasons`, every marker but an end marker needs text. An end
 marker uses the text of its start marker.").
scan_line_then_continue(Scan, Line, Rest) ->
    Source_line = classify_line(erlang:element(3, Scan), Line),
    case {Source_line, erlang:element(8, Scan)} of
        {{marker, ignore_end, _, _}, _} ->
            scan_source_line(Scan, Source_line, Rest);

        {{marker, _, Name, ~""}, true} ->
            {error, {ignore_marker_without_reason, erlang:element(2, Scan), erlang:element(4, Scan), Name}};

        {_, _} ->
            scan_source_line(Scan, Source_line, Rest)
    end.

-spec scan_lines(marker_scan(), list(binary())) -> {ok, gleam@dict:dict(integer(), binary())} | {error, coverage_error()}.
scan_lines(Scan, Lines) ->
    case {Lines, erlang:element(6, Scan), erlang:element(7, Scan)} of
        {[], none, none} ->
            {ok, erlang:element(5, Scan)};

        {[], none, {some, Pending}} ->
            {error, {ignore_line_without_code, erlang:element(2, Scan), erlang:element(2, Pending)}};

        {[], {some, Open}, _} ->
            {error, {ignore_start_without_end, erlang:element(2, Scan), erlang:element(2, Open)}};

        {[Line | Rest], _, _} ->
            scan_line_then_continue(Scan, Line, Rest)
    end.

-spec comment_syntax(binary()) -> comment_syntax().
-doc(~" `.erl` files use `%` comments. Every other file uses `//` comments.").
comment_syntax(Source_path) ->
    case gleam_stdlib:string_ends_with(Source_path, ~".erl") of
        true ->
            erlang_comments;

        false ->
            gleam_comments
    end.

-spec scan_then_continue(gleam@dict:dict(binary(), file_marks()), marker_read(), binary(), list(binary())) -> {ok, gleam@dict:dict(binary(), file_marks())} | {error, coverage_error()}.
scan_then_continue(Source_marks, Marker_read, Text, Rest) ->
    Syntax = comment_syntax(erlang:element(2, Marker_read)),
    Scan = {marker_scan, erlang:element(2, Marker_read), Syntax, 1, maps:new(), none, none, erlang:element(3, Marker_read)},
    case scan_lines(Scan, gleam@string:split(Text, ~"\n")) of
        {ok, Ignored} ->
            add_source_marks(gleam@dict:insert(Source_marks, erlang:element(2, Marker_read), {file_marks, Ignored, erlang_externals(Syntax, Text)}), Rest, erlang:element(3, Marker_read));

        {error, Error} ->
            {error, Error}
    end.

-spec read_file_source_marks(gleam@dict:dict(binary(), file_marks()), marker_read(), list(binary())) -> {ok, gleam@dict:dict(binary(), file_marks())} | {error, coverage_error()}.
read_file_source_marks(Source_marks, Marker_read, Rest) ->
    case dream_test_file_ffi:read_file(erlang:element(2, Marker_read)) of
        {ok, Text} ->
            scan_then_continue(Source_marks, Marker_read, Text, Rest);

        {error, Error} ->
            {error, {source_read_failed, erlang:element(2, Marker_read), Error}}
    end.

-spec add_file_source_marks(gleam@dict:dict(binary(), file_marks()), marker_read(), list(binary())) -> {ok, gleam@dict:dict(binary(), file_marks())} | {error, coverage_error()}.
add_file_source_marks(Source_marks, Marker_read, Rest) ->
    case gleam@dict:has_key(Source_marks, erlang:element(2, Marker_read)) of
        true ->
            add_source_marks(Source_marks, Rest, erlang:element(3, Marker_read));

        false ->
            read_file_source_marks(Source_marks, Marker_read, Rest)
    end.

-spec add_source_marks(gleam@dict:dict(binary(), file_marks()), list(binary()), boolean()) -> {ok, gleam@dict:dict(binary(), file_marks())} | {error, coverage_error()}.
-doc(~" Read the markers of each path that `source_marks` does not hold yet.
 With `require_reasons`, a marker without text is an error.").
add_source_marks(Source_marks, Source_paths, Require_reasons) ->
    case Source_paths of
        [] ->
            {ok, Source_marks};

        [Source_path | Rest] ->
            add_file_source_marks(Source_marks, {marker_read, Source_path, Require_reasons}, Rest)
    end.

-spec module_source_path(covered_module()) -> binary().
module_source_path(Module) ->
    erlang:element(3, Module).

-spec start_with_ignored_lines(coverage_config(), list(covered_module()), list(dream_test@coverage@report:excluded_file())) -> {ok, coverage_session()} | {error, coverage_error()}.
-doc(~" Read the ignore markers of every kept module before any module gets line
 counters, so a bad marker fails the run before the tests run.").
start_with_ignored_lines(Config, Modules, Excluded_files) ->
    Source_paths = gleam@list:map(Modules, fun module_source_path/1),
    case add_source_marks(maps:new(), Source_paths, erlang:element(10, Config)) of
        {ok, Source_marks} ->
            start_with_modules({prepared_run, Config, Modules, Excluded_files, Source_marks});

        {error, Error} ->
            {error, Error}
    end.

-spec keep_unless_excluded(covered_module(), gleam@dict:dict(binary(), exclude_pattern()), list(covered_module())) -> list(covered_module()).
keep_unless_excluded(Module, Excluded, Accumulated_reversed) ->
    case gleam@dict:has_key(Excluded, erlang:element(3, Module)) of
        true ->
            Accumulated_reversed;

        false ->
            [Module | Accumulated_reversed]
    end.

-spec kept_modules(list(covered_module()), gleam@dict:dict(binary(), exclude_pattern()), list(covered_module())) -> list(covered_module()).
kept_modules(Modules, Excluded, Accumulated_reversed) ->
    case Modules of
        [] ->
            lists:reverse(Accumulated_reversed);

        [Module | Rest] ->
            kept_modules(Rest, Excluded, keep_unless_excluded(Module, Excluded, Accumulated_reversed))
    end.

-spec start_with_kept_modules(coverage_config(), list(covered_module()), gleam@dict:dict(binary(), exclude_pattern())) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_kept_modules(Config, Modules, Excluded) ->
    case kept_modules(Modules, Excluded, []) of
        [] ->
            {error, {every_source_file_excluded, erlang:element(2, Config)}};

        Kept ->
            start_with_ignored_lines(Config, Kept, begin
                _pipe = Excluded,
                _pipe@1 = maps:to_list(_pipe),
                _pipe@2 = gleam@list:sort(_pipe@1, fun compare_excluded_paths/2),
                gleam@list:map(_pipe@2, fun excluded_file/1)
            end)
    end.

-spec add_matched_path(gleam@dict:dict(binary(), exclude_pattern()), binary(), exclude_pattern()) -> gleam@dict:dict(binary(), exclude_pattern()).
add_matched_path(Excluded, Path, Exclude_pattern) ->
    case gleam@dict:has_key(Excluded, Path) of
        true ->
            Excluded;

        false ->
            gleam@dict:insert(Excluded, Path, Exclude_pattern)
    end.

-spec add_matched_paths(list(binary()), exclude_pattern(), gleam@dict:dict(binary(), exclude_pattern())) -> gleam@dict:dict(binary(), exclude_pattern()).
-doc(~" Record the pattern for each matched path that no earlier pattern matched.").
add_matched_paths(Paths, Exclude_pattern, Excluded) ->
    case Paths of
        [] ->
            Excluded;

        [Path | Rest] ->
            add_matched_paths(Rest, Exclude_pattern, add_matched_path(Excluded, Path, Exclude_pattern))
    end.

-spec normalise_path(binary()) -> binary().
-doc(~" A path in the form coverage builds source paths: no `.` or empty parts.").
normalise_path(Path) ->
    gleam@string:join(path_segments(Path), ~"/").

-spec exclude_pattern_then_continue(coverage_config(), exclude_pattern(), gleam@set:set(binary()), gleam@dict:dict(binary(), exclude_pattern())) -> {ok, gleam@dict:dict(binary(), exclude_pattern())} | {error, coverage_error()}.
exclude_pattern_then_continue(Config, Exclude_pattern, Source_paths, Excluded) ->
    Matched = begin
        _pipe = dream_test_coverage_ffi:match_files(erlang:element(2, Exclude_pattern)),
        _pipe@1 = gleam@list:map(_pipe, fun normalise_path/1),
        _pipe@2 = gleam@set:from_list(_pipe@1),
        gleam@set:intersection(_pipe@2, Source_paths)
    end,
    case gleam@set:is_empty(Matched) of
        true ->
            {error, {exclude_matched_nothing, erlang:element(2, Exclude_pattern), erlang:element(2, Config)}};

        false ->
            excluded_source_paths(Config, Source_paths, add_matched_paths(gleam@set:to_list(Matched), Exclude_pattern, Excluded))
    end.

-spec excluded_source_paths(coverage_config(), gleam@set:set(binary()), gleam@dict:dict(binary(), exclude_pattern())) -> {ok, gleam@dict:dict(binary(), exclude_pattern())} | {error, coverage_error()}.
-doc(~" The source paths that the exclude patterns match. Fails on the first
 pattern that matches no source path.").
excluded_source_paths(Config, Source_paths, Excluded) ->
    case erlang:element(8, Config) of
        [] ->
            {ok, Excluded};

        [Exclude_pattern | Rest] ->
            exclude_pattern_then_continue({coverage_config, erlang:element(2, Config), erlang:element(3, Config), erlang:element(4, Config), erlang:element(5, Config), erlang:element(6, Config), erlang:element(7, Config), Rest, erlang:element(9, Config), erlang:element(10, Config), erlang:element(11, Config), erlang:element(12, Config), erlang:element(13, Config), erlang:element(14, Config), erlang:element(15, Config), erlang:element(16, Config), erlang:element(17, Config), erlang:element(18, Config)}, Exclude_pattern, Source_paths, Excluded)
    end.

-spec start_with_all_modules(coverage_config(), list(covered_module())) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_all_modules(Config, Modules) ->
    Source_paths = gleam@set:from_list(gleam@list:map(Modules, fun module_source_path/1)),
    case excluded_source_paths(Config, Source_paths, maps:new()) of
        {ok, Excluded} ->
            start_with_kept_modules(Config, Modules, Excluded);

        {error, Error} ->
            {error, Error}
    end.

-spec module_prefix(binary()) -> {ok, list(binary())} | {error, coverage_error()}.
-doc(~" The module path segments that come before the files in the source
 directory: `src` gives `[]`, `src/app` gives `[\"app\"]`.").
module_prefix(Source_directory) ->
    case path_segments(Source_directory) of
        [Root | Prefix] when ((Root =:= ~"src") orelse (Root =:= ~"test")) orelse (Root =:= ~"dev") ->
            {ok, Prefix};

        _ ->
            {error, {source_directory_outside_source_root, Source_directory}}
    end.

-spec start_with_source_files(coverage_config(), list(binary())) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_source_files(Config, Source_files) ->
    case {Source_files, module_prefix(erlang:element(2, Config))} of
        {_, {error, Error}} ->
            {error, Error};

        {[], _} ->
            {error, {no_source_files, erlang:element(2, Config)}};

        {_, {ok, Prefix}} ->
            start_with_all_modules(Config, covered_modules(erlang:element(2, Config), Prefix, Source_files, []))
    end.

-spec start_with_valid_settings(coverage_config()) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_valid_settings(Config) ->
    case dream_test_coverage_ffi:list_source_files(erlang:element(2, Config)) of
        {ok, Source_files} ->
            start_with_source_files(Config, Source_files);

        {error, Error} ->
            {error, Error}
    end.

-spec start_if_every_pattern_has_reason(coverage_config(), list(exclude_pattern())) -> {ok, coverage_session()} | {error, coverage_error()}.
start_if_every_pattern_has_reason(Config, Patterns) ->
    case Patterns of
        [] ->
            start_with_valid_settings(Config);

        [{exclude_pattern, Pattern, none} | _] ->
            {error, {exclude_without_reason, Pattern}};

        [_ | Rest] ->
            start_if_every_pattern_has_reason(Config, Rest)
    end.

-spec start_with_valid_minimum(coverage_config()) -> {ok, coverage_session()} | {error, coverage_error()}.
start_with_valid_minimum(Config) ->
    case erlang:element(10, Config) of
        true ->
            start_if_every_pattern_has_reason(Config, erlang:element(8, Config));

        false ->
            start_with_valid_settings(Config)
    end.

-spec validate_minimum_percent_per_file(gleam@option:option(float())) -> {ok, nil} | {error, coverage_error()}.
validate_minimum_percent_per_file(Minimum) ->
    case Minimum of
        none ->
            {ok, nil};

        {some, Value} when (Value < +0.0) orelse (Value > 100.0) ->
            {error, {invalid_minimum_percent_per_file, Value}};

        {some, _} ->
            {ok, nil}
    end.

-spec validate_minimum_percent(gleam@option:option(float())) -> {ok, nil} | {error, coverage_error()}.
validate_minimum_percent(Minimum) ->
    case Minimum of
        none ->
            {ok, nil};

        {some, Value} when (Value < +0.0) orelse (Value > 100.0) ->
            {error, {invalid_minimum_percent, Value}};

        {some, _} ->
            {ok, nil}
    end.

-spec start(coverage_config()) -> {ok, coverage_session()} | {error, coverage_error()}.
-doc(~" Give every module built from the source directory line counters, except
 the files that `coverage.exclude` matches.

 Call this before the code you want to measure runs. `runner.coverage`
 does this for you.

 ## Parameters

 - `config`: the coverage settings

 ## Returns

 - `Ok(CoverageSession)` when every module has line counters
 - `Error(CoverageError)` for the first step that failed. Exclude patterns
   and the ignore markers of the measured files are checked before any
   module changes. With `coverage.require_exclusion_reasons`, a pattern or
   a marker without a reason is an error too.

 ## Example

 ### Start coverage in a missing directory <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/start.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageError, type CoverageSession}

 pub fn start_in_missing_directory() -> Result(CoverageSession, CoverageError) {
   coverage.new()
   |> coverage.source_directory(\"src/does_not_exist\")
   |> coverage.start()
   // -> Error(SourceDirectoryNotFound(\"src/does_not_exist\"))
 }
 ```").
start(Config) ->
    case {validate_minimum_percent(erlang:element(5, Config)), validate_minimum_percent_per_file(erlang:element(6, Config))} of
        {{ok, nil}, {ok, nil}} ->
            start_with_valid_minimum(Config);

        {{error, Error}, _} ->
            {error, Error};

        {_, {error, Error}} ->
            {error, Error}
    end.

-spec file_coverage({binary(), list(dream_test@coverage@report:line_coverage())}) -> dream_test@coverage@report:file_coverage().
file_coverage(File) ->
    dream_test@coverage@report:file(erlang:element(1, File), erlang:element(2, File)).

-spec write_combined_page(binary(), gleam@dict:dict(binary(), binary()), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_combined_page(Path, Sources, Coverage_report) ->
    Page = dream_test@coverage@html:combined(Coverage_report, Sources),
    case dream_test_file_ffi:write_file(Path, Page) of
        {ok, nil} ->
            {ok, Coverage_report};

        {error, Error} ->
            {error, {html_file_write_failed, Path, Error}}
    end.

-spec read_source_then_continue(combined_run(), binary(), list(dream_test@coverage@report:file_coverage()), gleam@dict:dict(binary(), binary())) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
read_source_then_continue(Run, Source_path, Rest, Sources) ->
    case dream_test_file_ffi:read_file(Source_path) of
        {ok, Source} ->
            read_sources_then_write_combined(erlang:element(2, Run), Rest, gleam@dict:insert(Sources, Source_path, Source), erlang:element(3, Run));

        {error, Error} ->
            {error, {html_file_source_read_failed, Source_path, Error}}
    end.

-spec read_sources_then_write_combined(binary(), list(dream_test@coverage@report:file_coverage()), gleam@dict:dict(binary(), binary()), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
read_sources_then_write_combined(Path, Files, Sources, Coverage_report) ->
    case Files of
        [] ->
            write_combined_page(Path, Sources, Coverage_report);

        [File_coverage | Rest] ->
            read_source_then_continue({combined_run, Path, Coverage_report}, dream_test@coverage@report:source_path(File_coverage), Rest, Sources)
    end.

-spec write_combined_html(gleam@option:option(binary()), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
-doc(~" Read every source file, then write the combined page. A source file that
 cannot be read stops the run before the page is written.").
write_combined_html(Path, Coverage_report) ->
    case Path of
        none ->
            {ok, Coverage_report};

        {some, File_path} ->
            read_sources_then_write_combined(File_path, dream_test@coverage@report:files(Coverage_report), maps:new(), Coverage_report)
    end.

-spec write_html_index(binary(), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_html_index(Directory, Coverage_report) ->
    Path = <<Directory/binary, "/index.html"/utf8>>,
    case dream_test_file_ffi:write_file(Path, dream_test@coverage@html:index(Coverage_report)) of
        {ok, nil} ->
            {ok, Coverage_report};

        {error, Error} ->
            {error, {html_write_failed, Path, Error}}
    end.

-spec write_source_page(html_run(), dream_test@coverage@report:file_coverage(), binary(), list(dream_test@coverage@report:file_coverage())) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_source_page(Run, File_coverage, Source, Rest) ->
    Path = <<<<(erlang:element(2, Run))/binary, "/"/utf8>>/binary, (dream_test@coverage@html:page_path(dream_test@coverage@report:source_path(File_coverage)))/binary>>,
    Page = dream_test@coverage@html:source_page(File_coverage, Source),
    case dream_test_file_ffi:write_file(Path, Page) of
        {ok, nil} ->
            write_html_pages(erlang:element(2, Run), Rest, erlang:element(3, Run));

        {error, Error} ->
            {error, {html_write_failed, Path, Error}}
    end.

-spec write_source_page_then_continue(html_run(), dream_test@coverage@report:file_coverage(), list(dream_test@coverage@report:file_coverage())) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_source_page_then_continue(Run, File_coverage, Rest) ->
    Source_path = dream_test@coverage@report:source_path(File_coverage),
    case dream_test_file_ffi:read_file(Source_path) of
        {ok, Source} ->
            write_source_page(Run, File_coverage, Source, Rest);

        {error, Error} ->
            {error, {html_source_read_failed, Source_path, Error}}
    end.

-spec write_html_pages(binary(), list(dream_test@coverage@report:file_coverage()), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_html_pages(Directory, Files, Coverage_report) ->
    case Files of
        [] ->
            write_html_index(Directory, Coverage_report);

        [File_coverage | Rest] ->
            write_source_page_then_continue({html_run, Directory, Coverage_report}, File_coverage, Rest)
    end.

-spec delete_then_write_html_pages(binary(), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
delete_then_write_html_pages(Directory, Coverage_report) ->
    case dream_test_coverage_ffi:delete_html_pages(<<Directory/binary, "/files"/utf8>>) of
        {ok, nil} ->
            write_html_pages(Directory, dream_test@coverage@report:files(Coverage_report), Coverage_report);

        {error, Error} ->
            {error, Error}
    end.

-spec write_html(gleam@option:option(binary()), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
-doc(~" Delete the pages of an earlier run, write a page per file, then the
 index. A source file that cannot be read stops the run before its page is
 written.").
write_html(Directory, Coverage_report) ->
    case Directory of
        none ->
            {ok, Coverage_report};

        {some, Path} ->
            delete_then_write_html_pages(Path, Coverage_report)
    end.

-spec write_html_then_combined(coverage_config(), dream_test@coverage@report:coverage_report()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
write_html_then_combined(Config, Coverage_report) ->
    case write_html(erlang:element(17, Config), Coverage_report) of
        {ok, _} ->
            write_combined_html(erlang:element(18, Config), Coverage_report);

        {error, Error} ->
            {error, Error}
    end.

-spec write_error(output(), binary(), dream_test@file:file_error()) -> coverage_error().
write_error(Output, Path, Error) ->
    case Output of
        lcov_output ->
            {lcov_write_failed, Path, Error};

        json_output ->
            {json_write_failed, Path, Error};

        cobertura_output ->
            {cobertura_write_failed, Path, Error};

        markdown_output ->
            {markdown_write_failed, Path, Error}
    end.

-spec set_when_given(dream_test@coverage@json_summary:options(), gleam@option:option(float()), fun((dream_test@coverage@json_summary:options(), float()) -> dream_test@coverage@json_summary:options())) -> dream_test@coverage@json_summary:options().
set_when_given(Options, Value, Set) ->
    case Value of
        {some, Percent} ->
            Set(Options, Percent);

        none ->
            Options
    end.

-spec json_summary_options(coverage_config()) -> dream_test@coverage@json_summary:options().
json_summary_options(Config) ->
    _pipe = dream_test@coverage@json_summary:options(),
    _pipe@1 = set_when_given(_pipe, erlang:element(5, Config), fun dream_test@coverage@json_summary:minimum_percent/2),
    set_when_given(_pipe@1, erlang:element(6, Config), fun dream_test@coverage@json_summary:minimum_percent_per_file/2).

-spec render_lcov_line(dream_test@coverage@report:line_coverage()) -> binary().
render_lcov_line(Line) ->
    <<<<<<<<"DA:"/utf8, (erlang:integer_to_binary(erlang:element(2, Line)))/binary>>/binary, ","/utf8>>/binary, (erlang:integer_to_binary(erlang:element(3, Line)))/binary>>/binary, "\n"/utf8>>.

-spec render_lcov_record(dream_test@coverage@report:file_coverage()) -> binary().
render_lcov_record(File) ->
    <<<<<<<<<<<<<<<<"TN:\nSF:"/utf8, (dream_test@coverage@report:source_path(File))/binary>>/binary, "\n"/utf8>>/binary, (erlang:list_to_binary(gleam@list:map(dream_test@coverage@report:lines(File), fun render_lcov_line/1)))/binary>>/binary, "LF:"/utf8>>/binary, (erlang:integer_to_binary(dream_test@coverage@report:executable_line_count(File)))/binary>>/binary, "\nLH:"/utf8>>/binary, (erlang:integer_to_binary(dream_test@coverage@report:hit_line_count(File)))/binary>>/binary, "\nend_of_record\n"/utf8>>.

-spec render_lcov(dream_test@coverage@report:coverage_report()) -> binary().
-doc(~" LCOV: per file `SF`, one `DA:line,calls` per executable line, `LF` (lines
 found), `LH` (lines hit) and `end_of_record`.").
render_lcov(Coverage_report) ->
    _pipe = Coverage_report,
    _pipe@1 = dream_test@coverage@report:files(_pipe),
    _pipe@2 = gleam@list:map(_pipe@1, fun render_lcov_record/1),
    erlang:list_to_binary(_pipe@2).

-spec render_output(output(), dream_test@coverage@report:coverage_report(), coverage_config()) -> binary().
render_output(Output, Coverage_report, Config) ->
    case Output of
        lcov_output ->
            render_lcov(Coverage_report);

        json_output ->
            dream_test@coverage@json_summary:render(Coverage_report, json_summary_options(Config));

        cobertura_output ->
            dream_test@coverage@cobertura:render(Coverage_report, dream_test_coverage_ffi:system_time_ms());

        markdown_output ->
            dream_test@coverage@markdown:render(Coverage_report)
    end.

-spec write_then_continue(output(), binary(), list({gleam@option:option(binary()), output()}), dream_test@coverage@report:coverage_report(), coverage_config()) -> {ok, nil} | {error, coverage_error()}.
write_then_continue(Output, Path, Rest, Coverage_report, Config) ->
    case dream_test_file_ffi:write_file(Path, render_output(Output, Coverage_report, Config)) of
        {ok, nil} ->
            write_outputs(Rest, Coverage_report, Config);

        {error, Error} ->
            {error, write_error(Output, Path, Error)}
    end.

-spec write_outputs(list({gleam@option:option(binary()), output()}), dream_test@coverage@report:coverage_report(), coverage_config()) -> {ok, nil} | {error, coverage_error()}.
write_outputs(Outputs, Coverage_report, Config) ->
    case Outputs of
        [] ->
            {ok, nil};

        [{none, _} | Rest] ->
            write_outputs(Rest, Coverage_report, Config);

        [{{some, Path}, Output} | Rest@1] ->
            write_then_continue(Output, Path, Rest@1, Coverage_report, Config)
    end.

-spec write_report(dream_test@coverage@report:coverage_report(), coverage_config()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
-doc(~" Write every file the settings ask for, in this order: LCOV, JSON,
 Cobertura, Markdown, the HTML directory, the combined HTML page. The
 first write that fails stops the run.").
write_report(Coverage_report, Config) ->
    Outputs = [{erlang:element(3, Config), lcov_output}, {erlang:element(14, Config), json_output}, {erlang:element(15, Config), cobertura_output}, {erlang:element(16, Config), markdown_output}],
    case write_outputs(Outputs, Coverage_report, Config) of
        {ok, nil} ->
            write_html_then_combined(Config, Coverage_report);

        {error, Error} ->
            {error, Error}
    end.

-spec marks_ignored_lines(file_marks()) -> gleam@dict:dict(integer(), binary()).
marks_ignored_lines(Marks) ->
    erlang:element(2, Marks).

-spec file_ignored_lines({ok, file_marks()} | {error, nil}) -> gleam@dict:dict(integer(), binary()).
-doc(~" The ignored lines of one file. A file that the source reader did not
 read has none.").
file_ignored_lines(File_marks) ->
    _pipe = File_marks,
    _pipe@1 = gleam@result:map(_pipe, fun marks_ignored_lines/1),
    gleam@result:unwrap(_pipe@1, maps:new()).

-spec ignored_range({integer(), integer(), binary()}) -> dream_test@coverage@report:ignored_range().
ignored_range(Range) ->
    {First, Last, Text} = Range,
    dream_test@coverage@report:ignored_range(First, Last, non_empty_text(Text)).

-spec merge_ignored_lines(list({integer(), binary()}), gleam@option:option({integer(), integer(), binary()}), list(dream_test@coverage@report:ignored_range())) -> list(dream_test@coverage@report:ignored_range()).
-doc(~" `open_range` is the first line, the last line and the text of the range
 that the next line can extend.").
merge_ignored_lines(Lines, Open_range, Ranges_reversed) ->
    case {Lines, Open_range} of
        {[], none} ->
            lists:reverse(Ranges_reversed);

        {[], {some, Range}} ->
            lists:reverse([ignored_range(Range) | Ranges_reversed]);

        {[{Line, Text} | Rest], none} ->
            merge_ignored_lines(Rest, {some, {Line, Line, Text}}, Ranges_reversed);

        {[{Line@1, Text@1} | Rest@1], {some, {First, Last, Open_text}}} when (Line@1 =:= (Last + 1)) andalso (Text@1 =:= Open_text) ->
            merge_ignored_lines(Rest@1, {some, {First, Line@1, Text@1}}, Ranges_reversed);

        {[{Line@2, Text@2} | Rest@2], {some, Range@1}} ->
            merge_ignored_lines(Rest@2, {some, {Line@2, Line@2, Text@2}}, [ignored_range(Range@1) | Ranges_reversed])
    end.

-spec compare_line_entries({integer(), binary()}, {integer(), binary()}) -> gleam@order:order().
compare_line_entries(Left, Right) ->
    gleam@int:compare(erlang:element(1, Left), erlang:element(1, Right)).

-spec ignored_ranges(gleam@dict:dict(integer(), binary())) -> list(dream_test@coverage@report:ignored_range()).
-doc(~" Consecutive ignored lines with the same marker text, as ranges.").
ignored_ranges(File_ignored_lines) ->
    _pipe = File_ignored_lines,
    _pipe@1 = maps:to_list(_pipe),
    _pipe@2 = gleam@list:sort(_pipe@1, fun compare_line_entries/2),
    merge_ignored_lines(_pipe@2, none, []).

-spec line_from_pair({integer(), integer()}) -> dream_test@coverage@report:line_coverage().
line_from_pair(Pair) ->
    {line_coverage, erlang:element(1, Pair), erlang:element(2, Pair)}.

-spec file_from_counts({binary(), gleam@dict:dict(integer(), integer())}) -> dream_test@coverage@report:file_coverage().
file_from_counts(Entry) ->
    {Source_path, File_counts} = Entry,
    dream_test@coverage@report:file(Source_path, gleam@list:map(maps:to_list(File_counts), fun line_from_pair/1)).

-spec files_from_counts(list({binary(), gleam@dict:dict(integer(), integer())}), gleam@dict:dict(binary(), file_marks()), list(dream_test@coverage@report:file_coverage())) -> list(dream_test@coverage@report:file_coverage()).
files_from_counts(Entries, Source_marks, Accumulated_reversed) ->
    case Entries of
        [] ->
            lists:reverse(Accumulated_reversed);

        [Entry | Rest] ->
            files_from_counts(Rest, Source_marks, [begin
                _pipe = file_from_counts(Entry),
                dream_test@coverage@report:add_ignored_ranges(_pipe, ignored_ranges(file_ignored_lines(gleam_stdlib:map_get(Source_marks, erlang:element(1, Entry)))))
            end | Accumulated_reversed])
    end.

-spec compare_paths({binary(), gleam@dict:dict(integer(), integer())}, {binary(), gleam@dict:dict(integer(), integer())}) -> gleam@order:order().
compare_paths(Left, Right) ->
    gleam@string:compare(erlang:element(1, Left), erlang:element(1, Right)).

-spec report_from_counts(gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())), gleam@dict:dict(binary(), file_marks())) -> dream_test@coverage@report:coverage_report().
report_from_counts(Counts, Source_marks) ->
    _pipe = Counts,
    _pipe@1 = maps:to_list(_pipe),
    _pipe@2 = gleam@list:sort(_pipe@1, fun compare_paths/2),
    _pipe@3 = files_from_counts(_pipe@2, Source_marks, []),
    dream_test@coverage@report:new(_pipe@3).

-spec without_ignored_lines(list({binary(), gleam@dict:dict(integer(), integer())}), gleam@dict:dict(binary(), file_marks()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())).
without_ignored_lines(Entries, Source_marks, Accumulated) ->
    case Entries of
        [] ->
            Accumulated;

        [{Source_path, File_counts} | Rest] ->
            File_ignored_lines = file_ignored_lines(gleam_stdlib:map_get(Source_marks, Source_path)),
            Kept_counts = gleam@dict:drop(File_counts, maps:keys(File_ignored_lines)),
            without_ignored_lines(Rest, Source_marks, gleam@dict:insert(Accumulated, Source_path, Kept_counts))
    end.

-spec ignore_then_write(gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())), coverage_session()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
-doc(~" Drop the ignored lines, then build the report and write the LCOV file.
 Files that only merged LCOV covers have their markers read here.").
ignore_then_write(Counts, Session) ->
    case add_source_marks(erlang:element(6, Session), maps:keys(Counts), erlang:element(10, erlang:element(2, Session))) of
        {ok, Source_marks} ->
            _pipe = Counts,
            _pipe@1 = maps:to_list(_pipe),
            _pipe@2 = without_ignored_lines(_pipe@1, Source_marks, maps:new()),
            _pipe@3 = report_from_counts(_pipe@2, Source_marks),
            _pipe@4 = dream_test@coverage@report:add_excluded_files(_pipe@3, erlang:element(5, Session)),
            _pipe@5 = dream_test@coverage@report:add_inexact_line_files(_pipe@4, erlang:element(7, Session)),
            write_report(_pipe@5, erlang:element(2, Session));

        {error, Error} ->
            {error, Error}
    end.

-spec excluded_file_path(dream_test@coverage@report:excluded_file()) -> binary().
excluded_file_path(Excluded) ->
    dream_test@coverage@report:excluded_source_path(Excluded).

-spec add_line_count(gleam@dict:dict(integer(), integer()), {integer(), integer()}) -> gleam@dict:dict(integer(), integer()).
add_line_count(File_counts, Line) ->
    {Line_number, Calls} = Line,
    Existing = case gleam_stdlib:map_get(File_counts, Line_number) of
        {ok, Existing@1} ->
            Existing@1;

        {error, nil} ->
            0
    end,
    gleam@dict:insert(File_counts, Line_number, Existing + Calls).

-spec add_line_counts(gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())), binary(), list({integer(), integer()})) -> gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())).
add_line_counts(Counts, Source_path, Lines) ->
    File_counts = case gleam_stdlib:map_get(Counts, Source_path) of
        {ok, Existing} ->
            Existing;

        {error, nil} ->
            maps:new()
    end,
    gleam@dict:insert(Counts, Source_path, gleam@list:fold(Lines, File_counts, fun add_line_count/2)).

-spec add_record_then_continue(lcov_record(), list(lcov_record()), binary(), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
add_record_then_continue(Record, Rest, Path, Counts) ->
    case dream_test_coverage_ffi:is_regular_file(erlang:element(2, Record)) of
        true ->
            add_records(Rest, Path, add_line_counts(Counts, erlang:element(2, Record), erlang:element(3, Record)));

        false ->
            {error, {lcov_source_not_found, Path, erlang:element(2, Record)}}
    end.

-spec add_records(list(lcov_record()), binary(), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
add_records(Records, Path, Counts) ->
    case Records of
        [] ->
            {ok, Counts};

        [Record | Rest] ->
            add_record_then_continue(Record, Rest, Path, Counts)
    end.

-spec malformed(lcov_position(), binary(), binary()) -> {ok, any()} | {error, coverage_error()}.
malformed(Position, Line, Problem) ->
    {error, {malformed_lcov, erlang:element(2, Position), erlang:element(3, Position), Line, Problem}}.

-spec starts_with_any(binary(), list(binary())) -> boolean().
starts_with_any(Line, Prefixes) ->
    case Prefixes of
        [] ->
            false;

        [Prefix | Rest] ->
            gleam_stdlib:string_starts_with(Line, Prefix) orelse starts_with_any(Line, Rest)
    end.

-spec da_numbers({ok, integer()} | {error, nil}, {ok, integer()} | {error, nil}) -> {ok, {integer(), integer()}} | {error, nil}.
da_numbers(Line_number, Calls) ->
    case {Line_number, Calls} of
        {{ok, Line_number@1}, {ok, Calls@1}} when (Line_number@1 >= 1) andalso (Calls@1 >= 0) ->
            {ok, {Line_number@1, Calls@1}};

        {_, _} ->
            {error, nil}
    end.

-spec parse_da_fields(list(binary())) -> {ok, {integer(), integer()}} | {error, nil}.
parse_da_fields(Fields) ->
    case Fields of
        [Line_number, Calls] ->
            da_numbers(gleam_stdlib:parse_int(Line_number), gleam_stdlib:parse_int(Calls));

        [Line_number@1, Calls@1, _] ->
            da_numbers(gleam_stdlib:parse_int(Line_number@1), gleam_stdlib:parse_int(Calls@1));

        _ ->
            {error, nil}
    end.

-spec parse_other_line(binary(), list(binary()), lcov_position(), gleam@option:option(lcov_record()), list(lcov_record())) -> {ok, list(lcov_record())} | {error, coverage_error()}.
parse_other_line(Line, Rest, Position, Open_record, Records_reversed) ->
    case starts_with_any(Line, [~"TN:", ~"LF:", ~"LH:", ~"FN:", ~"FNDA:", ~"FNF:", ~"FNH:", ~"BRDA:", ~"BRF:", ~"BRH:", ~"VER:"]) of
        true ->
            parse_lcov_lines(Rest, {lcov_position, erlang:element(2, Position), erlang:element(3, Position) + 1}, Open_record, Records_reversed);

        false ->
            malformed(Position, Line, ~"this is not an LCOV line; LCOV lines start with TN:, SF:, DA:, LF:, LH:, FN:, FNDA:, FNF:, FNH:, BRDA:, BRF:, BRH: or VER:, or are end_of_record.")
    end.

-spec parse_da_line(binary(), binary(), list(binary()), lcov_position(), lcov_record(), list(lcov_record())) -> {ok, list(lcov_record())} | {error, coverage_error()}.
parse_da_line(Fields, Line, Rest, Position, Record, Records_reversed) ->
    case parse_da_fields(gleam@string:split(Fields, ~",")) of
        {ok, Pair} ->
            parse_lcov_lines(Rest, {lcov_position, erlang:element(2, Position), erlang:element(3, Position) + 1}, {some, {lcov_record, erlang:element(2, Record), [Pair | erlang:element(3, Record)], erlang:element(4, Record), erlang:element(5, Record)}}, Records_reversed);

        {error, nil} ->
            malformed(Position, Line, ~"DA must be DA:line,count (with an optional checksum), where line is 1 or more and count is 0 or more.")
    end.

-spec parse_source_file_line(binary(), binary(), list(binary()), lcov_position(), list(lcov_record())) -> {ok, list(lcov_record())} | {error, coverage_error()}.
-doc(~" Start a record at an `SF` line. The path is normalised the way measured
 and excluded paths are, so the same file always has one key. An
 absolute path is an error: it cannot match a measured or an excluded
 path, which are relative, so its counts would escape `coverage.exclude`.").
parse_source_file_line(Source_path, Line, Rest, Position, Records_reversed) ->
    case filename:pathtype(Source_path) of
        relative ->
            parse_lcov_lines(Rest, {lcov_position, erlang:element(2, Position), erlang:element(3, Position) + 1}, {some, {lcov_record, normalise_path(Source_path), [], Position, Line}}, Records_reversed);

        absolute ->
            malformed(Position, Line, ~"the SF path is absolute. Write it relative to the project folder, as coverage writes it, so that it matches the measured and excluded files.");

        volumerelative ->
            malformed(Position, Line, ~"the SF path is absolute. Write it relative to the project folder, as coverage writes it, so that it matches the measured and excluded files.")
    end.

-spec parse_lcov_line(binary(), list(binary()), lcov_position(), gleam@option:option(lcov_record()), list(lcov_record())) -> {ok, list(lcov_record())} | {error, coverage_error()}.
parse_lcov_line(Line, Rest, Position, Open_record, Records_reversed) ->
    Next = {lcov_position, erlang:element(2, Position), erlang:element(3, Position) + 1},
    case {Line, Open_record} of
        {~"", _} ->
            parse_lcov_lines(Rest, Next, Open_record, Records_reversed);

        {<<"SF:"/utf8, Source_path/binary>>, none} when Source_path =/= ~"" ->
            parse_source_file_line(Source_path, Line, Rest, Position, Records_reversed);

        {<<"SF:"/utf8, _/binary>>, none} ->
            malformed(Position, Line, ~"SF must be followed by a source file path.");

        {<<"SF:"/utf8, _/binary>>, {some, _}} ->
            malformed(Position, Line, ~"a new SF record starts before the previous one ends with end_of_record.");

        {<<"DA:"/utf8, Fields/binary>>, {some, Record}} ->
            parse_da_line(Fields, Line, Rest, Position, Record, Records_reversed);

        {<<"DA:"/utf8, _/binary>>, none} ->
            malformed(Position, Line, ~"DA appears outside a record (no SF line before it).");

        {~"end_of_record", {some, Record@1}} ->
            parse_lcov_lines(Rest, Next, none, [Record@1 | Records_reversed]);

        {~"end_of_record", none} ->
            malformed(Position, Line, ~"end_of_record appears without an SF line before it.");

        {_, _} ->
            parse_other_line(Line, Rest, Position, Open_record, Records_reversed)
    end.

-spec parse_lcov_lines(list(binary()), lcov_position(), gleam@option:option(lcov_record()), list(lcov_record())) -> {ok, list(lcov_record())} | {error, coverage_error()}.
parse_lcov_lines(Lines, Position, Open_record, Records_reversed) ->
    case {Lines, Open_record} of
        {[], none} ->
            {ok, lists:reverse(Records_reversed)};

        {[], {some, Record}} ->
            malformed(erlang:element(4, Record), erlang:element(5, Record), ~"this record never ends; every SF record must end with end_of_record.");

        {[Line | Rest], _} ->
            parse_lcov_line(gleam@string:trim_end(Line), Rest, Position, Open_record, Records_reversed)
    end.

-spec read_lcov_records(binary()) -> {ok, list(lcov_record())} | {error, coverage_error()}.
read_lcov_records(Path) ->
    case dream_test_file_ffi:read_file(Path) of
        {ok, Text} ->
            parse_lcov_lines(gleam@string:split(Text, ~"\n"), {lcov_position, Path, 1}, none, []);

        {error, Error} ->
            {error, {lcov_read_failed, Path, Error}}
    end.

-spec merge_records_then_files(list(lcov_record()), binary(), list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_records_then_files(Records, Path, Rest, Counts) ->
    case add_records(Records, Path, Counts) of
        {ok, Merged} ->
            merge_lcov_files(Rest, Merged);

        {error, Error} ->
            {error, Error}
    end.

-spec merge_lcov_file_then_continue(binary(), list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_lcov_file_then_continue(Path, Rest, Counts) ->
    case read_lcov_records(Path) of
        {ok, Records} ->
            merge_records_then_files(Records, Path, Rest, Counts);

        {error, Error} ->
            {error, Error}
    end.

-spec merge_lcov_files(list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_lcov_files(Paths, Counts) ->
    case Paths of
        [] ->
            {ok, Counts};

        [Path | Rest] ->
            merge_lcov_file_then_continue(Path, Rest, Counts)
    end.

-spec merge_files_then_patterns(list(binary()), list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_files_then_patterns(Paths, Patterns, Counts) ->
    case merge_lcov_files(Paths, Counts) of
        {ok, Merged} ->
            merge_patterns(Patterns, Merged);

        {error, Error} ->
            {error, Error}
    end.

-spec merge_pattern_then_continue(binary(), list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_pattern_then_continue(Pattern, Rest, Counts) ->
    case dream_test_coverage_ffi:match_files(Pattern) of
        [] ->
            {error, {no_lcov_files_matched, Pattern}};

        Paths ->
            merge_files_then_patterns(Paths, Rest, Counts)
    end.

-spec merge_patterns(list(binary()), gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))) -> {ok, gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer()))} | {error, coverage_error()}.
merge_patterns(Patterns, Counts) ->
    case Patterns of
        [] ->
            {ok, Counts};

        [Pattern | Rest] ->
            merge_pattern_then_continue(Pattern, Rest, Counts)
    end.

-spec line_pair(dream_test@coverage@report:line_coverage()) -> {integer(), integer()}.
line_pair(Line) ->
    {erlang:element(2, Line), erlang:element(3, Line)}.

-spec add_file_counts(gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())), dream_test@coverage@report:file_coverage()) -> gleam@dict:dict(binary(), gleam@dict:dict(integer(), integer())).
add_file_counts(Counts, File) ->
    add_line_counts(Counts, dream_test@coverage@report:source_path(File), gleam@list:map(dream_test@coverage@report:lines(File), fun line_pair/1)).

-spec merge_then_write(list(dream_test@coverage@report:file_coverage()), coverage_session()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
merge_then_write(Files, Session) ->
    Counts = gleam@list:fold(Files, maps:new(), fun add_file_counts/2),
    case merge_patterns(erlang:element(7, erlang:element(2, Session)), Counts) of
        {ok, Merged} ->
            _pipe = Merged,
            _pipe@1 = gleam@dict:drop(_pipe, gleam@list:map(erlang:element(5, Session), fun excluded_file_path/1)),
            ignore_then_write(_pipe@1, Session);

        {error, Error} ->
            {error, Error}
    end.

-spec finish(coverage_session()) -> {ok, dream_test@coverage@report:coverage_report()} | {error, coverage_error()}.
-doc(~" Read the line counts, build the report, and write the LCOV file.

 Call this after the code you want to measure has run. `runner.coverage`
 does this for you.

 ## Parameters

 - `session`: the session that `coverage.start` returned

 ## Returns

 - `Ok(CoverageReport)` with one file per measured module (plus any file
   from `coverage.merge_lcov` that is not excluded), sorted by path. Each
   file holds its ignored line ranges with their reasons, and the report
   holds the excluded files with their patterns and reasons
   (`report.ignored_ranges`, `report.excluded_files`).
 - `Error(CoverageError)` when `finish` already ran for this session (or
   the process that called `coverage.start` ended and another run took
   one of its modules), a
   module lost its line counters during the run, an LCOV file to
   merge cannot be read, a file that only merged LCOV covers has a bad
   ignore marker (or, with `coverage.require_exclusion_reasons`, a marker
   without a reason), the LCOV, JSON, Cobertura or Markdown file cannot
   be written, or a source file or a page of the HTML report cannot be
   read or written. The files are written in that order, and the first
   failure stops the run.

 ## Example

 ### Finish coverage after the tests run <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/finish.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import app/cart
 import dream_test/coverage
 import dream_test/coverage/report.{type CoverageReport}

 pub fn measure_my_tests() -> #(Bool, CoverageReport) {
   let assert Ok(session) = coverage.start(coverage.new())
   let tests_passed = run_my_tests()
   let assert Ok(coverage_report) = coverage.finish(session)
   #(tests_passed, coverage_report)
 }

 fn run_my_tests() -> Bool {
   cart.total([10, 20]) == 30
 }
 ```").
finish(Session) ->
    case dream_test_coverage_ffi:stop_measuring(erlang:element(3, Session), erlang:element(4, Session)) of
        {ok, Files} ->
            merge_then_write(gleam@list:map(Files, fun file_coverage/1), Session);

        {error, Error} ->
            {error, Error}
    end.

-spec check_counts_against_minimum(integer(), integer(), integer()) -> {ok, nil} | {error, coverage_error()}.
check_counts_against_minimum(Hit, Total, Minimum_tenths) ->
    case (Hit * 1000) >= (Minimum_tenths * Total) of
        true ->
            {ok, nil};

        false ->
            {error, {below_minimum_percent, Hit, Total, erlang:float(Minimum_tenths) / 10.0, ((Minimum_tenths * Total) + 999) div 1000}}
    end.

-spec check_minimum(coverage_config(), dream_test@coverage@report:coverage_report()) -> {ok, nil} | {error, coverage_error()}.
-doc(~" Check total coverage against `coverage.minimum_percent`.

 Passes when no minimum is set, when there are no executable lines, or
 when `hit / total` is equal to the minimum or above it. The comparison is
 exact and uses the minimum rounded to one decimal place.

 ## Parameters

 - `config`: the settings that hold the minimum
 - `report`: the report to check

 ## Returns

 - `Ok(Nil)` when coverage meets the minimum
 - `Error(BelowMinimumPercent(..))` when it does not
 - `Error(InvalidMinimumPercent(..))` when the minimum is not from 0.0 to
   100.0

 ## Example

 ### Check the total against 80 percent <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/check_minimum.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageError}
 import dream_test/coverage/report.{type CoverageReport}

 pub fn check_total_against_eighty_percent(
   coverage_report: CoverageReport,
 ) -> Result(Nil, CoverageError) {
   coverage.new()
   |> coverage.minimum_percent(80.0)
   |> coverage.check_minimum(coverage_report)
   // -> Error(BelowMinimumPercent(hit: 1567, total: 2230,
   //      minimum_percent: 80.0, lines_needed: 1784))
 }
 ```").
check_minimum(Config, Coverage_report) ->
    case {erlang:element(5, Config), validate_minimum_percent(erlang:element(5, Config))} of
        {none, _} ->
            {ok, nil};

        {_, {error, Error}} ->
            {error, Error};

        {{some, Minimum}, {ok, nil}} ->
            check_counts_against_minimum(dream_test@coverage@report:total_hit_line_count(Coverage_report), dream_test@coverage@report:total_executable_line_count(Coverage_report), erlang:round(Minimum * 10.0))
    end.

-spec add_if_below_minimum(list(file_below_minimum()), dream_test@coverage@report:file_coverage(), integer()) -> list(file_below_minimum()).
add_if_below_minimum(Below_reversed, File, Minimum_tenths) ->
    Hit = dream_test@coverage@report:hit_line_count(File),
    Total = dream_test@coverage@report:executable_line_count(File),
    case (Hit * 1000) >= (Minimum_tenths * Total) of
        true ->
            Below_reversed;

        false ->
            [{file_below_minimum, dream_test@coverage@report:source_path(File), Hit, Total, ((Minimum_tenths * Total) + 999) div 1000} | Below_reversed]
    end.

-spec compare_file_paths(file_below_minimum(), file_below_minimum()) -> gleam@order:order().
compare_file_paths(Left, Right) ->
    gleam@string:compare(erlang:element(2, Left), erlang:element(2, Right)).

-spec files_below_minimum(list(dream_test@coverage@report:file_coverage()), integer(), list(file_below_minimum())) -> {ok, nil} | {error, coverage_error()}.
files_below_minimum(Files, Minimum_tenths, Below_reversed) ->
    case {Files, Below_reversed} of
        {[], []} ->
            {ok, nil};

        {[], _} ->
            {error, {files_below_minimum_percent, erlang:float(Minimum_tenths) / 10.0, gleam@list:sort(lists:reverse(Below_reversed), fun compare_file_paths/2)}};

        {[File | Rest], _} ->
            files_below_minimum(Rest, Minimum_tenths, add_if_below_minimum(Below_reversed, File, Minimum_tenths))
    end.

-spec check_minimum_per_file(coverage_config(), dream_test@coverage@report:coverage_report()) -> {ok, nil} | {error, coverage_error()}.
-doc(~" Check each file against `coverage.minimum_percent_per_file`.

 Passes when no per-file minimum is set, or when every file in the report
 is equal to the minimum or above it. A file with no executable lines
 passes. Excluded files are not in the report, so they pass too. The
 comparison is exact and uses the minimum rounded to one decimal place,
 the same as `coverage.check_minimum`.

 ## Parameters

 - `config`: the settings that hold the per-file minimum
 - `report`: the report to check

 ## Returns

 - `Ok(Nil)` when every file meets the minimum
 - `Error(FilesBelowMinimumPercent(..))` with every file below it, sorted
   by path
 - `Error(InvalidMinimumPercentPerFile(..))` when the minimum is not from
   0.0 to 100.0

 ## Example

 ### Check each file against 50 percent <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/check_minimum_per_file.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type CoverageError}
 import dream_test/coverage/report.{type CoverageReport}

 pub fn check_each_file_against_fifty_percent(
   coverage_report: CoverageReport,
 ) -> Result(Nil, CoverageError) {
   coverage.new()
   |> coverage.minimum_percent_per_file(50.0)
   |> coverage.check_minimum_per_file(coverage_report)
   // -> Error(FilesBelowMinimumPercent(minimum_percent: 50.0, files: [
   //      coverage.file_below_minimum(source_path: \"src/app/cart.gleam\",
   //        hit: 3, total: 10, lines_needed: 5),
   //    ]))
 }
 ```").
check_minimum_per_file(Config, Coverage_report) ->
    case {erlang:element(6, Config), validate_minimum_percent_per_file(erlang:element(6, Config))} of
        {none, _} ->
            {ok, nil};

        {_, {error, Error}} ->
            {error, Error};

        {{some, Minimum}, {ok, nil}} ->
            files_below_minimum(dream_test@coverage@report:files(Coverage_report), erlang:round(Minimum * 10.0), [])
    end.

-spec file_below_minimum(binary(), integer(), integer(), integer()) -> file_below_minimum().
-doc(~" Build a file below the per-file minimum.

 Use it to build an expected `FilesBelowMinimumPercent` error yourself, for
 example to test your own output. `coverage.check_minimum_per_file` builds
 these for you.

 ## Parameters

 - `source_path`: the source file, as in the report
 - `hit`: executable lines that ran
 - `total`: executable lines
 - `lines_needed`: how many lines must run to reach the minimum

 ## Returns

 The file below the minimum.

 ## Example

 ### Build a file below the minimum <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/file_below_minimum.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage.{type FileBelowMinimum}

 pub fn cart_below_minimum() -> FileBelowMinimum {
   coverage.file_below_minimum(
     source_path: \"src/app/cart.gleam\",
     hit: 3,
     total: 10,
     lines_needed: 5,
   )
 }
 ```").
file_below_minimum(Source_path, Hit, Total, Lines_needed) ->
    {file_below_minimum, Source_path, Hit, Total, Lines_needed}.

-spec below_minimum_source_path(file_below_minimum()) -> binary().
-doc(~" The source file of a file below the per-file minimum, as in the report.

 ## Example

 ### Read the source path <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/below_minimum_source_path.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn cart_source_path() -> String {
   coverage.file_below_minimum(
     source_path: \"src/app/cart.gleam\",
     hit: 3,
     total: 10,
     lines_needed: 5,
   )
   |> coverage.below_minimum_source_path()
   // -> \"src/app/cart.gleam\"
 }
 ```").
below_minimum_source_path(File) ->
    erlang:element(2, File).

-spec below_minimum_hit(file_below_minimum()) -> integer().
-doc(~" The executable lines that ran in a file below the per-file minimum.

 ## Example

 ### Read the lines that ran <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/below_minimum_hit.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn cart_hit_lines() -> Int {
   coverage.file_below_minimum(
     source_path: \"src/app/cart.gleam\",
     hit: 3,
     total: 10,
     lines_needed: 5,
   )
   |> coverage.below_minimum_hit()
   // -> 3
 }
 ```").
below_minimum_hit(File) ->
    erlang:element(3, File).

-spec below_minimum_total(file_below_minimum()) -> integer().
-doc(~" The executable lines of a file below the per-file minimum.

 ## Example

 ### Read the executable lines <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/below_minimum_total.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn cart_total_lines() -> Int {
   coverage.file_below_minimum(
     source_path: \"src/app/cart.gleam\",
     hit: 3,
     total: 10,
     lines_needed: 5,
   )
   |> coverage.below_minimum_total()
   // -> 10
 }
 ```").
below_minimum_total(File) ->
    erlang:element(4, File).

-spec below_minimum_lines_needed(file_below_minimum()) -> integer().
-doc(~" How many lines must run in a file below the per-file minimum to reach it.

 This is the full count, not the count of more lines: subtract
 `below_minimum_hit` to get the lines still to cover.

 ## Example

 ### Read the lines needed <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/coverage/below_minimum_lines_needed.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/coverage

 pub fn cart_lines_needed() -> Int {
   coverage.file_below_minimum(
     source_path: \"src/app/cart.gleam\",
     hit: 3,
     total: 10,
     lines_needed: 5,
   )
   |> coverage.below_minimum_lines_needed()
   // -> 5
 }
 ```").
below_minimum_lines_needed(File) ->
    erlang:element(5, File).

