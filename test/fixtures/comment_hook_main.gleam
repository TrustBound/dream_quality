//// The program that the commit-msg hook of `fixtures/comment_hooks`
//// starts: the command with the title and the sections of the messages of
//// a shop, in the folder of the hook. The variable HEADINGS, split at `|`,
//// replaces the headings `## Why` and `## What`.

import dream_quality/command.{run_command_line}
import dream_quality/rules/git.{
  NeedsScope, commit_sections, commit_title, create_template, create_title_form,
}
import dream_quality/standards.{add_rule, create_standards, set_root}

/// Runs the command over the arguments of the BEAM, as `message <file>`.
pub fn main() -> Nil {
  create_standards()
  |> add_rule(
    commit_title(create_title_form(
      types: ["feat", "fix", "docs"],
      scope: NeedsScope,
    )),
  )
  |> add_rule(commit_sections(create_template(headings: get_wanted_headings())))
  |> set_root(".")
  |> run_command_line
}

fn get_wanted_headings() -> List(String) {
  case get_headings() {
    [] -> ["## Why", "## What"]
    headings -> headings
  }
}

@external(erlang, "comment_hooks_ffi", "get_headings")
fn get_headings() -> List(String)
