import dream_quality.{
  create_checked_comments, create_comments, get_comment_lines, is_removed_by_git,
}

/// The comment lines of a message in a test of a rule, which Git removes.
pub fn get_removed_comments() -> #(List(String), Bool) {
  let comments =
    create_comments(["# Please enter the commit message."], removed: True)
  #(get_comment_lines(comments), is_removed_by_git(comments))
}

/// Comment lines whose removal the tool finds out only when a rule asks.
/// Here the check gives the answer that it is handed.
pub fn is_removal_checked(answer: Bool) -> Bool {
  create_checked_comments(["# On branch main"], check: fn() { answer })
  |> is_removed_by_git
}
