//// Optional rules about the messages of Git and GitHub: the title and the
//// sections of a commit, the name of a branch and the labels of a pull
//// request. The lists come from the team. No rule is on until a team adds
//// it to its standards.

import dream_quality.{
  type AddedFile, type BodyLine, type Finding, type IntSetting, type Message,
  type MessageFinding, type RepositoryFiles, type Rule, type Settings,
  type TextsSetting, BodyLine, BranchName, Commit, EmptyLineBelowTitle,
  NothingBelowTitle, OnMessages, OnRepository, PullRequest, TextBelowTitle,
  create_file_finding, create_int_setting, create_message_finding,
  create_pattern_setting, create_rule, create_texts_setting, get_added_files,
  get_body_lines, get_comment_lines, get_ignored_paths, get_int, get_texts,
  get_tracked_files, is_removed_by_git, set_int, set_part, set_parts,
  set_suggestion, set_texts,
}
import dream_quality/internal/files/glob.{is_match}
import dream_quality/internal/messages/footers.{
  type Footer, get_footers, get_last_paragraph, parse_footer,
}
import dream_quality/internal/messages/text_pattern.{
  is_pattern_match, parse_pattern,
}
import dream_quality/internal/messages/title_header.{
  type Header, type Spacing, Header, Joined, Spaced, format_header, parse_header,
}
import dream_quality/internal/settings/choices.{
  type Choices, type UnknownChoice, Choices, create_choices_setting,
  find_settings_choice, format_unknown_choice,
}
import gleam/int.{min, to_string}
import gleam/list.{
  any, append, contains, drop_while, filter, filter_map, find, flat_map, flatten,
  fold, map, reverse, take_while, unique, wrap,
}
import gleam/option.{type Option, None, Some, then}
import gleam/pair.{new}
import gleam/result.{partition, try, unwrap}
import gleam/string.{
  drop_end, drop_start, ends_with, join, length, lowercase, replace, slice,
  split, split_once, starts_with, trim, trim_end, trim_start, uppercase,
}

/// Whether the title of a commit has a scope in parentheses.
pub type Scope {
  /// The title is `type(scope): text`.
  NeedsScope
  /// The title is `type: text` or `type(scope): text`.
  OptionalScope
  /// The title is `type: text`.
  NoScope
}

/// Whether the case of the letters matters when a text is compared with
/// a list: a type of a title, a footer token, or a path.
pub type LetterCase {
  /// The text is one of the list exactly: `Feat` is not `feat`.
  ExactCase
  /// The text is one of the list in any case: `FEAT` is `feat`.
  AnyCase
}

/// Whether a title can have the mark `!` of a breaking change.
pub type BreakingMark {
  /// The mark can stand right before the colon.
  MarkAllowed
  /// The title has no mark.
  MarkForbidden
}

/// The case of the first letter of the text after the colon.
pub type FirstLetter {
  /// Any first character.
  AnyLetter
  /// A letter in lower case, or a character with no case.
  LowerLetter
  /// A letter in upper case, or a character with no case.
  UpperLetter
}

/// The form of the title of a commit that a team chooses, for
/// `commit_title`. Make one with `create_title_form`, and change it with
/// the steps that start with `set_`.
pub opaque type TitleForm {
  TitleForm(
    types: List(String),
    type_case: LetterCase,
    scope: Scope,
    scopes: List(String),
    scope_patterns: List(String),
    breaking_mark: BreakingMark,
    first_letter: FirstLetter,
  )
}

/// Whether a title with the mark `!` needs the footer `BREAKING CHANGE`.
pub type BreakingFooter {
  /// A title with the mark has the footer `BREAKING CHANGE` or
  /// `BREAKING-CHANGE`.
  FooterNeeded
  /// The mark is enough.
  FooterOptional
}

/// The template of the body of a commit: the heading lines, in order, and
/// the types of commit that need no template. Each rule of the template
/// takes the same one, so the rules never disagree. Make one with
/// `create_template`.
pub opaque type Template {
  Template(
    headings: List(String),
    free_types: List(String),
    free_type_case: LetterCase,
  )
}

/// The paths of files that are never in Git, such as `**/.env` and
/// `**/*.pem`, and the paths that are allowed anyway, such as
/// `**/.env.example`. Both rules of the paths take the same one, so they
/// never disagree. Make one with `create_forbidden_paths`.
pub opaque type ForbiddenPaths {
  ForbiddenPaths(
    patterns: List(String),
    allowed: List(String),
    path_case: LetterCase,
  )
}

/// The lines of a body, read for its footers.
type FooterLines {
  FooterLines(
    lines: List(BodyLine),
    last: List(BodyLine),
    footers: List(Footer),
    exact: Bool,
  )
}

/// Makes the form of a title: the types that a title can start with, and
/// whether it has a scope.
///
/// Returns the form with the type in its exact case, any scope, the mark
/// `!` allowed, and any first letter.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
///   create_title_form, pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn create_title_form(
  types types: List(String),
  scope scope: Scope,
) -> TitleForm {
  TitleForm(
    types:,
    type_case: ExactCase,
    scope:,
    scopes: [],
    scope_patterns: [],
    breaking_mark: MarkAllowed,
    first_letter: AnyLetter,
  )
}

/// Sets whether the case of the type matters.
///
/// Returns the form with the case.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn set_type_case(form: TitleForm, type_case: LetterCase) -> TitleForm {
  TitleForm(..form, type_case:)
}

/// Sets the scopes that a title can have. An empty list allows any scope.
///
/// Returns the form with the scopes. With patterns too, a scope is on the
/// list or matches a pattern.
///
/// ### The form of the title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_title.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
///   set_scopes, title_end, title_length,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// Step 1 of the commit rules of a shop: the form of the title.
/// pub fn get_shop_title_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///     |> set_scopes(["cart", "pay", "stock"])
///     |> set_first_letter(LowerLetter)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(title_length(max: 72))
///   |> add_rule(title_end(endings: ["."]))
/// }
/// ```
pub fn set_scopes(form: TitleForm, scopes: List(String)) -> TitleForm {
  TitleForm(..form, scopes:)
}

/// Sets the patterns that a scope can match, such as `DRM-{digits}`. An
/// empty list allows any scope.
///
/// Returns the form with the patterns. A pattern is plain text, `*` for
/// any text, `{a,b}` for one of some texts, `{digits}` and `{word}`, and
/// `{*}`, `{{}` and `{}}` for a literal `*`, `{` and `}`. It matches the
/// whole scope. A run stops with exit code 2 at a pattern that does not
/// parse.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn set_scope_patterns(
  form: TitleForm,
  patterns: List(String),
) -> TitleForm {
  TitleForm(..form, scope_patterns: patterns)
}

/// Sets whether a title can have the mark `!`.
///
/// Returns the form with the choice.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn set_breaking_mark(form: TitleForm, mark: BreakingMark) -> TitleForm {
  TitleForm(..form, breaking_mark: mark)
}

/// Sets the case of the first letter of the text after the colon.
///
/// Returns the form with the case. Only the first character counts, and a
/// character with no case, such as a digit, passes.
///
/// ### The form of the title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_title.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
///   set_scopes, title_end, title_length,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// Step 1 of the commit rules of a shop: the form of the title.
/// pub fn get_shop_title_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///     |> set_scopes(["cart", "pay", "stock"])
///     |> set_first_letter(LowerLetter)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(title_length(max: 72))
///   |> add_rule(title_end(endings: ["."]))
/// }
/// ```
pub fn set_first_letter(form: TitleForm, letter: FirstLetter) -> TitleForm {
  TitleForm(..form, first_letter: letter)
}

/// Gets the types of the form.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_types(form: TitleForm) -> List(String) {
  form.types
}

/// Gets whether the case of the type matters.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_type_case(form: TitleForm) -> LetterCase {
  form.type_case
}

/// Gets whether a title has a scope.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_scope(form: TitleForm) -> Scope {
  form.scope
}

/// Gets the scopes that a title can have; empty for any.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_scopes(form: TitleForm) -> List(String) {
  form.scopes
}

/// Gets the patterns that a scope can match; empty for any.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_scope_patterns(form: TitleForm) -> List(String) {
  form.scope_patterns
}

/// Gets whether a title can have the mark `!`.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_breaking_mark(form: TitleForm) -> BreakingMark {
  form.breaking_mark
}

/// Gets the case of the first letter of the text.
///
/// ### The parts of the form of a title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/title_form_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type BreakingMark, type FirstLetter, type LetterCase, type Scope,
///   type TitleForm, AnyCase, MarkForbidden, OptionalScope, UpperLetter,
///   create_title_form, get_breaking_mark, get_first_letter, get_scope,
///   get_scope_patterns, get_scopes, get_type_case, get_types, set_breaking_mark,
///   set_first_letter, set_scope_patterns, set_scopes, set_type_case,
/// }
///
/// /// The titles of a team: the type in any case, a scope of the list or of
/// /// the form `issue-{digits}`, no mark `!`, and a capital first letter.
/// pub fn create_team_title_form() -> TitleForm {
///   create_title_form(types: ["feat", "fix"], scope: OptionalScope)
///   |> set_type_case(AnyCase)
///   |> set_scopes(["cart", "pay"])
///   |> set_scope_patterns(["issue-{digits}"])
///   |> set_breaking_mark(MarkForbidden)
///   |> set_first_letter(UpperLetter)
/// }
///
/// /// The types of the form, and their case.
/// pub fn get_team_types() -> #(List(String), LetterCase) {
///   let form = create_team_title_form()
///   #(get_types(form), get_type_case(form))
/// }
///
/// /// The scope of the form, its list and its patterns.
/// pub fn get_team_scopes() -> #(Scope, List(String), List(String)) {
///   let form = create_team_title_form()
///   #(get_scope(form), get_scopes(form), get_scope_patterns(form))
/// }
///
/// /// The mark `!` and the first letter of the form.
/// pub fn get_team_marks() -> #(BreakingMark, FirstLetter) {
///   let form = create_team_title_form()
///   #(get_breaking_mark(form), get_first_letter(form))
/// }
/// ```
pub fn get_first_letter(form: TitleForm) -> FirstLetter {
  form.first_letter
}

/// The starts of a title that Git writes for a revert. Git gives them the
/// kind of a plain commit.
const revert_starts = ["Revert \"", "Reapply \""]

