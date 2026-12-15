-module(dream_test@reporters@types).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export_type([bdd_output_mode/0, bdd_reporter_config/0, json_reporter_config/0, results_reporter/0]).
-moduledoc(~" Configuration types of the results reporters.

 `runner.results_reporters(...)` takes a list of `ResultsReporter`
 values. Each one formats the run report once, at the end of the run.
 The live progress bar has its own event type,
 `dream_test/reporters/progress.ProgressEvent`.").

-type bdd_output_mode() :: bdd_full | bdd_failures_only | bdd_summary_only.

-type bdd_reporter_config() :: {bdd_reporter_config, boolean(), bdd_output_mode()}.

-type json_reporter_config() :: {json_reporter_config, boolean()}.

-type results_reporter() :: {bdd, bdd_reporter_config()} | {json, json_reporter_config()} | {custom, fun((dream_test@types:run_report()) -> binary())}.

