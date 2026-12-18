import dream_quality.{type Rule}
import dream_quality/rules/modules.{
  type InternalAllowance, NoInternal, OpaqueTypeAccess, get_internal_allowance,
  no_internal_attribute, set_internal_allowance,
}

/// The rule of a team that allows no @internal at all.
pub fn create_strict_rule() -> Rule {
  no_internal_attribute(allow: OpaqueTypeAccess)
  |> set_internal_allowance(NoInternal)
}

/// NoInternal for `create_strict_rule()`.
pub fn get_allowance() -> InternalAllowance {
  get_internal_allowance(create_strict_rule())
}
