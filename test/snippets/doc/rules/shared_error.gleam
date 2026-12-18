import dream_quality/rules/api.{shared_error}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The standards of a team whose packages map their errors to
/// `dream_errors.Error`.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    shared_error(module: "dream_errors", name: "Error", packages: [
      "shop",
      "shop_store",
    ]),
  )
}
