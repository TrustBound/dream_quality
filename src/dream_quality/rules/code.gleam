//// Optional rules about the shape of code: how deep a `case` goes, what a
//// `case` does with the reason of an error, and how many parameters have no
//// label. No rule is on until a team adds it to its standards.

import dream_quality.{
  type File, type Files, type Finding, type IntSetting, type Rule, type Settings,
  OnModules, create_finding, create_int_setting, create_rule, get_files, get_int,
  get_syntax, set_int,
}
import dream_quality/internal/walker.{
  get_dropped_reason_spans, get_nested_case_spans, walk_case_sites,
}
import glance.{type Definition, type Function, type FunctionParameter}
import gleam/int
import gleam/list
import gleam/option.{None}
import gleam/order

/// Makes the rule `Lint.NoNestedCase`: a `case` inside another `case` goes into
/// a function of its own, with a name that says what the inner choice is about.
///
/// Returns the rule with the setting `max_depth`: the most levels of `case`
/// inside one another, at least 1. With 1, no `case` can hold another `case`.
///
/// ### Pick the optional rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// The optional rules of the tool, with one `case` allowed inside another,
/// /// and at most three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_nested_case(max_depth max_depth: Int) -> Rule {
  create_rule(
    name: "Lint.NoNestedCase",
    description: "Factor a nested case into a helper.",
    check: OnModules(find_nested_cases),
  )
  |> set_int(max_depth_setting(), max_depth)
}

fn max_depth_setting() -> IntSetting {
  create_int_setting(
    name: "max_depth",
    description: "The most levels of case inside one another.",
    default: 1,
    minimum: 1,
  )
}

fn find_nested_cases(files: Files, settings: Settings) -> List(Finding) {
  let max_depth = get_int(settings, max_depth_setting())
  list.flat_map(get_files(files), find_nested_cases_in_file(_, max_depth))
}

fn find_nested_cases_in_file(file: File, max_depth: Int) -> List(Finding) {
  walk_case_sites(get_syntax(file))
  |> get_nested_case_spans(max_depth)
  |> list.map(create_finding(
    file,
    at: _,
    message: "case nested inside case, factor it into a helper",
  ))
}

/// Makes the rule `Lint.NoErrorDiscard`: a `case` directly on a call names the
/// reason of each `Error`, and does not write `Error(_)`. When the call gives
/// no reason, the code writes `Error(Nil)`.
///
/// Returns the rule. It has no setting.
///
/// ### Pick the optional rules <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/pick_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{type Rule}
/// import dream_quality/rules/code.{
///   few_parameters, no_error_discard, no_nested_case,
/// }
/// import dream_quality/rules/names.{no_module_prefix}
///
/// /// The optional rules of the tool, with one `case` allowed inside another,
/// /// and at most three parameters without a label.
/// pub fn get_rules() -> List(Rule) {
///   [
///     no_nested_case(max_depth: 2),
///     no_error_discard(),
///     no_module_prefix(),
///     few_parameters(max_unlabelled: 3),
///   ]
/// }
/// ```
pub fn no_error_discard() -> Rule {
  create_rule(
    name: "Lint.NoErrorDiscard",
    description: "A case directly on a call names the reason of each Error.",
    check: OnModules(find_dropped_reasons),
  )
}

fn find_dropped_reasons(files: Files, _settings: Settings) -> List(Finding) {
  list.flat_map(get_files(files), find_dropped_reasons_in_file)
}

fn find_dropped_reasons_in_file(file: File) -> List(Finding) {
  get_dropped_reason_spans(get_syntax(file))
  |> list.map(create_finding(
    file,
    at: _,
    message: "This pattern drops the reason. Name it and use it. If there is no reason, write `Error(Nil)`.",
  ))
}

/// Makes the rule `Functions.FewParameters`: a function with more parameters
/// without a label than the most labels them, or takes a record.
///
/// Returns the rule with the setting `max_unlabelled`: the most parameters
/// without a label in one function, at least 0.
///
/// ### Run one rule twice <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/rule_copy.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality.{
///   type Rule, set_exclude, set_include, set_name, set_severity,
/// }
/// import dream_quality/rules/code.{few_parameters}
/// import dream_quality/severity.{Warn}
///
/// /// Two copies of one rule: at most 2 parameters without a label outside
/// /// the tests, and at most 4 in the tests, as a warning.
/// pub fn get_parameter_rules() -> List(Rule) {
///   let tests = ["test/**"]
///   [
///     few_parameters(max_unlabelled: 2) |> set_exclude(tests),
///     few_parameters(max_unlabelled: 4)
///       |> set_name("Functions.FewParametersInTests")
///       |> set_include(tests)
///       |> set_severity(Warn),
///   ]
/// }
/// ```
pub fn few_parameters(max_unlabelled max_unlabelled: Int) -> Rule {
  create_rule(
    name: "Functions.FewParameters",
    description: "A function with many parameters labels them, or takes a record.",
    check: OnModules(find_unlabelled_parameters),
  )
  |> set_int(max_unlabelled_setting(), max_unlabelled)
}

fn max_unlabelled_setting() -> IntSetting {
  create_int_setting(
    name: "max_unlabelled",
    description: "The most parameters without a label in one function.",
    default: 2,
    minimum: 0,
  )
}

fn find_unlabelled_parameters(
  files: Files,
  settings: Settings,
) -> List(Finding) {
  let max_unlabelled = get_int(settings, max_unlabelled_setting())
  list.flat_map(get_files(files), find_unlabelled_parameters_in_file(
    _,
    max_unlabelled,
  ))
}

fn find_unlabelled_parameters_in_file(
  file: File,
  max_unlabelled: Int,
) -> List(Finding) {
  get_syntax(file).functions
  |> list.sort(compare_locations)
  |> list.filter_map(find_unlabelled_parameters_in_function(
    file: file,
    definition: _,
    most: max_unlabelled,
  ))
}

fn compare_locations(
  a: Definition(Function),
  b: Definition(Function),
) -> order.Order {
  int.compare(a.definition.location.start, b.definition.location.start)
}

fn find_unlabelled_parameters_in_function(
  file file: File,
  definition definition: Definition(Function),
  most max_unlabelled: Int,
) -> Result(Finding, Nil) {
  let function = definition.definition
  let count = list.count(function.parameters, is_unlabelled)
  case count > max_unlabelled {
    True ->
      Ok(create_finding(
        file,
        at: function.location,
        message: format_unlabelled_message(function.name, count, max_unlabelled),
      ))
    False -> Error(Nil)
  }
}

fn is_unlabelled(parameter: FunctionParameter) -> Bool {
  parameter.label == None
}

fn format_unlabelled_message(
  name name: String,
  count count: Int,
  most most: Int,
) -> String {
  name
  <> " has "
  <> int.to_string(count)
  <> " parameters without a label, the most is "
  <> int.to_string(most)
  <> ": label them, or take a record"
}
