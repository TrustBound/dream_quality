//// A stand-in for `ps`, in front of the PATH of a test BEAM, so that the
//// check of the cleanup meets a Git process above the tool, and each way
//// that `ps` can fail, through the public command `message`. The variable
//// STAND_IN_PS picks the answer.

import simplifile.{create_directory_all, set_permissions_octal, write}

/// The answers that the stand-in can give.
pub type Answer {
  /// Git is the grandparent of the tool, and its arguments hold no
  /// `--cleanup`.
  GitAbove
  /// Git is above the tool, and its arguments hold `--cleanup=verbatim`.
  GitWithCleanup
  /// Git is above the tool, and `ps` gives no arguments for it.
  GitWithNoArguments
  /// Git is above the tool, and `ps` fails when it asks for the arguments.
  GitArgumentsFail
  /// `ps` fails when it asks for the table.
  TableFails
  /// The table has lines with no parent or no program.
  JunkTable
  /// Git is eleven steps above the tool, past the steps that the check
  /// walks, with a shell at each step below it.
  GitPastSteps
}

/// Saves the stand-in in `folder`, and gives the variables of the BEAM:
/// the PATH with the folder in front, and the answer.
pub fn save_ps_stand_in(
  folder: String,
  answer: Answer,
) -> List(#(String, String)) {
  let assert Ok(Nil) = create_directory_all(folder)
  let path = folder <> "/ps"
  let assert Ok(Nil) = write(path, script)
  let assert Ok(Nil) = set_permissions_octal(path, 0o755)
  [
    #("PATH", folder <> ":" <> get_path()),
    #("STAND_IN_PS", format_answer(answer)),
  ]
}

fn format_answer(answer: Answer) -> String {
  case answer {
    GitAbove -> "git"
    GitWithCleanup -> "git-cleanup"
    GitWithNoArguments -> "git-empty"
    GitArgumentsFail -> "git-args-fail"
    TableFails -> "fail"
    JunkTable -> "junk"
    GitPastSteps -> "git-far"
  }
}

/// `env` runs the stand-in in place of itself. Its parent is the BEAM, or
/// the helper that the BEAM starts programs with, so the table puts both
/// below the same shell.
const script =
  "#!/bin/sh
helper=$PPID
beam=$(/bin/ps -o ppid= -p \"$helper\" | tr -d ' ')
case \"$*\" in
  *args=*)
    case \"$STAND_IN_PS\" in
      git-cleanup) echo 'git commit --cleanup=verbatim -m keep' ;;
      git-empty) echo '' ;;
      git-args-fail) exit 1 ;;
      *) echo 'git commit -m keep the total' ;;
    esac
    ;;
  *)
    case \"$STAND_IN_PS\" in
      fail) exit 1 ;;
      junk)
        echo 'one'
        echo \"$helper 900 \"
        echo \"$beam 900 \"
        ;;
      git-far)
        echo \"$helper 900 erl_child_setup\"
        echo \"$beam 900 /opt/erlang/bin/beam.smp\"
        for step in 0 1 2 3 4 5 6 7 8; do
          echo \"90$step 90$((step + 1)) /bin/sh\"
        done
        echo '909 910 /bin/sh'
        echo '910 1 /usr/bin/git'
        ;;
      *)
        echo \"$helper 900 erl_child_setup\"
        echo \"$beam 900 /opt/erlang/bin/beam.smp\"
        echo '900 901 /bin/sh'
        echo '901 1 /usr/bin/git'
        ;;
    esac
    ;;
esac
"

@external(erlang, "stand_in_ps_ffi", "get_path")
fn get_path() -> String
