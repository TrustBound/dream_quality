import dream_quality/result.{
  type RunResult, create_run_result, get_package_folder, set_package_folder,
}

/// The run of a package in the folder `shop/` of its repository.
pub fn create_shop_run() -> RunResult {
  create_run_result(rules: [], problems: [], diagnostics: [])
  |> set_package_folder("shop/")
}

/// The path of a file of the package from the root of the repository, as
/// GitHub needs it: "shop/src/cart.gleam"
pub fn get_repository_path(run: RunResult, path: String) -> String {
  get_package_folder(run) <> path
}