/// Makes the rule `Git.CommitTitle`: the title of a commit has the form
/// of Conventional Commits 1.0.0, `type(scope)!: text`, with the choices of
/// the form.
///
/// Returns the rule with the settings `types`, `type_case`, `scope`,
/// `scopes`, `scope_patterns`, `breaking_mark` and `first_letter`. Each
/// problem names the one part of the title that is wrong. The mark `!`
/// stands right before the colon, so `feat!(cart):` gets a problem. When
/// each repair is certain, the first problem carries the better title, and
/// the rule gives it only when the better title has no problem. The rule
/// reads commits with one parent. A merge, a fixup and a revert that Git
/// wrote have a title of their own, so they get no report. The length and
/// the last sign of a title are the rules `title_length` and `title_end`.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
///   create_title_form, pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn commit_title(form: TitleForm) -> Rule {
  create_rule(
    name: "Git.CommitTitle",
    description: "The title of a commit is type(scope): text.",
    check: OnMessages([Commit], find_title_problems),
  )
  |> set_texts(setting: get_types_setting(), value: form.types)
  |> set_texts(setting: get_type_case_setting(), value: [
    format_letter_case(form.type_case),
  ])
  |> set_texts(setting: get_scope_setting(), value: [format_scope(form.scope)])
  |> set_texts(setting: get_scopes_setting(), value: form.scopes)
  |> set_texts(
    setting: get_scope_patterns_setting(),
    value: form.scope_patterns,
  )
  |> set_texts(setting: get_breaking_mark_setting(), value: [
    format_breaking_mark(form.breaking_mark),
  ])
  |> set_texts(setting: get_first_letter_setting(), value: [
    format_first_letter(form.first_letter),
  ])
}

/// Makes the rule `Git.TitleLength`: the title of a commit has at most
/// `max` characters.
///
/// Returns the rule with the setting `max`. It counts characters as a
/// reader sees them, so a letter with an accent or an emoji of more code
/// points is one. It reads any form of title. A merge, a fixup and a
/// revert that Git wrote have a title of their own, so they get no report.
///
/// ### The form of the title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_title.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
///   set_scopes, title_end, title_length,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// Step 1 of the commit rules of a shop: the form of the title.
/// pub fn get_shop_title_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///     |> set_scopes(["cart", "pay", "stock"])
///     |> set_first_letter(LowerLetter)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(title_length(max: 72))
///   |> add_rule(title_end(endings: ["."]))
/// }
/// ```
pub fn title_length(max max: Int) -> Rule {
  create_rule(
    name: "Git.TitleLength",
    description: "The title of a commit is short.",
    check: OnMessages([Commit], find_long_title),
  )
  |> set_int(get_max_setting(), max)
}

/// Makes the rule `Git.TitleEnd`: the title of a commit does not end with
/// a text of the list, such as a full stop.
///
/// Returns the rule with the setting `endings`. It reads the title without
/// the spaces at its end, and names the first ending of the list that the
/// title ends with. When the title without its endings still has text, and
/// does not end with a colon, the problem carries it as the better title.
/// A revert that Git wrote gets no report.
///
/// ### The form of the title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_title.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
///   set_scopes, title_end, title_length,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// Step 1 of the commit rules of a shop: the form of the title.
/// pub fn get_shop_title_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///     |> set_scopes(["cart", "pay", "stock"])
///     |> set_first_letter(LowerLetter)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(title_length(max: 72))
///   |> add_rule(title_end(endings: ["."]))
/// }
/// ```
pub fn title_end(endings endings: List(String)) -> Rule {
  create_rule(
    name: "Git.TitleEnd",
    description: "The title of a commit does not end with a banned sign.",
    check: OnMessages([Commit], find_title_end),
  )
  |> set_texts(setting: get_endings_setting(), value: endings)
}

/// Makes the rule `Git.TitlePattern`: the title of a commit matches one
/// pattern of the list, for a team whose titles have a form of their own.
///
/// Returns the rule with the setting `patterns`. A pattern is plain text,
/// `*` for any text, `{a,b}` for one of some texts, `{digits}` and
/// `{word}`, and `{*}`, `{{}` and `{}}` for a literal `*`, `{` and `}`. It
/// matches the whole title. A run stops with exit code 2 at a pattern that
/// does not parse. A revert that Git wrote gets no report.
///
/// ### The title rules of a shop <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/title_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{title_end, title_length, title_pattern}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The titles of a shop that writes `[cart] Fix the total`, short, with no
/// /// full stop at the end.
/// pub fn get_title_standards() -> Standards {
///   create_standards()
///   |> add_rule(title_pattern(patterns: ["[{word}] {Add,Fix,Remove} *"]))
///   |> add_rule(title_length(max: 50))
///   |> add_rule(title_end(endings: ["."]))
/// }
/// ```
pub fn title_pattern(patterns patterns: List(String)) -> Rule {
  create_rule(
    name: "Git.TitlePattern",
    description: "The title of a commit matches a pattern of the team.",
    check: OnMessages([Commit], find_title_pattern_problem),
  )
  |> set_texts(setting: get_patterns_setting(), value: patterns)
}

/// Makes the rule `Git.BlankLineAfterTitle`: the line below the title of
/// a commit is empty.
///
/// Returns the rule. Conventional Commits 1.0.0 puts one empty line
/// between the title and the body. A message with only a title passes.
///
/// ### The body rules of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/body_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
///   required_footers,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// A body that starts after an empty line, with short lines, a footer
/// /// Refs, and the footer BREAKING CHANGE for each title with the mark !.
/// pub fn get_body_standards() -> Standards {
///   create_standards()
///   |> add_rule(blank_line_after_title())
///   |> add_rule(body_line_length(max: 72))
///   |> add_rule(required_footers(tokens: ["Refs"]))
///   |> add_rule(breaking_change_footer(footer: FooterNeeded))
/// }
/// ```
pub fn blank_line_after_title() -> Rule {
  create_rule(
    name: "Git.BlankLineAfterTitle",
    description: "An empty line stands between the title and the body.",
    check: OnMessages([Commit], find_text_below_title),
  )
}

/// Makes the rule `Git.BodyLineLength`: each line of the body of a commit
/// has at most `max` characters.
///
/// Returns the rule with the setting `max`. A line with no space after
/// its first character, as a link, cannot break, so it gets no report.
///
/// ### The body rules of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/body_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
///   required_footers,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// A body that starts after an empty line, with short lines, a footer
/// /// Refs, and the footer BREAKING CHANGE for each title with the mark !.
/// pub fn get_body_standards() -> Standards {
///   create_standards()
///   |> add_rule(blank_line_after_title())
///   |> add_rule(body_line_length(max: 72))
///   |> add_rule(required_footers(tokens: ["Refs"]))
///   |> add_rule(breaking_change_footer(footer: FooterNeeded))
/// }
/// ```
pub fn body_line_length(max max: Int) -> Rule {
  create_rule(
    name: "Git.BodyLineLength",
    description: "Each line of the body of a commit is short.",
    check: OnMessages([Commit], find_long_body_lines),
  )
  |> set_int(get_body_max_setting(), max)
}

/// Makes the rule `Git.RequiredFooter`: a commit has a footer for each
/// token of the list, such as `Refs` or `Signed-off-by`.
///
/// Returns the rule with the settings `tokens` and `token_case`. A footer
/// is a line of the last paragraph, as Conventional Commits 1.0.0 defines
/// it: the token, then `: ` or ` #`, then a value. The case of the token
/// does not matter (item 16 of the spec), so `refs: 12` is the footer
/// `Refs`; `set_token_case` with `ExactCase` makes it matter. When the line
/// is there but is no footer, the problem says why: no space after the
/// colon, a line above the last paragraph, or a last paragraph that does
/// not start with a footer.
///
/// ### The body rules of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/body_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
///   required_footers,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// A body that starts after an empty line, with short lines, a footer
/// /// Refs, and the footer BREAKING CHANGE for each title with the mark !.
/// pub fn get_body_standards() -> Standards {
///   create_standards()
///   |> add_rule(blank_line_after_title())
///   |> add_rule(body_line_length(max: 72))
///   |> add_rule(required_footers(tokens: ["Refs"]))
///   |> add_rule(breaking_change_footer(footer: FooterNeeded))
/// }
/// ```
pub fn required_footers(tokens tokens: List(String)) -> Rule {
  create_rule(
    name: "Git.RequiredFooter",
    description: "A commit has the footers that the team needs.",
    check: OnMessages([Commit], find_missing_footers),
  )
  |> set_texts(setting: get_tokens_setting(), value: tokens)
  |> set_token_case(AnyCase)
}

/// Sets whether the case of a token of `required_footers` matters.
///
/// Returns the rule. With `ExactCase`, `refs: 12` is not the footer `Refs`.
///
/// ### A footer token in any case <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/footer_token_case.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/git.{AnyCase, required_footers, set_token_case}
///
/// /// The footer `Refs`, which the team may write in any case, as `refs: 12`.
/// pub fn create_references_rule() -> Rule {
///   required_footers(tokens: ["Refs"])
///   |> set_token_case(AnyCase)
/// }
/// ```
pub fn set_token_case(rule: Rule, token_case: LetterCase) -> Rule {
  set_texts(rule, setting: get_token_case_setting(), value: [
    format_letter_case(token_case),
  ])
}

/// Makes the rule `Git.BreakingChangeFooter`: the footer of a breaking
/// change is in capitals, and, with `FooterNeeded`, a title with the mark
/// `!` has one.
///
/// Returns the rule with the setting `footer`. Only the words in capitals
/// are a footer of a breaking change, so `breaking change: v1 is gone` as
/// a footer gets a problem. The words in the middle of the body are no
/// footer.
///
/// ### The body rules of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/body_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   FooterNeeded, blank_line_after_title, body_line_length, breaking_change_footer,
///   required_footers,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// A body that starts after an empty line, with short lines, a footer
/// /// Refs, and the footer BREAKING CHANGE for each title with the mark !.
/// pub fn get_body_standards() -> Standards {
///   create_standards()
///   |> add_rule(blank_line_after_title())
///   |> add_rule(body_line_length(max: 72))
///   |> add_rule(required_footers(tokens: ["Refs"]))
///   |> add_rule(breaking_change_footer(footer: FooterNeeded))
/// }
/// ```
pub fn breaking_change_footer(footer footer: BreakingFooter) -> Rule {
  create_rule(
    name: "Git.BreakingChangeFooter",
    description: "A breaking change has its footer in capitals.",
    check: OnMessages([Commit], find_breaking_footer_problems),
  )
  |> set_texts(setting: get_footer_setting(), value: [format_footer(footer)])
}

/// Makes a template with the heading lines of the list, in their order,
/// such as `## Why This Change Was Made`.
///
/// Returns the template, which each type of commit needs.
///
/// ### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   OptionalScope, commit_section_order, commit_sections, commit_title,
///   create_template, create_title_form, empty_commit_sections, set_free_types,
///   text_before_sections,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The commit template of a shop: one list of headings that each rule of
/// /// the template takes, so the four rules can never disagree.
/// pub fn get_template_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///   let template =
///     create_template(headings: ["## Why", "## What"])
///     |> set_free_types(types: ["docs"], form: title)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(template))
///   |> add_rule(commit_section_order(template))
///   |> add_rule(empty_commit_sections(template))
///   |> add_rule(text_before_sections(template))
/// }
/// ```
pub fn create_template(headings headings: List(String)) -> Template {
  Template(headings:, free_types: [], free_type_case: ExactCase)
}

