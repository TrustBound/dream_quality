import dream_quality.{
  type Rule, ByReader, create_rule, get_reader_fix, get_reader_good,
  get_reader_steps, is_reader_check, set_include,
}
import dream_quality/standards.{
  type ChecklistMoment, type Standards, AtEachCommit, add_rule, create_standards,
  get_checklist_moment, get_checklist_template, set_checklist_moment,
  set_checklist_template,
}

/// An item of the checklist. No tool can prove that a comment is true, so
/// a person or an agent does the steps, and ticks the box.
pub fn comments_are_true() -> Rule {
  create_rule(
    name: "Docs.CommentsAreTrue",
    description: "Comments say what the code does.",
    check: ByReader(
      steps: [
        "Open each function that you changed, and read its comment next to its body.",
        "For each thing that the comment states, find the line that does it.",
      ],
      good: "Each statement has a line that does it.",
      fix: "Correct the comment. If the code is wrong, correct the code.",
    ),
  )
  |> set_include(["src/**"])
}

/// The team asks for the checklist at each commit, and not in the pull
/// request.
pub fn ask_at_each_commit() -> Standards {
  create_standards()
  |> add_rule(comments_are_true())
  |> set_checklist_moment(AtEachCommit)
}

/// The moment of the checklist of `ask_at_each_commit`: AtEachCommit.
pub fn get_moment() -> ChecklistMoment {
  get_checklist_moment(ask_at_each_commit())
}

/// The template of a pull request that holds the checklist:
/// docs/pull_request_template.md.
pub fn get_template() -> String {
  create_standards()
  |> set_checklist_template("docs/pull_request_template.md")
  |> get_checklist_template
}

/// True: a reader checks the rule.
pub fn is_checked_by_reader() -> Bool {
  is_reader_check(comments_are_true())
}

/// The two steps of the rule.
pub fn get_steps() -> List(String) {
  get_reader_steps(comments_are_true())
}

/// What a reader finds when the code is right, and what to do when it is
/// not.
pub fn get_answers() -> #(String, String) {
  #(get_reader_good(comments_are_true()), get_reader_fix(comments_are_true()))
}
