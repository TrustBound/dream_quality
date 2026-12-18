import dream_quality.{type Rule}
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

/// OwnPackageOnly for `create_own_rule()`, and AnyPackage for a rule
/// that kept the default.
pub fn get_callers() -> InternalCallers {
  get_internal_callers(create_own_rule())
}
