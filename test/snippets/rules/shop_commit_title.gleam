import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
  set_scopes, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 1 of the commit rules of a shop: the form of the title.
pub fn get_shop_title_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
}
