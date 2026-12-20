import dream_quality/rules/code.{no_kept_capture}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team with the rule `Lint.NoKeptCapture`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_kept_capture())
}
