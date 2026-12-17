import dream_quality/standards.{create_standards, get_root, set_root}

/// The folder of the package that the standards check: "..".
pub fn get_checked_folder() -> String {
  create_standards()
  |> set_root("..")
  |> get_root
}
