import dream_quality/rules/modules.{
  OpaqueTypeAccess, OwnPackageOnly, no_internal_attribute, set_internal_callers,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team that keeps @internal for opaque types, and
/// whose packages never call the @internal code of another package.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    no_internal_attribute(allow: OpaqueTypeAccess)
    |> set_internal_callers(OwnPackageOnly),
  )
}
