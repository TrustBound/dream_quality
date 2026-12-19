import dream_quality.{type Rule, type RuleProblem}
import dream_quality/rules/modules.{
  type InternalCallers, OpaqueTypeAccess, OwnPackageOnly, get_internal_callers,
  no_internal_attribute, set_internal_callers,
}

/// The rule of a team whose packages never call the @internal code of
/// another package.
pub fn create_own_rule() -> Rule {
  no_internal_attribute(allow: OpaqueTypeAccess)
  |> set_internal_callers(OwnPackageOnly)
}

/// Ok(OwnPackageOnly) for `create_own_rule()`, and Ok(AnyPackage) for a
/// rule that kept the default.
pub fn get_callers() -> Result(InternalCallers, RuleProblem) {
  get_internal_callers(create_own_rule())
}