/// Frees the commits of the types of the list from the template, such as
/// `docs`. The rules read the type of the title as `commit_title` reads it
/// with `form`, in the case that the form wants.
///
/// Returns the template. A title that is not of the form has no type, so
/// it needs the template.
///
/// ### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   OptionalScope, commit_section_order, commit_sections, commit_title,
///   create_template, create_title_form, empty_commit_sections, set_free_types,
///   text_before_sections,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The commit template of a shop: one list of headings that each rule of
/// /// the template takes, so the four rules can never disagree.
/// pub fn get_template_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///   let template =
///     create_template(headings: ["## Why", "## What"])
///     |> set_free_types(types: ["docs"], form: title)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(template))
///   |> add_rule(commit_section_order(template))
///   |> add_rule(empty_commit_sections(template))
///   |> add_rule(text_before_sections(template))
/// }
/// ```
pub fn set_free_types(
  template: Template,
  types types: List(String),
  form form: TitleForm,
) -> Template {
  Template(..template, free_types: types, free_type_case: form.type_case)
}

/// Returns the heading lines of the template, in order.
///
/// ### The parts of a template <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/template_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type LetterCase, type Template, AnyCase, OptionalScope, create_template,
///   create_title_form, get_free_type_case, get_free_types, get_headings,
///   set_free_types, set_type_case,
/// }
///
/// /// A template whose `docs` commits need no sections. The form of the title
/// /// takes the type in any case, so the template does too.
/// pub fn create_team_template() -> Template {
///   let form =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///     |> set_type_case(AnyCase)
///   create_template(headings: ["## Why", "## What"])
///   |> set_free_types(types: ["docs"], form:)
/// }
///
/// /// The headings of the template, its free types, and their case.
/// pub fn get_team_template_parts() -> #(List(String), List(String), LetterCase) {
///   let template = create_team_template()
///   #(
///     get_headings(template),
///     get_free_types(template),
///     get_free_type_case(template),
///   )
/// }
/// ```
pub fn get_headings(template: Template) -> List(String) {
  template.headings
}

/// Returns the types of commit that need no template.
///
/// ### The parts of a template <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/template_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type LetterCase, type Template, AnyCase, OptionalScope, create_template,
///   create_title_form, get_free_type_case, get_free_types, get_headings,
///   set_free_types, set_type_case,
/// }
///
/// /// A template whose `docs` commits need no sections. The form of the title
/// /// takes the type in any case, so the template does too.
/// pub fn create_team_template() -> Template {
///   let form =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///     |> set_type_case(AnyCase)
///   create_template(headings: ["## Why", "## What"])
///   |> set_free_types(types: ["docs"], form:)
/// }
///
/// /// The headings of the template, its free types, and their case.
/// pub fn get_team_template_parts() -> #(List(String), List(String), LetterCase) {
///   let template = create_team_template()
///   #(
///     get_headings(template),
///     get_free_types(template),
///     get_free_type_case(template),
///   )
/// }
/// ```
pub fn get_free_types(template: Template) -> List(String) {
  template.free_types
}

/// Returns whether the case of a free type matters.
///
/// ### The parts of a template <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/template_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type LetterCase, type Template, AnyCase, OptionalScope, create_template,
///   create_title_form, get_free_type_case, get_free_types, get_headings,
///   set_free_types, set_type_case,
/// }
///
/// /// A template whose `docs` commits need no sections. The form of the title
/// /// takes the type in any case, so the template does too.
/// pub fn create_team_template() -> Template {
///   let form =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///     |> set_type_case(AnyCase)
///   create_template(headings: ["## Why", "## What"])
///   |> set_free_types(types: ["docs"], form:)
/// }
///
/// /// The headings of the template, its free types, and their case.
/// pub fn get_team_template_parts() -> #(List(String), List(String), LetterCase) {
///   let template = create_team_template()
///   #(
///     get_headings(template),
///     get_free_types(template),
///     get_free_type_case(template),
///   )
/// }
/// ```
pub fn get_free_type_case(template: Template) -> LetterCase {
  template.free_type_case
}

/// Makes the rule `Git.CommitSections`: the text of a commit has a line
/// for each heading of the list.
///
/// Returns the rule with the setting `headings`: each heading line exactly,
/// as `## Why This Change Was Made`. The rule compares each line with the
/// spaces at its end removed. It reads commits with one parent, and skips
/// a revert that Git wrote. It does not judge the text under a heading.
/// When the person typed a heading that Git takes for a comment and
/// removes, as `## Why` in the editor with the default cleanup, the
/// problem says so, and names the repair. When the tool cannot know that
/// Git removes it, the hook does not report it, and the check of the
/// commit in the log does.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
///   create_title_form, pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn commit_sections(template: Template) -> Rule {
  create_rule(
    name: "Git.CommitSections",
    description: "The text of a commit has each heading of the list.",
    check: OnMessages([Commit], find_missing_sections),
  )
  |> set_template(template)
}

/// Makes the rule `Git.CommitSectionOrder`: the headings of the template
/// that a commit has come in the order of the template.
///
/// Returns the rule with the settings of the template. A heading that is
/// there two times stands at its first line. A missing heading is the claim
/// of `Git.CommitSections`, so this rule says nothing of it. A commit of a
/// free type, and a revert that Git wrote, get no report.
///
/// ### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   OptionalScope, commit_section_order, commit_sections, commit_title,
///   create_template, create_title_form, empty_commit_sections, set_free_types,
///   text_before_sections,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The commit template of a shop: one list of headings that each rule of
/// /// the template takes, so the four rules can never disagree.
/// pub fn get_template_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///   let template =
///     create_template(headings: ["## Why", "## What"])
///     |> set_free_types(types: ["docs"], form: title)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(template))
///   |> add_rule(commit_section_order(template))
///   |> add_rule(empty_commit_sections(template))
///   |> add_rule(text_before_sections(template))
/// }
/// ```
pub fn commit_section_order(template: Template) -> Rule {
  create_rule(
    name: "Git.CommitSectionOrder",
    description: "The headings of a commit come in the order of the template.",
    check: OnMessages([Commit], find_section_order_problems),
  )
  |> set_template(template)
}

/// Makes the rule `Git.EmptyCommitSection`: each section of the template
/// that a commit has holds text.
///
/// Returns the rule with the settings of the template. A section runs from
/// its heading to the next heading of the template, so a `###` line inside
/// it is its text. Blank lines and the footers are no text. A commit of a
/// free type, and a revert that Git wrote, get no report.
///
/// ### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   OptionalScope, commit_section_order, commit_sections, commit_title,
///   create_template, create_title_form, empty_commit_sections, set_free_types,
///   text_before_sections,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The commit template of a shop: one list of headings that each rule of
/// /// the template takes, so the four rules can never disagree.
/// pub fn get_template_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///   let template =
///     create_template(headings: ["## Why", "## What"])
///     |> set_free_types(types: ["docs"], form: title)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(template))
///   |> add_rule(commit_section_order(template))
///   |> add_rule(empty_commit_sections(template))
///   |> add_rule(text_before_sections(template))
/// }
/// ```
pub fn empty_commit_sections(template: Template) -> Rule {
  create_rule(
    name: "Git.EmptyCommitSection",
    description: "Each section of a commit holds text.",
    check: OnMessages([Commit], find_empty_sections),
  )
  |> set_template(template)
}

/// Makes the rule `Git.TextBeforeSections`: the body of a commit has no
/// text before the first heading of the template.
///
/// Returns the rule with the settings of the template. Blank lines before
/// the heading are no text. A body with no heading of the template is the
/// claim of `Git.CommitSections`, so this rule says nothing of it. A commit
/// of a free type, and a revert that Git wrote, get no report.
///
/// ### One template for the four rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   OptionalScope, commit_section_order, commit_sections, commit_title,
///   create_template, create_title_form, empty_commit_sections, set_free_types,
///   text_before_sections,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The commit template of a shop: one list of headings that each rule of
/// /// the template takes, so the four rules can never disagree.
/// pub fn get_template_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: OptionalScope)
///   let template =
///     create_template(headings: ["## Why", "## What"])
///     |> set_free_types(types: ["docs"], form: title)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(template))
///   |> add_rule(commit_section_order(template))
///   |> add_rule(empty_commit_sections(template))
///   |> add_rule(text_before_sections(template))
/// }
/// ```
pub fn text_before_sections(template: Template) -> Rule {
  create_rule(
    name: "Git.TextBeforeSections",
    description: "The body of a commit starts with a heading of the template.",
    check: OnMessages([Commit], find_text_before_sections),
  )
  |> set_template(template)
}

/// Makes the rule `Git.BranchName`: the name of a branch starts with a
/// prefix of the list, and has a name after it.
///
/// Returns the rule with the settings `prefixes`, as `feature/`, and
/// `base`: the branches that need no prefix, as `main`. A commit on no
/// branch has no name, so it gets no report.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
///   create_title_form, pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn branch_prefixes(
  prefixes: List(String),
  base base: List(String),
) -> Rule {
  create_rule(
    name: "Git.BranchName",
    description: "A branch name starts with a prefix of the list.",
    check: OnMessages([BranchName], find_branch_problems),
  )
  |> set_texts(setting: get_prefixes_setting(), value: prefixes)
  |> set_texts(setting: get_base_setting(), value: base)
}

/// Makes the rule `Git.PullRequestLabel`: a pull request has a label.
///
/// Returns the rule. It has no setting. It reads the labels of the file
/// that `--pull-request=<file>` gives. Whether a label is the correct one
/// is a question for a reader.
///
/// ### The rules of Git messages <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/git_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   NeedsScope, branch_prefixes, commit_sections, commit_title, create_template,
///   create_title_form, pull_request_labels,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of the messages of a shop.
/// pub fn get_message_standards() -> Standards {
///   let title =
///     create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
///   create_standards()
///   |> add_rule(commit_title(title))
///   |> add_rule(commit_sections(create_template(headings: ["## Why", "## What"])))
///   |> add_rule(branch_prefixes(["feature/", "fix/"], base: ["main"]))
///   |> add_rule(pull_request_labels())
/// }
/// ```
pub fn pull_request_labels() -> Rule {
  create_rule(
    name: "Git.PullRequestLabel",
    description: "A pull request has a label.",
    check: OnMessages([PullRequest], find_label_problems),
  )
}

/// Makes the paths of files that are never in Git. A pattern is relative
/// to the root of the package: `*` stands for a part of one name, and `**`
/// for any number of folders, none included, so `**/.env` names `.env`
/// and `config/.env`.
///
/// Returns the paths, with no allowed path, in any case: `**/.env` names
/// `.ENV` too.
///
/// ### The secret files of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/secret_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, create_forbidden_paths, forbidden_files,
///   forbidden_files_ignored, set_allowed_paths,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The secret files of a team: environment files and keys. The example of
/// /// the environment, and the keys of the tests, may be in Git.
/// pub fn get_secret_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: [
///     "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
///   ])
///   |> set_allowed_paths(patterns: [
///     "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
///   ])
/// }
///
/// /// The standards of the team: no secret file is in Git, and Git ignores
/// /// them.
/// pub fn get_secret_standards() -> Standards {
///   create_standards()
///   |> add_rule(forbidden_files(get_secret_paths()))
///   |> add_rule(forbidden_files_ignored(get_secret_paths()))
/// }
/// ```
pub fn create_forbidden_paths(
  patterns patterns: List(String),
) -> ForbiddenPaths {
  ForbiddenPaths(patterns:, allowed: [], path_case: AnyCase)
}

