import dream_quality/standards.{
  create_standards, get_base_branch, get_baseline, set_base_branch, set_baseline,
}
import gleam/option.{type Option}

/// The folder of the baseline and the branch that `check` compares with,
/// as `#(Some("standards_baseline"), "develop")`.
pub fn get_baseline_settings() -> #(Option(String), String) {
  let standards =
    create_standards()
    |> set_baseline("standards_baseline")
    |> set_base_branch("develop")
  #(get_baseline(standards), get_base_branch(standards))
}
