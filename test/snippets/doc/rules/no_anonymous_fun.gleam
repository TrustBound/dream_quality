import dream_quality/rules/erlang.{no_anonymous_fun}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team that writes named functions in Erlang too.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(no_anonymous_fun())
}