/// Sets the patterns of the paths that are allowed, though a pattern of
/// the forbidden paths names them, such as `**/.env.example` or a key of
/// the tests under `test/**/*.pem`.
///
/// ### The secret files of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/secret_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, create_forbidden_paths, forbidden_files,
///   forbidden_files_ignored, set_allowed_paths,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The secret files of a team: environment files and keys. The example of
/// /// the environment, and the keys of the tests, may be in Git.
/// pub fn get_secret_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: [
///     "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
///   ])
///   |> set_allowed_paths(patterns: [
///     "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
///   ])
/// }
///
/// /// The standards of the team: no secret file is in Git, and Git ignores
/// /// them.
/// pub fn get_secret_standards() -> Standards {
///   create_standards()
///   |> add_rule(forbidden_files(get_secret_paths()))
///   |> add_rule(forbidden_files_ignored(get_secret_paths()))
/// }
/// ```
pub fn set_allowed_paths(
  paths: ForbiddenPaths,
  patterns patterns: List(String),
) -> ForbiddenPaths {
  ForbiddenPaths(..paths, allowed: patterns)
}

/// Sets whether the case of a path matters. With `ExactCase`, `**/.env`
/// does not name `.ENV`.
///
/// ### The parts of forbidden paths <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/forbidden_paths_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, type LetterCase, AnyCase, create_forbidden_paths,
///   get_allowed_patterns, get_path_case, get_patterns, set_allowed_paths,
///   set_path_case,
/// }
///
/// /// Keys with the extension in any case, as `deploy.PEM`, but not the keys
/// /// of the tests.
/// pub fn create_key_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: ["**/*.pem"])
///   |> set_allowed_paths(patterns: ["test/**/*.pem"])
///   |> set_path_case(AnyCase)
/// }
///
/// /// The patterns of the paths, the allowed patterns, and their case.
/// pub fn get_key_path_parts() -> #(List(String), List(String), LetterCase) {
///   let paths = create_key_paths()
///   #(get_patterns(paths), get_allowed_patterns(paths), get_path_case(paths))
/// }
/// ```
pub fn set_path_case(
  paths: ForbiddenPaths,
  path_case: LetterCase,
) -> ForbiddenPaths {
  ForbiddenPaths(..paths, path_case:)
}

/// Gets the patterns of the paths that are never in Git.
///
/// ### The parts of forbidden paths <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/forbidden_paths_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, type LetterCase, AnyCase, create_forbidden_paths,
///   get_allowed_patterns, get_path_case, get_patterns, set_allowed_paths,
///   set_path_case,
/// }
///
/// /// Keys with the extension in any case, as `deploy.PEM`, but not the keys
/// /// of the tests.
/// pub fn create_key_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: ["**/*.pem"])
///   |> set_allowed_paths(patterns: ["test/**/*.pem"])
///   |> set_path_case(AnyCase)
/// }
///
/// /// The patterns of the paths, the allowed patterns, and their case.
/// pub fn get_key_path_parts() -> #(List(String), List(String), LetterCase) {
///   let paths = create_key_paths()
///   #(get_patterns(paths), get_allowed_patterns(paths), get_path_case(paths))
/// }
/// ```
pub fn get_patterns(paths: ForbiddenPaths) -> List(String) {
  paths.patterns
}

/// Gets the patterns of the paths that are allowed anyway.
///
/// ### The parts of forbidden paths <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/forbidden_paths_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, type LetterCase, AnyCase, create_forbidden_paths,
///   get_allowed_patterns, get_path_case, get_patterns, set_allowed_paths,
///   set_path_case,
/// }
///
/// /// Keys with the extension in any case, as `deploy.PEM`, but not the keys
/// /// of the tests.
/// pub fn create_key_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: ["**/*.pem"])
///   |> set_allowed_paths(patterns: ["test/**/*.pem"])
///   |> set_path_case(AnyCase)
/// }
///
/// /// The patterns of the paths, the allowed patterns, and their case.
/// pub fn get_key_path_parts() -> #(List(String), List(String), LetterCase) {
///   let paths = create_key_paths()
///   #(get_patterns(paths), get_allowed_patterns(paths), get_path_case(paths))
/// }
/// ```
pub fn get_allowed_patterns(paths: ForbiddenPaths) -> List(String) {
  paths.allowed
}

/// Gets whether the case of a path matters.
///
/// ### The parts of forbidden paths <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/forbidden_paths_parts.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, type LetterCase, AnyCase, create_forbidden_paths,
///   get_allowed_patterns, get_path_case, get_patterns, set_allowed_paths,
///   set_path_case,
/// }
///
/// /// Keys with the extension in any case, as `deploy.PEM`, but not the keys
/// /// of the tests.
/// pub fn create_key_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: ["**/*.pem"])
///   |> set_allowed_paths(patterns: ["test/**/*.pem"])
///   |> set_path_case(AnyCase)
/// }
///
/// /// The patterns of the paths, the allowed patterns, and their case.
/// pub fn get_key_path_parts() -> #(List(String), List(String), LetterCase) {
///   let paths = create_key_paths()
///   #(get_patterns(paths), get_allowed_patterns(paths), get_path_case(paths))
/// }
/// ```
pub fn get_path_case(paths: ForbiddenPaths) -> LetterCase {
  paths.path_case
}

/// Makes the rule `Git.ForbiddenFiles`: no file that the paths name is in
/// Git.
///
/// Returns the rule with the settings `patterns`, `allowed` and
/// `path_case`. It reports each file that Git tracks, staged files
/// included, ignored or not: `git rm --cached` takes it out of Git and
/// keeps it on the disk. In a branch, it also reports a file that a commit
/// of the branch added and a later commit deleted, because the file stays
/// in the history. A file that a merge brings in counts as added by the
/// merge. A submodule is not a file. Outside Git, the rule does not run.
///
/// ### The secret files of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/secret_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, create_forbidden_paths, forbidden_files,
///   forbidden_files_ignored, set_allowed_paths,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The secret files of a team: environment files and keys. The example of
/// /// the environment, and the keys of the tests, may be in Git.
/// pub fn get_secret_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: [
///     "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
///   ])
///   |> set_allowed_paths(patterns: [
///     "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
///   ])
/// }
///
/// /// The standards of the team: no secret file is in Git, and Git ignores
/// /// them.
/// pub fn get_secret_standards() -> Standards {
///   create_standards()
///   |> add_rule(forbidden_files(get_secret_paths()))
///   |> add_rule(forbidden_files_ignored(get_secret_paths()))
/// }
/// ```
pub fn forbidden_files(paths: ForbiddenPaths) -> Rule {
  create_rule(
    name: "Git.ForbiddenFiles",
    description: "No secret file is in Git.",
    check: OnRepository(
      ignore_paths: get_no_ignore_paths,
      find: find_forbidden_files,
    ),
  )
  |> set_forbidden_paths(paths)
}

/// Makes the rule `Git.ForbiddenFilesIgnored`: Git ignores the files that
/// the paths name, so that `git add .` never adds one.
///
/// Returns the rule with the settings `patterns`, `allowed` and
/// `path_case`. Git judges paths, not patterns, so the rule asks Git about
/// sample paths of each pattern: each `*` becomes `x`, and each `**`
/// becomes no folder and one folder `x/`, so `**/*.key` gives `x.key` and
/// `x/x.key`. A sample that an allowed pattern names is not asked. Git
/// counts each `.gitignore`, `.git/info/exclude` and `core.excludesFile`,
/// with their negations.
///
/// Each problem is true, but the rule does not prove that Git ignores every
/// name: a `.gitignore` that ignores `x.key` and not `secret.key` passes.
///
/// ### The secret files of a team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/secret_files.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/git.{
///   type ForbiddenPaths, create_forbidden_paths, forbidden_files,
///   forbidden_files_ignored, set_allowed_paths,
/// }
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The secret files of a team: environment files and keys. The example of
/// /// the environment, and the keys of the tests, may be in Git.
/// pub fn get_secret_paths() -> ForbiddenPaths {
///   create_forbidden_paths(patterns: [
///     "**/.env", "**/.env.*", "**/*.pem", "**/*.key", "**/*.p12",
///   ])
///   |> set_allowed_paths(patterns: [
///     "**/.env.example", "test/**/*.pem", "test/**/*.key", "test/**/*.p12",
///   ])
/// }
///
/// /// The standards of the team: no secret file is in Git, and Git ignores
/// /// them.
/// pub fn get_secret_standards() -> Standards {
///   create_standards()
///   |> add_rule(forbidden_files(get_secret_paths()))
///   |> add_rule(forbidden_files_ignored(get_secret_paths()))
/// }
/// ```
pub fn forbidden_files_ignored(paths: ForbiddenPaths) -> Rule {
  create_rule(
    name: "Git.ForbiddenFilesIgnored",
    description: "Git ignores secret files.",
    check: OnRepository(
      ignore_paths: get_sample_paths,
      find: find_forbidden_not_ignored,
    ),
  )
  |> set_forbidden_paths(paths)
}

fn set_template(rule: Rule, template: Template) -> Rule {
  rule
  |> set_texts(setting: get_headings_setting(), value: template.headings)
  |> set_parts(setting: get_headings_setting())
  |> set_texts(setting: get_free_types_setting(), value: template.free_types)
  |> set_texts(setting: get_free_type_case_setting(), value: [
    format_letter_case(template.free_type_case),
  ])
}

fn get_types_setting() -> TextsSetting {
  create_texts_setting(
    name: "types",
    description: "The types that a title can start with, as feat.",
    default: [],
  )
}

fn get_scope_setting() -> TextsSetting {
  create_choices_setting(get_scope_choices())
}

fn get_type_case_setting() -> TextsSetting {
  create_choices_setting(get_type_case_choices())
}

fn get_scopes_setting() -> TextsSetting {
  create_texts_setting(
    name: "scopes",
    description: "The scopes that a title can have; empty for any.",
    default: [],
  )
}

fn get_scope_patterns_setting() -> TextsSetting {
  create_pattern_setting(
    name: "scope_patterns",
    description: "The patterns that a scope can match; empty for any.",
    default: [],
  )
}

fn get_breaking_mark_setting() -> TextsSetting {
  create_choices_setting(get_breaking_mark_choices())
}

fn get_first_letter_setting() -> TextsSetting {
  create_choices_setting(get_first_letter_choices())
}

fn get_max_setting() -> IntSetting {
  create_int_setting(
    name: "max",
    description: "The most characters of a title.",
    default: 72,
    minimum: 1,
  )
}

fn get_endings_setting() -> TextsSetting {
  create_texts_setting(
    name: "endings",
    description: "The texts that a title cannot end with, such as a full stop.",
    default: ["."],
  )
}

