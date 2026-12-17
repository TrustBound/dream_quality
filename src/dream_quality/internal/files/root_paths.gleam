//// The path of a file under the root of the package. With the root `.`,
//// the path stays as it is, so that no message prints `./` before it.

/// The path of `path` under `root`.
pub fn join_root(root: String, path: String) -> String {
  case root {
    "." -> path
    _ -> root <> "/" <> path
  }
}
