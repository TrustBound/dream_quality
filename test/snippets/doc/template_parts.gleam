import dream_quality/rules/git.{
  type LetterCase, type Template, AnyCase, OptionalScope, create_template,
  create_title_form, get_free_type_case, get_free_types, get_headings,
  set_free_types, set_type_case,
}

/// A template whose `docs` commits need no sections. The form of the title
/// takes the type in any case, so the template does too.
pub fn create_team_template() -> Template {
  let form =
    create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
    |> set_type_case(AnyCase)
  create_template(headings: ["## Why", "## What"])
  |> set_free_types(types: ["docs"], form:)
}

/// The headings of the template, its free types, and their case.
pub fn get_team_template_parts() -> #(List(String), List(String), LetterCase) {
  let template = create_team_template()
  #(
    get_headings(template),
    get_free_types(template),
    get_free_type_case(template),
  )
}