fn get_patterns_setting() -> TextsSetting {
  create_pattern_setting(
    name: "patterns",
    description: "The patterns that a title can match.",
    default: [],
  )
}

fn get_body_max_setting() -> IntSetting {
  create_int_setting(
    name: "max",
    description: "The most characters of a line of the body.",
    default: 72,
    minimum: 1,
  )
}

fn get_tokens_setting() -> TextsSetting {
  create_texts_setting(
    name: "tokens",
    description: "The tokens of the footers that a commit needs.",
    default: [],
  )
}

fn get_token_case_setting() -> TextsSetting {
  create_choices_setting(get_token_case_choices())
}

fn get_footer_setting() -> TextsSetting {
  create_choices_setting(get_footer_choices())
}

fn get_headings_setting() -> TextsSetting {
  create_texts_setting(
    name: "headings",
    description: "The heading lines that the text of a commit has.",
    default: [],
  )
}

fn get_free_types_setting() -> TextsSetting {
  create_texts_setting(
    name: "free_types",
    description: "The types of commit that need no template.",
    default: [],
  )
}

fn get_free_type_case_setting() -> TextsSetting {
  create_choices_setting(get_free_type_case_choices())
}

fn get_prefixes_setting() -> TextsSetting {
  create_texts_setting(
    name: "prefixes",
    description: "The starts of a branch name, as feature/.",
    default: [],
  )
}

fn get_base_setting() -> TextsSetting {
  create_texts_setting(
    name: "base",
    description: "The branches that need no prefix, as main.",
    default: [],
  )
}

fn find_long_title(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let max = get_int(settings, get_max_setting())
  let count = length(message.title)
  case is_title_passed(message, count:, max:) {
    True -> []
    False -> [
      create_message_finding(
        line: 1,
        message: "the title has "
          <> to_string(count)
          <> " characters, and the most is "
          <> to_string(max)
          <> ": make it shorter",
      ),
    ]
  }
}

/// Whether the title is short enough, or Git wrote it for a revert.
fn is_title_passed(message: Message, count count: Int, max max: Int) -> Bool {
  is_revert(message) || count <= max
}

fn find_title_end(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let endings = get_texts(settings, get_endings_setting())
  let title = trim_end(message.title)
  case is_revert(message), find(endings, is_real_ending(title, _)) {
    False, Ok(ending) -> [
      add_suggestion(
        create_message_finding(
          line: 1,
          message: "the title ends with "
            <> ending
            <> ", which your standards do not allow: remove it",
        ),
        find_title_end_suggestion(title, endings),
      ),
    ]
    _, _ -> []
  }
}

/// The title without its endings, when it still has text and does not end
/// with a colon, where the text of the title would start.
fn find_title_end_suggestion(
  title: String,
  endings: List(String),
) -> Option(String) {
  let better = trim_endings(title, endings)
  case is_without_text(better) {
    True -> None
    False -> Some(better)
  }
}

/// Whether a title has no text, or ends where its text would start.
fn is_without_text(title: String) -> Bool {
  trim(title) == "" || ends_with(title, ":")
}

fn trim_endings(title: String, endings: List(String)) -> String {
  case find(endings, is_real_ending(title, _)) {
    Ok(ending) ->
      trim_endings(trim_end(drop_end(title, length(ending))), endings)
    Error(Nil) -> title
  }
}

/// An empty ending would end each title, so it ends none.
fn is_real_ending(title: String, ending: String) -> Bool {
  ending != "" && ends_with(title, ending)
}

fn find_title_pattern_problem(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let patterns = get_texts(settings, get_patterns_setting())
  case is_pattern_passed(message, patterns) {
    True -> []
    False -> [
      create_message_finding(line: 1, message: format_pattern_problem(patterns)),
    ]
  }
}

/// Whether the title matches a pattern, or Git wrote it for a revert.
fn is_pattern_passed(message: Message, patterns: List(String)) -> Bool {
  is_revert(message) || any(patterns, is_scope_match(_, message.title))
}

fn format_pattern_problem(patterns: List(String)) -> String {
  case patterns {
    [pattern] ->
      "the title does not match " <> pattern <> ": write it in that form"
    _ ->
      "the title does not match "
      <> join(patterns, " or ")
      <> ": write it in one of those forms"
  }
}

fn find_text_below_title(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case message.below_title {
    TextBelowTitle -> [
      create_message_finding(
        line: 2,
        message: "the line below the title is not empty: leave it empty",
      ),
    ]
    EmptyLineBelowTitle | NothingBelowTitle -> []
  }
}

fn find_long_body_lines(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let max = get_int(settings, get_body_max_setting())
  filter_map(get_body_lines(message), create_long_line_finding(_, max))
}

fn create_long_line_finding(
  line: BodyLine,
  max: Int,
) -> Result(MessageFinding, Nil) {
  let count = length(line.text)
  case is_breakable_long_line(line.text, count:, max:) {
    True ->
      Ok(create_message_finding(
        line: line.line,
        message: "the line has "
          <> to_string(count)
          <> " characters, and the most is "
          <> to_string(max)
          <> ": break it",
      ))
    False -> Error(Nil)
  }
}

/// Whether a line is longer than the most, and has a space to break it at.
fn is_breakable_long_line(
  text: String,
  count count: Int,
  max max: Int,
) -> Bool {
  count > max && string.contains(trim(text), " ")
}

fn find_missing_footers(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  find_settings_choice(settings, get_token_case_choices())
  |> result.map(find_missing_footers_in_case(message, settings:, token_case: _))
  |> get_choice_findings
}

fn find_missing_footers_in_case(
  message: Message,
  settings settings: Settings,
  token_case token_case: LetterCase,
) -> List(MessageFinding) {
  let lines = get_body_lines(message)
  let exact = token_case == ExactCase
  let found =
    FooterLines(
      lines:,
      last: get_last_paragraph(lines),
      footers: get_footers(lines),
      exact:,
    )
  filter_map(get_texts(settings, get_tokens_setting()), find_missing_footer(
    _,
    found,
  ))
}

/// The problem of a token that has no footer: why the line that is there
/// is no footer, when that is certain, or else that there is none.
fn find_missing_footer(
  token: String,
  found: FooterLines,
) -> Result(MessageFinding, Nil) {
  case any(found.footers, has_token(_, token:, exact: found.exact)) {
    True -> Error(Nil)
    False -> Ok(create_missing_footer_finding(token, found))
  }
}

/// The finding for a missing footer: at a footer that lacks only its
/// space, or else where the footer belongs.
fn create_missing_footer_finding(
  token: String,
  found: FooterLines,
) -> MessageFinding {
  case find(found.last, is_spaceless_footer(_, token, found.exact)) {
    Ok(line) -> create_spaceless_finding(line, token)
    Error(Nil) -> find_placed_footer(token, found)
  }
}

fn find_placed_footer(token: String, found: FooterLines) -> MessageFinding {
  let lines = filter(found.lines, is_footer_of(_, token, found.exact))
  case lines {
    [line, ..] -> create_placed_finding(line, token:, last: found.last)
    [] ->
      create_message_finding(
        line: 1,
        message: "the message has no footer "
          <> token
          <> ": write "
          <> token
          <> ": and its value in the last paragraph",
      )
  }
}

/// A footer line of the token that is no footer, because of where it is.
fn create_placed_finding(
  line: BodyLine,
  token token: String,
  last last: List(BodyLine),
) -> MessageFinding {
  case contains(last, line) {
    True ->
      create_message_finding(
        line: line.line,
        message: "the footer "
          <> token
          <> " is in a last paragraph that does not start with a footer: put an empty line above the footers",
      )
    False ->
      create_message_finding(
        line: line.line,
        message: "the footer "
          <> token
          <> " is not in the last paragraph: move it to the last paragraph",
      )
  }
}

fn is_same_token(
  found: String,
  token token: String,
  exact exact: Bool,
) -> Bool {
  case exact {
    True -> found == token
    False -> lowercase(found) == lowercase(token)
  }
}

fn has_token(footer: Footer, token token: String, exact exact: Bool) -> Bool {
  is_same_token(footer.token, token, exact)
}

/// A line that starts with the token and a colon, with text after the
/// colon that does not start with a space.
fn is_spaceless_footer(
  line: BodyLine,
  token token: String,
  exact exact: Bool,
) -> Bool {
  let size = length(token)
  is_same_token(slice(line.text, 0, size), token, exact)
  && is_spaceless_colon(drop_start(line.text, size))
}

/// Whether the text starts with a colon, and text with no space before it.
fn is_spaceless_colon(after: String) -> Bool {
  starts_with(after, ":") && is_text_after_colon(after)
}

fn is_text_after_colon(after: String) -> Bool {
  !starts_with(after, ": ") && trim(drop_start(after, 1)) != ""
}

fn create_spaceless_finding(line: BodyLine, token: String) -> MessageFinding {
  create_message_finding(
    line: line.line,
    message: "the footer "
      <> token
      <> " has no space after the colon: write "
      <> token
      <> ": and its value",
  )
}

fn is_footer_of(
  line: BodyLine,
  token token: String,
  exact exact: Bool,
) -> Bool {
  case parse_footer(line.text, line.line) {
    Ok(footer) -> is_same_token(footer.token, token, exact)
    Error(Nil) -> False
  }
}

fn find_breaking_footer_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let footers = get_footers(get_body_lines(message))
  case filter_map(footers, create_breaking_case_finding) {
    [] ->
      find_settings_choice(settings, get_footer_choices())
      |> result.map(find_missing_breaking_footer(message, footers, footer: _))
      |> get_choice_findings
    case_findings -> case_findings
  }
}

fn find_missing_breaking_footer(
  message: Message,
  footers footers: List(Footer),
  footer footer: BreakingFooter,
) -> List(MessageFinding) {
  case is_breaking_footer_missing(message, footers:, footer:) {
    True -> [
      create_message_finding(
        line: 1,
        message: "the title has the mark ! and the message has no footer BREAKING CHANGE: write BREAKING CHANGE: and what breaks",
      ),
    ]
    False -> []
  }
}

/// Whether the standards need the footer, the title has the mark !, and
/// the message has no footer BREAKING CHANGE.
fn is_breaking_footer_missing(
  message: Message,
  footers footers: List(Footer),
  footer footer: BreakingFooter,
) -> Bool {
  footer == FooterNeeded && is_mark_without_footer(message.title, footers)
}

fn is_mark_without_footer(title: String, footers: List(Footer)) -> Bool {
  is_marked(title) && !any(footers, is_breaking_footer)
}

/// Whether the title has the mark !.
fn is_marked(title: String) -> Bool {
  case parse_header(title) {
    Some(header) -> header.marks_before + header.marks_after > 0
    None -> False
  }
}

fn is_breaking_footer(footer: Footer) -> Bool {
  footer.token == "BREAKING CHANGE" || footer.token == "BREAKING-CHANGE"
}

