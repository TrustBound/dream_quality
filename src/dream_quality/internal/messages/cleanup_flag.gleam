//// Whether the Git command that started the `commit-msg` hook can have
//// changed the cleanup of the message. `git commit --cleanup=verbatim`
//// sets no variable and no setting that the hook can read: only the
//// arguments of the Git process show it. `ps` gives them with spaces
//// between them, so a message given with `-m` can hold the same word. The
//// answer is certain only when no word starts with `--cl`, the start of
//// each form of `--cleanup`.
////
//// Settings that Git got from `git -c` or from GIT_CONFIG_COUNT can change
//// the cleanup or the sign of comments, and the programs that the tool
//// starts do not see them. So the answer is not certain then either, and
//// the tool starts no `ps`.

import gleam/dict.{type Dict, get, insert, new}
import gleam/list.{any, filter_map, fold, last}
import gleam/result.{replace_error, try}
import gleam/string.{replace, split, split_once, starts_with, trim, trim_start}

/// The most processes between the tool and Git: the hook script, a
/// `gleam` or `erl` that starts the tool, and some shells.
const most_steps = 8

/// What the tool finds about the cleanup of the commit.
pub type CleanupFlag {
  /// The arguments of Git have no word that starts with `--cl`.
  NoCleanupFlag
  /// A word of the arguments of Git starts with `--cl`.
  CleanupFlagGiven
  /// The tool cannot tell, for the reason.
  CleanupUnknown(reason: UnknownCleanup)
}

/// Why the tool cannot tell whether the command of Git changed the
/// cleanup.
pub type UnknownCleanup {
  /// Git got settings from its command line or its environment, which the
  /// programs of the tool do not see.
  GitSettingsGiven
  /// `ps` did not give the table of the processes.
  ProcessTableUnread
  /// No Git process is above the tool within `most_steps`.
  GitNotFound
  /// `ps` did not give the arguments of the Git process.
  ArgumentsUnread
}

/// One process of the table of `ps`.
type Process {
  Process(parent: String, program: String)
}

/// Looks at the Git process above the tool, and at its arguments, unless
/// Git got settings that the tool cannot see.
pub fn load_cleanup_flag() -> CleanupFlag {
  case has_given_git_settings() {
    True -> CleanupUnknown(GitSettingsGiven)
    False -> load_flag_of_git()
  }
}

fn load_flag_of_git() -> CleanupFlag {
  let flag = {
    use table <- try(read_processes() |> replace_error(ProcessTableUnread))
    use git <- try(
      find_git(table, from: get_own_id(), steps: most_steps)
      |> replace_error(GitNotFound),
    )
    use arguments <- try(
      run_ps_arguments(git) |> replace_error(ArgumentsUnread),
    )
    Ok(get_flag(arguments))
  }
  case flag {
    Ok(flag) -> flag
    Error(reason) -> CleanupUnknown(reason)
  }
}

fn get_flag(arguments: String) -> CleanupFlag {
  case any(split_words(arguments), starts_with(_, "--cl")) {
    True -> CleanupFlagGiven
    False -> NoCleanupFlag
  }
}

/// The id, the parent and the program of each process. The program is the
/// last column, so a path with a space stays whole.
fn read_processes() -> Result(Dict(String, Process), Nil) {
  case
    run_program(
      "ps",
      arguments: ["-A", "-o", "pid=", "-o", "ppid=", "-o", "comm="],
      folder: ".",
    )
  {
    #(0, output) ->
      Ok(fold(
        filter_map(split(output, "\n"), parse_process),
        new(),
        add_process,
      ))
    #(_status, _output) -> Error(Nil)
  }
}

fn add_process(
  table: Dict(String, Process),
  entry: #(String, Process),
) -> Dict(String, Process) {
  insert(table, entry.0, entry.1)
}

/// A line such as `  412   98 /usr/bin/git`.
fn parse_process(line: String) -> Result(#(String, Process), Nil) {
  use #(id, rest) <- try(split_once(trim_start(line), " "))
  use #(parent, program) <- try(split_once(trim_start(rest), " "))
  case trim(program) {
    "" -> Error(Nil)
    program -> Ok(#(id, Process(parent:, program:)))
  }
}

/// The first process above `from` whose program has the name `git`.
fn find_git(
  table: Dict(String, Process),
  from id: String,
  steps steps: Int,
) -> Result(String, Nil) {
  use process <- try(get(table, id))
  use parent <- try(get(table, process.parent))
  get_git_above(table, process:, parent:, steps:)
}

/// The parent when it is Git, or else Git further up, at most `steps`
/// steps.
fn get_git_above(
  table: Dict(String, Process),
  process process: Process,
  parent parent: Process,
  steps steps: Int,
) -> Result(String, Nil) {
  case get_program_name(parent.program) == Ok("git"), steps > 1 {
    True, _ -> Ok(process.parent)
    False, True -> find_git(table, from: process.parent, steps: steps - 1)
    False, False -> Error(Nil)
  }
}

/// The last part of the path of a program.
fn get_program_name(program: String) -> Result(String, Nil) {
  last(split(program, "/"))
}

fn run_ps_arguments(id: String) -> Result(String, Nil) {
  case
    run_program("ps", arguments: ["-ww", "-o", "args=", "-p", id], folder: ".")
  {
    #(0, output) -> validate_output_text(trim(output))
    #(_status, _output) -> Error(Nil)
  }
}

fn validate_output_text(text: String) -> Result(String, Nil) {
  case text {
    "" -> Error(Nil)
    _ -> Ok(text)
  }
}

fn split_words(text: String) -> List(String) {
  text |> replace("\t", " ") |> split(" ")
}

@external(erlang, "dream_quality_processes", "has_given_git_settings")
fn has_given_git_settings() -> Bool

@external(erlang, "dream_quality_processes", "get_own_id")
fn get_own_id() -> String

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
