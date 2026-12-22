//// A stand-in for `git`, in front of the PATH of a test BEAM. It writes
//// the arguments of each call in a log, then runs the real Git. So a test
//// sees how often the tool asks Git for its variables.

import fixtures/packages.{get_current_directory}
import gleam/int.{to_string}
import gleam/list.{filter, length}
import gleam/string.{split}
import simplifile.{
  create_directory_all, delete, read, set_permissions_octal, write,
}

/// Saves the stand-in in `folder`, and gives the variables of the BEAM:
/// the PATH with the folder in front, and the path of the log. With
/// `empty_first`, the stand-in gives an empty answer to the first question
/// about the variables, as when Git is not there.
pub fn save_git_stand_in(
  folder: String,
  empty_first empty_first: Bool,
) -> List(#(String, String)) {
  let assert Ok(Nil) = create_directory_all(folder)
  let path = folder <> "/git"
  let assert Ok(Nil) = write(path, script)
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  // The log of an earlier run starts empty, with no mark of an answer.
  let assert Ok(Nil) = write(get_log(folder), "")
  let _ = delete(get_log(folder) <> ".empty")
  [
    #("PATH", get_current_directory() <> "/" <> folder <> ":" <> get_path()),
    #("STAND_IN_GIT_LOG", get_log(folder)),
    #("STAND_IN_GIT_EMPTY_FIRST", format_empty_first(empty_first)),
  ]
}

/// The calls in the log of the stand-in, as
/// `questions: <count>, other calls: <more than one or not>`. A run that
/// calls Git only once proves nothing about the questions, so the text
/// says whether Git ran more than once for other things.
pub fn load_git_questions(folder: String) -> String {
  let assert Ok(log) = read(get_log(folder))
  let calls = filter(split(log, "\n"), is_call)
  let questions = length(filter(calls, is_question))
  let others = length(calls) - questions
  "questions: "
  <> to_string(questions)
  <> ", other calls: "
  <> format_others(others)
}

fn get_log(folder: String) -> String {
  get_current_directory() <> "/" <> folder <> "/calls.log"
}

fn is_call(line: String) -> Bool {
  line != ""
}

fn is_question(line: String) -> Bool {
  line == "rev-parse --local-env-vars"
}

fn format_others(count: Int) -> String {
  case count > 1 {
    True -> "more than one"
    False -> "one or none"
  }
}

fn format_empty_first(empty_first: Bool) -> String {
  case empty_first {
    True -> "yes"
    False -> "no"
  }
}

/// `env` runs the stand-in in place of Git. It takes its own folder out
/// of the PATH, so the real Git runs.
const script =
  "#!/bin/sh
printf '%s\\n' \"$*\" >> \"$STAND_IN_GIT_LOG\"
case \"$STAND_IN_GIT_FAILURE:$*\" in
  branch:*'rev-parse --abbrev-ref HEAD'|merge:*'rev-parse --path-format=absolute --git-path MERGE_HEAD')
    echo 'fixture could not read repository state' >&2
    exit 128 ;;
esac
if [ \"$*\" = 'rev-parse --local-env-vars' ] && [ \"$STAND_IN_GIT_EMPTY_FIRST\" = yes ] && [ ! -e \"$STAND_IN_GIT_LOG.empty\" ]; then
  : > \"$STAND_IN_GIT_LOG.empty\"
  exit 0
fi
here=$(cd \"$(dirname \"$0\")\" && pwd)
rest=$(printf '%s' \"$PATH\" | tr ':' '\\n' | grep -vx \"$here\" | paste -sd: -)
PATH=$rest exec git \"$@\"
"

@external(erlang, "stand_in_ps_ffi", "get_path")
fn get_path() -> String