fn create_breaking_case_finding(footer: Footer) -> Result(MessageFinding, Nil) {
  case is_breaking_in_wrong_case(footer) {
    True ->
      Ok(create_message_finding(
        line: footer.line,
        message: "the footer token "
          <> footer.token
          <> " must be BREAKING CHANGE or BREAKING-CHANGE: write it in capitals",
      ))
    False -> Error(Nil)
  }
}

/// Whether the token is BREAKING CHANGE in another case.
fn is_breaking_in_wrong_case(footer: Footer) -> Bool {
  is_breaking_in_any_case(footer.token) && !is_breaking_footer(footer)
}

fn is_breaking_in_any_case(token: String) -> Bool {
  let lower = lowercase(token)
  lower == "breaking change" || lower == "breaking-change"
}

fn format_scope(scope: Scope) -> String {
  case scope {
    NeedsScope -> "needed"
    OptionalScope -> "optional"
    NoScope -> "none"
  }
}

fn format_letter_case(type_case: LetterCase) -> String {
  case type_case {
    ExactCase -> "exact"
    AnyCase -> "any"
  }
}

fn format_breaking_mark(mark: BreakingMark) -> String {
  case mark {
    MarkAllowed -> "allowed"
    MarkForbidden -> "forbidden"
  }
}

fn format_first_letter(letter: FirstLetter) -> String {
  case letter {
    AnyLetter -> "any"
    LowerLetter -> "lower"
    UpperLetter -> "upper"
  }
}

/// The form that the settings of the rule hold.
fn get_title_form(settings: Settings) -> Result(TitleForm, UnknownChoice) {
  use type_case <- try(find_settings_choice(settings, get_type_case_choices()))
  use scope <- try(find_settings_choice(settings, get_scope_choices()))
  use breaking_mark <- try(find_settings_choice(
    settings,
    get_breaking_mark_choices(),
  ))
  use first_letter <- result.map(find_settings_choice(
    settings,
    get_first_letter_choices(),
  ))
  TitleForm(
    types: get_texts(settings, get_types_setting()),
    type_case:,
    scope:,
    scopes: get_texts(settings, get_scopes_setting()),
    scope_patterns: get_texts(settings, get_scope_patterns_setting()),
    breaking_mark:,
    first_letter:,
  )
}

fn find_title_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  case is_revert(message) {
    True -> []
    False ->
      get_title_form(settings)
      |> result.map(find_title_findings(message.title, _))
      |> get_choice_findings
  }
}

fn is_revert(message: Message) -> Bool {
  any(revert_starts, starts_with(message.title, _))
}

/// The problems of the title, and on the first one the repaired title when
/// each repair is certain and the repaired title has no problem.
fn find_title_findings(title: String, form: TitleForm) -> List(MessageFinding) {
  case find_title_texts(title, form) {
    [] -> []
    [first, ..rest] -> [
      add_suggestion(
        create_message_finding(line: 1, message: first),
        find_title_suggestion(title, form),
      ),
      ..map(rest, create_message_finding(line: 1, message: _))
    ]
  }
}

fn add_suggestion(
  finding: MessageFinding,
  suggestion: Option(String),
) -> MessageFinding {
  case suggestion {
    Some(better) -> set_suggestion(finding, better)
    None -> finding
  }
}

fn find_title_suggestion(title: String, form: TitleForm) -> Option(String) {
  parse_header(title)
  |> option.map(create_repaired_title(_, form))
  |> then(find_passing_title(_, title:, form:))
}

fn create_repaired_title(header: Header, form: TitleForm) -> String {
  format_header(repair_header(header, form))
}

/// The repaired title, when it is not the title and has no problem.
fn find_passing_title(
  better: String,
  title title: String,
  form form: TitleForm,
) -> Option(String) {
  case is_passing_change(better, title:, form:) {
    True -> Some(better)
    False -> None
  }
}

/// Whether the repaired title is not the title, and has no problem.
fn is_passing_change(
  better: String,
  title title: String,
  form form: TitleForm,
) -> Bool {
  better != title && find_title_texts(better, form) == []
}

/// The parts with each repair that is certain: the case of the type or
/// of the scope when one name of the list is the same in another case, a
/// scope with no spaces at its edges, one mark ! in place of more, and the
/// case of the first letter when the rest of the first word is in lower
/// case. `format_header` puts the mark after the scope and a space after
/// the colon.
fn repair_header(header: Header, form: TitleForm) -> Header {
  let marks = min(header.marks_before + header.marks_after, 1)
  Header(
    type_name: find_listed_case(header.type_name, form.types),
    scope: option.map(header.scope, create_repaired_scope(_, form.scopes)),
    marks_before: 0,
    marks_after: marks,
    spaced: Joined,
    text: apply_first_letter(header.text, form.first_letter),
  )
}

fn create_repaired_scope(scope: String, scopes: List(String)) -> String {
  find_listed_case(trim(scope), scopes)
}

/// The one name of the list that is the same in another case, or else
/// the name as it is.
fn find_listed_case(name: String, names: List(String)) -> String {
  case filter(names, is_same_in_any_case(_, name)) {
    [only] -> only
    _ -> name
  }
}

/// The text with its first letter in the case of the standards, when the
/// rest of the first word is in lower case, so that `API` and `iPhone`
/// stay as they are.
fn apply_first_letter(text: String, letter: FirstLetter) -> String {
  let start = string.length(text) - string.length(trim_start(text))
  let words = trim_start(text)
  let first = slice(words, 0, 1)
  let rest = drop_start(words, 1)
  let changed = set_letter_case(first, letter)
  case is_repairable(get_first_word(rest), changed:) {
    True -> slice(text, 0, start) <> changed <> rest
    False -> text
  }
}

/// The text up to its first space.
fn get_first_word(text: String) -> String {
  case split_once(text, " ") {
    Ok(#(word, _after)) -> word
    Error(Nil) -> text
  }
}

fn set_letter_case(letter: String, to: FirstLetter) -> String {
  case to {
    LowerLetter -> lowercase(letter)
    UpperLetter -> uppercase(letter)
    AnyLetter -> letter
  }
}

/// Whether the rest of the first word is in lower case, and the changed
/// letter is one letter.
fn is_repairable(word_rest: String, changed changed: String) -> Bool {
  word_rest == lowercase(word_rest) && string.length(changed) == 1
}

fn is_same_in_any_case(left: String, right: String) -> Bool {
  lowercase(left) == lowercase(right)
}

/// The texts of the problems of the title, one for each part that is
/// wrong.
fn find_title_texts(title: String, form: TitleForm) -> List(String) {
  case parse_header(title) {
    Some(Header(scope: None, spaced: Spaced, ..)) | None -> [
      format_form_problem(form),
    ]
    Some(header) ->
      flatten([
        find_type_problem(header, form),
        find_mark_place_problem(header),
        find_scope_problems(header, form),
        find_mark_problem(header, form),
        find_colon_problem(header),
        find_text_problems(header, form),
      ])
  }
}

fn find_type_problem(header: Header, form: TitleForm) -> List(String) {
  case is_known_type(header.type_name, form) {
    True -> []
    False -> [
      "the type "
      <> header.type_name
      <> " is not one of "
      <> join(form.types, ", "),
    ]
  }
}

fn find_mark_place_problem(header: Header) -> List(String) {
  case header.marks_before, header.marks_after {
    0, 0 | 0, 1 -> []
    0, _ -> ["the title has the mark ! more than one time: write it one time"]
    _, _ -> [
      "the mark ! comes before the scope: write it right before the colon",
    ]
  }
}

fn find_scope_problems(header: Header, form: TitleForm) -> List(String) {
  case header.scope, form.scope {
    None, NeedsScope -> ["the title has no scope: write type(scope): text"]
    None, _ -> []
    Some(_), NoScope -> [
      "the title has a scope, which your standards do not allow: write type: text",
    ]
    Some(scope), _ ->
      find_written_scope_problems(scope, spaced: header.spaced, form: form)
  }
}

/// Whether the type is on the list, in the case that the form asks for.
fn is_known_type(type_name: String, form: TitleForm) -> Bool {
  case form.type_case {
    ExactCase -> contains(form.types, type_name)
    AnyCase -> any(form.types, is_same_in_any_case(_, type_name))
  }
}

fn find_written_scope_problems(
  scope: String,
  spaced spaced: Spacing,
  form form: TitleForm,
) -> List(String) {
  case trim(scope), is_badly_spaced(scope, spaced) {
    "", _ -> ["the scope is empty: write a scope in the parentheses, or none"]
    name, True -> [
      "the scope has spaces around it or at its edges: write type(scope) with none",
      ..find_scope_name_problem(name, form)
    ]
    name, False -> find_scope_name_problem(name, form)
  }
}

/// Whether the scope has spaces around it or at its edges.
fn is_badly_spaced(scope: String, spaced: Spacing) -> Bool {
  spaced == Spaced || trim(scope) != scope
}

fn find_scope_name_problem(name: String, form: TitleForm) -> List(String) {
  case form.scopes, form.scope_patterns, is_known_scope(name, form) {
    [], [], _ -> []
    _, _, True -> []
    scopes, [], False -> [
      "the scope " <> name <> " is not one of " <> join(scopes, ", "),
    ]
    [], patterns, False -> [
      "the scope " <> name <> " does not match " <> join(patterns, " or "),
    ]
    scopes, patterns, False -> [
      "the scope "
      <> name
      <> " is not one of "
      <> join(scopes, ", ")
      <> ", and does not match "
      <> join(patterns, " or "),
    ]
  }
}

/// A pattern that does not parse matches nothing: the run stops before
/// the check with the error of the standards.
fn is_scope_match(pattern: String, name: String) -> Bool {
  parse_pattern(pattern)
  |> result.map(is_pattern_match(_, name))
  |> unwrap(False)
}

fn find_mark_problem(header: Header, form: TitleForm) -> List(String) {
  case form.breaking_mark, header.marks_before + header.marks_after {
    MarkForbidden, marks if marks > 0 -> [
      "the title has the mark !, which your standards do not allow: remove it",
    ]
    _, _ -> []
  }
}

fn find_colon_problem(header: Header) -> List(String) {
  case header.text {
    " " <> _ | "" -> []
    _ -> ["the title has no space after the colon: write one"]
  }
}

fn find_text_problems(header: Header, form: TitleForm) -> List(String) {
  case trim_start(header.text) {
    "" -> [
      "the title has no text after the colon: write what the commit changes",
    ]
    text -> find_first_letter_problem(text, form.first_letter)
  }
}

/// Whether the scope is on the list of scopes, or matches a pattern.
fn is_known_scope(name: String, form: TitleForm) -> Bool {
  contains(form.scopes, name)
  || any(form.scope_patterns, is_scope_match(_, name))
}

fn find_first_letter_problem(
  text: String,
  letter: FirstLetter,
) -> List(String) {
  format_letter_problems(string.first(text) |> unwrap(""), letter)
}

/// The problem of the first letter of the text, when it is not in the
/// case of the standards.
fn format_letter_problems(first: String, letter: FirstLetter) -> List(String) {
  case letter, first == lowercase(first), first == uppercase(first) {
    LowerLetter, False, _ -> [
      "the text after the colon starts with \""
      <> first
      <> "\", and your standards want a lower case letter",
    ]
    UpperLetter, _, False -> [
      "the text after the colon starts with \""
      <> first
      <> "\", and your standards want an upper case letter",
    ]
    _, _, _ -> []
  }
}

fn format_form_problem(form: TitleForm) -> String {
  "the title does not have the form "
  <> format_title_form(form.scope)
  <> ", with a type from "
  <> join(form.types, ", ")
  <> ": write it in that form"
}

fn format_title_form(scope: Scope) -> String {
  case scope {
    NeedsScope -> "type(scope): text"
    OptionalScope -> "type: text or type(scope): text"
    NoScope -> "type: text"
  }
}

fn find_missing_sections(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  find_settings_choice(settings, get_free_type_case_choices())
  |> result.map(is_template_needed(message, settings:, type_case: _))
  |> result.map(find_missing_sections_when(message, settings:, needed: _))
  |> get_choice_findings
}

fn find_missing_sections_when(
  message: Message,
  settings settings: Settings,
  needed needed: Bool,
) -> List(MessageFinding) {
  let lines = map(split(message.body, "\n"), trim_end)
  case needed {
    False -> []
    True ->
      get_texts(settings, get_headings_setting())
      |> filter(is_missing_heading(_, lines))
      |> create_section_findings(message)
  }
}

/// A missing heading that Git removed as a comment gets the message of
/// the comment, but only when the tool knows that Git removes it. The
/// tool asks at most one time, and only when such a heading is there,
/// because the answer can start programs.
fn create_section_findings(
  missing: List(String),
  message: Message,
) -> List(MessageFinding) {
  let comments = map(get_comment_lines(message.comments), trim_end)
  let removed =
    any(missing, is_comment_line(_, comments))
    && is_removed_by_git(message.comments)
  filter_map(missing, create_heading_finding(_, comments:, removed:))
}

/// A heading that the person typed as a comment line is gone only when
/// Git removes the comments. Else Git can keep it, and the hook says
/// nothing.
fn create_heading_finding(
  heading: String,
  comments comments: List(String),
  removed removed: Bool,
) -> Result(MessageFinding, Nil) {
  case is_comment_line(heading, comments), removed {
    False, _ -> Ok(create_section_finding(heading))
    True, True -> Ok(create_comment_finding(heading))
    True, False -> Error(Nil)
  }
}

fn is_comment_line(heading: String, comments: List(String)) -> Bool {
  contains(comments, trim_end(heading))
}

fn is_missing_heading(heading: String, lines: List(String)) -> Bool {
  !contains(lines, trim_end(heading))
}

fn create_comment_finding(heading: String) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the message has the line \""
      <> heading
      <> "\", but with the settings of this repository Git takes it for a comment and removes it: run git config commit.cleanup scissors, or set core.commentChar to a sign that no heading starts with, and commit again",
  )
  |> set_part(trim_end(heading))
}

