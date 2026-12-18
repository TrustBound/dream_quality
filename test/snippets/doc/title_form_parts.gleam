import dream_quality/rules/git.{
  type BreakingMark, type FirstLetter, type LetterCase, type Scope,
  type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
  create_title_form, get_breaking_mark, get_first_letter, get_scope,
  get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
  set_first_letter, set_scope_patterns, set_scopes, set_type_case,
}

/// The titles of a team: the type in any case, a scope of the list or of
/// the form `issue-{digits}`, no mark `!`, and a capital first letter.
pub fn create_team_title_form() -> TitleForm {
  create_title_form(types: ["feat", "fix"], scope: OptionalScope)
  |> set_type_case(AnyCase)
  |> set_scopes(["cart", "pay"])
  |> set_scope_patterns(["issue-{digits}"])
  |> set_breaking_mark(MarkForbidden)
  |> set_first_letter(UpperLetter)
}

/// The types of the form, and their case.
pub fn get_team_types() -> #(List(String), LetterCase) {
  let form = create_team_title_form()
  #(get_types(form), get_type_case(form))
}

/// The scope of the form, its list and its patterns.
pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
  let form = create_team_title_form()
  #(get_scope(form), get_scopes(form), get_scope_patterns(form))
}

/// The mark `!` and the first letter of the form.
pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
  let form = create_team_title_form()
  #(get_breaking_mark(form), get_first_letter(form))
}
