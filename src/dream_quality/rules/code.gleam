//// General rules about the shape of code: how deep a `case` goes, what a
//// `case` does with the reason of an error, and how many parameters have
//// no label. No rule here is on until a team adds it to its standards.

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

/// Makes the rule.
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

/// Makes the rule.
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

/// Makes the rule.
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