fn create_section_finding(heading: String) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the text has no line \""
      <> heading
      <> "\": add the section with that heading",
  )
  |> set_part(trim_end(heading))
}

/// A revert that Git wrote, and a commit of a free type, need no template.
fn is_template_needed(
  message: Message,
  settings settings: Settings,
  type_case type_case: LetterCase,
) -> Bool {
  !is_revert(message) && !is_free_type(message.title, settings:, type_case:)
}

fn is_free_type(
  title: String,
  settings settings: Settings,
  type_case type_case: LetterCase,
) -> Bool {
  case parse_header(title), type_case {
    Some(header), AnyCase ->
      any(get_texts(settings, get_free_types_setting()), is_same_in_any_case(
        _,
        header.type_name,
      ))
    Some(header), ExactCase ->
      contains(get_texts(settings, get_free_types_setting()), header.type_name)
    None, _ -> False
  }
}

/// The lines of the body that are a heading of the template, each with the
/// heading it is.
fn get_heading_lines(
  message: Message,
  headings: List(String),
) -> List(BodyLine) {
  get_body_lines(message)
  |> filter(is_heading_line(_, headings))
  |> map(create_trimmed_line)
}

fn is_heading_line(line: BodyLine, headings: List(String)) -> Bool {
  contains(headings, trim_end(line.text))
}

fn create_trimmed_line(line: BodyLine) -> BodyLine {
  BodyLine(..line, text: trim_end(line.text))
}

fn find_section_order_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  find_settings_choice(settings, get_free_type_case_choices())
  |> result.map(is_template_needed(message, settings:, type_case: _))
  |> result.map(find_section_order_problems_when(message, settings:, needed: _))
  |> get_choice_findings
}

fn find_section_order_problems_when(
  message: Message,
  settings settings: Settings,
  needed needed: Bool,
) -> List(MessageFinding) {
  let headings = map(get_texts(settings, get_headings_setting()), trim_end)
  case needed {
    False -> []
    True -> {
      let firsts = get_first_lines(get_heading_lines(message, headings))
      filter_map(firsts, create_order_finding(_, firsts:, headings:))
    }
  }
}

/// The first line of each heading, in the order of the body.
fn get_first_lines(lines: List(BodyLine)) -> List(BodyLine) {
  lines
  |> fold([], add_first_line)
  |> reverse
}

fn add_first_line(seen: List(BodyLine), line: BodyLine) -> List(BodyLine) {
  case any(seen, is_same_text(_, line)) {
    True -> seen
    False -> [line, ..seen]
  }
}

fn is_same_text(first: BodyLine, second: BodyLine) -> Bool {
  first.text == second.text
}

/// A heading that comes before a heading that the template puts first.
fn create_order_finding(
  line: BodyLine,
  firsts firsts: List(BodyLine),
  headings headings: List(String),
) -> Result(MessageFinding, Nil) {
  let earlier = take_while(headings, is_other_text(_, line.text))
  firsts
  |> drop_while(is_at_or_before(_, line.line))
  |> find(has_text_of(_, earlier))
  |> result.map(create_misplaced_heading_finding(_, line))
}

fn is_other_text(heading: String, text: String) -> Bool {
  heading != text
}

fn has_text_of(line: BodyLine, texts: List(String)) -> Bool {
  contains(texts, line.text)
}

fn create_misplaced_heading_finding(
  other: BodyLine,
  line: BodyLine,
) -> MessageFinding {
  create_message_finding(
    line: line.line,
    message: "the heading \""
      <> line.text
      <> "\" comes before \""
      <> other.text
      <> "\", and the list puts it after: move it",
  )
  |> set_part(line.text)
}

fn find_empty_sections(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  find_settings_choice(settings, get_free_type_case_choices())
  |> result.map(is_template_needed(message, settings:, type_case: _))
  |> result.map(find_empty_sections_when(message, settings:, needed: _))
  |> get_choice_findings
}

fn find_empty_sections_when(
  message: Message,
  settings settings: Settings,
  needed needed: Bool,
) -> List(MessageFinding) {
  let headings = map(get_texts(settings, get_headings_setting()), trim_end)
  case needed {
    False -> []
    True -> {
      let lines = get_body_lines(message)
      let text_lines = filter(lines, is_section_text(_, get_footers(lines)))
      get_heading_lines(message, headings)
      |> filter(is_empty_section(_, text_lines:, headings:))
      |> map(create_empty_section_finding)
    }
  }
}

fn create_empty_section_finding(line: BodyLine) -> MessageFinding {
  create_message_finding(
    line: line.line,
    message: "the section \"" <> line.text <> "\" has no text: write it",
  )
  |> set_part(line.text)
}

/// A line with text that stands above the footers.
fn is_section_text(line: BodyLine, footers: List(Footer)) -> Bool {
  has_text(line) && is_above_footers(line, footers)
}

fn is_above_footers(line: BodyLine, footers: List(Footer)) -> Bool {
  case footers {
    [first, ..] -> line.line < first.line
    [] -> True
  }
}

fn has_text(line: BodyLine) -> Bool {
  trim(line.text) != ""
}

/// Whether the line comes before the line `at`.
fn is_before(line: BodyLine, at: Int) -> Bool {
  line.line < at
}

/// Whether the line is the line `at`, or comes before it.
fn is_at_or_before(line: BodyLine, at: Int) -> Bool {
  line.line <= at
}

/// A section has no text when the next line with text is a heading of the
/// template, or there is none.
fn is_empty_section(
  heading: BodyLine,
  text_lines text_lines: List(BodyLine),
  headings headings: List(String),
) -> Bool {
  case drop_while(text_lines, is_at_or_before(_, heading.line)) {
    [] -> True
    [next, ..] -> contains(headings, trim_end(next.text))
  }
}

fn find_text_before_sections(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  find_settings_choice(settings, get_free_type_case_choices())
  |> result.map(is_template_needed(message, settings:, type_case: _))
  |> result.map(find_text_before_sections_when(message, settings:, needed: _))
  |> get_choice_findings
}

fn find_text_before_sections_when(
  message: Message,
  settings settings: Settings,
  needed needed: Bool,
) -> List(MessageFinding) {
  let headings = map(get_texts(settings, get_headings_setting()), trim_end)
  case needed, get_heading_lines(message, headings) {
    True, [first, ..] ->
      get_body_lines(message)
      |> take_while(is_before(_, first.line))
      |> find(has_text)
      |> result.map(create_text_before_finding(_, first.text))
      |> result.map(wrap)
      |> unwrap([])
    _, _ -> []
  }
}

fn create_text_before_finding(
  line: BodyLine,
  heading: String,
) -> MessageFinding {
  create_message_finding(
    line: line.line,
    message: "the body has text before the heading \""
      <> heading
      <> "\": move it into a section",
  )
}

fn find_branch_problems(
  message: Message,
  settings: Settings,
) -> List(MessageFinding) {
  let prefixes = get_texts(settings, get_prefixes_setting())
  let name = message.title
  case is_allowed_branch(name, prefixes:, settings:) {
    True -> []
    False -> [create_branch_finding(name, prefixes)]
  }
}

/// Whether the branch is a base branch, or starts with a prefix.
fn is_allowed_branch(
  name: String,
  prefixes prefixes: List(String),
  settings settings: Settings,
) -> Bool {
  contains(get_texts(settings, get_base_setting()), name)
  || any(prefixes, is_prefixed_name(name, _))
}

/// The name starts with the prefix, and has more after it.
fn is_prefixed_name(name: String, prefix: String) -> Bool {
  starts_with(name, prefix) && length(name) > length(prefix)
}

fn create_branch_finding(
  name: String,
  prefixes: List(String),
) -> MessageFinding {
  create_message_finding(
    line: 1,
    message: "the branch "
      <> name
      <> " does not start with "
      <> join(prefixes, " or ")
      <> " and a name: rename it",
  )
}

