import dream_quality.{set_severity}
import dream_quality/rules/code.{few_parameters, no_nested_case, no_panic}
import dream_quality/rules/docs.{fence_language, link_text, module_doc}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_baseline, set_root,
}

/// The standards of a shop with a baseline: only a new or worse problem
/// fails a run.
pub fn get_baseline_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(module_doc())
  |> add_rule(fence_language())
  |> add_rule(link_text(["click here"]))
  |> add_rule(few_parameters(max_unlabelled: 2) |> set_severity(Warn))
  |> add_rule(no_panic() |> set_severity(Off))
  |> set_baseline("standards_baseline")
  |> set_root(root)
}