fn find_label_problems(
  message: Message,
  _settings: Settings,
) -> List(MessageFinding) {
  case message.labels {
    Some([]) -> [
      create_message_finding(
        line: 1,
        message: "the pull request has no label: add the labels that describe the change",
      ),
    ]
    _ -> []
  }
}

fn set_forbidden_paths(rule: Rule, paths: ForbiddenPaths) -> Rule {
  rule
  |> set_texts(setting: get_forbidden_setting(), value: paths.patterns)
  |> set_texts(setting: get_allowed_setting(), value: paths.allowed)
  |> set_texts(setting: get_path_case_setting(), value: [
    format_letter_case(paths.path_case),
  ])
}

fn get_forbidden_setting() -> TextsSetting {
  create_texts_setting(
    name: "patterns",
    description: "The paths of files that are never in Git, such as **/.env.",
    default: [],
  )
}

fn get_allowed_setting() -> TextsSetting {
  create_texts_setting(
    name: "allowed",
    description: "The paths that are allowed anyway, such as **/.env.example.",
    default: [],
  )
}

fn get_path_case_setting() -> TextsSetting {
  create_choices_setting(get_path_case_choices())
}

fn get_forbidden_paths(
  settings: Settings,
) -> Result(ForbiddenPaths, UnknownChoice) {
  use path_case <- result.map(find_settings_choice(
    settings,
    get_path_case_choices(),
  ))
  ForbiddenPaths(
    patterns: get_texts(settings, get_forbidden_setting()),
    allowed: get_texts(settings, get_allowed_setting()),
    path_case:,
  )
}

fn get_no_ignore_paths(_settings: Settings) -> List(String) {
  []
}

fn find_forbidden_files(
  files: RepositoryFiles,
  settings: Settings,
) -> List(Finding) {
  get_forbidden_paths(settings)
  |> result.map(find_forbidden_in(files, paths: _))
  |> get_repository_choice_findings
}

fn find_forbidden_in(
  files: RepositoryFiles,
  paths paths: ForbiddenPaths,
) -> List(Finding) {
  let tracked =
    get_tracked_files(files)
    |> filter_map(find_forbidden_pattern(_, paths))
    |> map(create_tracked_finding)
  let deleted =
    get_added_files(files)
    |> filter(is_deleted_later)
    |> filter_map(find_forbidden_added(_, paths))
    |> map(create_deleted_finding)
  append(tracked, deleted)
}

fn is_deleted_later(file: AddedFile) -> Bool {
  !file.kept
}

/// The path and the first pattern that names it, when no allowed pattern
/// names it.
fn find_forbidden_pattern(
  path: String,
  paths: ForbiddenPaths,
) -> Result(#(String, String), Nil) {
  case any(paths.allowed, is_path_match(_, path:, path_case: paths.path_case)) {
    True -> Error(Nil)
    False ->
      find(paths.patterns, is_path_match(_, path:, path_case: paths.path_case))
      |> result.map(new(path, _))
  }
}

fn find_forbidden_added(
  file: AddedFile,
  paths: ForbiddenPaths,
) -> Result(#(AddedFile, String), Nil) {
  find_forbidden_pattern(file.path, paths)
  |> result.map(create_added_pair(_, file))
}

fn create_added_pair(
  named: #(String, String),
  file: AddedFile,
) -> #(AddedFile, String) {
  #(file, named.1)
}

fn is_path_match(
  pattern: String,
  path path: String,
  path_case path_case: LetterCase,
) -> Bool {
  case path_case {
    ExactCase -> is_match(pattern, path)
    AnyCase -> is_match(lowercase(pattern), lowercase(path))
  }
}

fn create_tracked_finding(named: #(String, String)) -> Finding {
  let #(path, pattern) = named
  create_file_finding(
    path,
    message: path
      <> " is in Git, and "
      <> pattern
      <> " names files that are never in Git: run git rm --cached "
      <> path
      <> ", which keeps the file on the disk",
  )
}

fn create_deleted_finding(named: #(AddedFile, String)) -> Finding {
  let #(file, pattern) = named
  create_file_finding(
    file.path,
    message: file.path
      <> ", which "
      <> pattern
      <> " names, was added in "
      <> file.commit
      <> " and deleted in a later commit: the file stays in the history, so take it out of the commits of the branch",
  )
}

/// The sample paths that the rule asks Git about: those of each pattern
/// that no allowed pattern names in the exact case. An allowed pattern
/// names fewer paths in the exact case than in any case, so the list holds
/// each sample that the check can need, whatever `path_case` holds.
fn get_sample_paths(settings: Settings) -> List(String) {
  let paths =
    ForbiddenPaths(
      patterns: get_texts(settings, get_forbidden_setting()),
      allowed: get_texts(settings, get_allowed_setting()),
      path_case: ExactCase,
    )
  paths.patterns
  |> flat_map(get_allowed_samples(_, paths))
  |> unique
}

fn get_allowed_samples(pattern: String, paths: ForbiddenPaths) -> List(String) {
  create_samples(pattern)
  |> filter(is_not_allowed(_, paths))
}

fn is_not_allowed(sample: String, paths: ForbiddenPaths) -> Bool {
  !any(paths.allowed, is_path_match(_, path: sample, path_case: paths.path_case))
}

/// Each `*` becomes `x`. Each `**` becomes no folder and one folder `x`,
/// except a last `**`, which stands for a file and becomes `x`.
fn create_samples(pattern: String) -> List(String) {
  split(pattern, "/")
  |> list.reverse
  |> create_sample_segments
  |> map(join(_, "/"))
}

/// The segments come last first, so the first one is the name of the file.
/// A last `**` stands for a file; each other name is read as a folder is.
fn create_sample_segments(segments: List(String)) -> List(List(String)) {
  case segments {
    ["**", ..rest] -> append_to_each(create_folder_samples(rest), "x")
    _ -> create_folder_samples(segments)
  }
}

/// The samples, and each sample with one more folder.
fn add_any_folder(samples: List(List(String))) -> List(List(String)) {
  append(samples, append_to_each(samples, "x"))
}

fn create_folder_samples(segments: List(String)) -> List(List(String)) {
  case segments {
    [] -> [[]]
    ["**", ..rest] -> add_any_folder(create_folder_samples(rest))
    [name, ..rest] ->
      append_to_each(create_folder_samples(rest), replace(name, "*", "x"))
  }
}

fn append_to_each(
  samples: List(List(String)),
  segment: String,
) -> List(List(String)) {
  map(samples, append(_, [segment]))
}

fn find_forbidden_not_ignored(
  files: RepositoryFiles,
  settings: Settings,
) -> List(Finding) {
  get_forbidden_paths(settings)
  |> result.map(find_unignored_in(files, paths: _))
  |> get_repository_choice_findings
}

fn find_unignored_in(
  files: RepositoryFiles,
  paths paths: ForbiddenPaths,
) -> List(Finding) {
  let ignored = get_ignored_paths(files)
  filter_map(paths.patterns, find_unignored_sample(_, paths:, ignored:))
}

/// The first sample of the pattern that Git does not ignore.
fn find_unignored_sample(
  pattern: String,
  paths paths: ForbiddenPaths,
  ignored ignored: List(String),
) -> Result(Finding, Nil) {
  get_allowed_samples(pattern, paths)
  |> find(is_not_in(_, ignored))
  |> result.map(create_unignored_finding(_, pattern))
}

fn is_not_in(sample: String, ignored: List(String)) -> Bool {
  !contains(ignored, sample)
}

fn create_unignored_finding(sample: String, pattern: String) -> Finding {
  create_file_finding(
    ".gitignore",
    message: "Git does not ignore "
      <> sample
      <> ", a path that "
      <> pattern
      <> " names: add "
      <> pattern
      <> " to .gitignore",
  )
}

/// Each text of the setting scope and what it means.
fn get_scope_choices() -> Choices(Scope) {
  Choices(
    name: "scope",
    description: "Whether a title has a scope: needed, optional or none.",
    default: #("optional", OptionalScope),
    others: [#("needed", NeedsScope), #("none", NoScope)],
  )
}

/// Each text of the setting type_case and what it means.
fn get_type_case_choices() -> Choices(LetterCase) {
  Choices(
    name: "type_case",
    description: "Whether the case of the type matters: exact or any.",
    default: #("exact", ExactCase),
    others: [#("any", AnyCase)],
  )
}

/// Each text of the setting breaking_mark and what it means.
fn get_breaking_mark_choices() -> Choices(BreakingMark) {
  Choices(
    name: "breaking_mark",
    description: "Whether a title can have the mark !: allowed or forbidden.",
    default: #("allowed", MarkAllowed),
    others: [#("forbidden", MarkForbidden)],
  )
}

/// Each text of the setting first_letter and what it means.
fn get_first_letter_choices() -> Choices(FirstLetter) {
  Choices(
    name: "first_letter",
    description: "The case of the first letter of the text: any, lower or upper.",
    default: #("any", AnyLetter),
    others: [#("lower", LowerLetter), #("upper", UpperLetter)],
  )
}

/// Each text of the setting token_case and what it means.
fn get_token_case_choices() -> Choices(LetterCase) {
  Choices(
    name: "token_case",
    description: "Whether the case of a footer token matters: exact or any.",
    default: #("any", AnyCase),
    others: [#("exact", ExactCase)],
  )
}

/// Each text of the setting footer and what it means.
fn get_footer_choices() -> Choices(BreakingFooter) {
  Choices(
    name: "footer",
    description: "Whether a title with ! needs the footer BREAKING CHANGE: needed or optional.",
    default: #("optional", FooterOptional),
    others: [#("needed", FooterNeeded)],
  )
}

/// Each text of the setting free_type_case and what it means.
fn get_free_type_case_choices() -> Choices(LetterCase) {
  Choices(
    name: "free_type_case",
    description: "Whether the case of a free type matters: exact or any.",
    default: #("exact", ExactCase),
    others: [#("any", AnyCase)],
  )
}

/// Each text of the setting path_case and what it means.
fn get_path_case_choices() -> Choices(LetterCase) {
  Choices(
    name: "path_case",
    description: "Whether the case of a path matters: exact or any.",
    default: #("any", AnyCase),
    others: [#("exact", ExactCase)],
  )
}

/// The findings, or one finding with the words of an unknown choice.
fn get_choice_findings(
  found: Result(List(MessageFinding), UnknownChoice),
) -> List(MessageFinding) {
  let #(findings, unknown) = partition([found])
  unknown
  |> map(format_unknown_choice)
  |> map(create_message_finding(line: 1, message: _))
  |> append(flatten(findings), _)
}

/// The findings, or one finding with the words of an unknown choice.
fn get_repository_choice_findings(
  found: Result(List(Finding), UnknownChoice),
) -> List(Finding) {
  let #(findings, unknown) = partition([found])
  unknown
  |> map(format_unknown_choice)
  |> map(create_file_finding("gleam.toml", message: _))
  |> append(flatten(findings), _)
}

fn format_footer(footer: BreakingFooter) -> String {
  case footer {
    FooterNeeded -> "needed"
    FooterOptional -> "optional"
  }
}
