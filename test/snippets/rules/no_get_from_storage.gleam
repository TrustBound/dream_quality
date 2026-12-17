import simplifile

/// Flagged: the name hides that it reads a file.
pub fn get_config(path: String) -> Result(String, simplifile.FileError) {
  simplifile.read(path)
}

/// Passes: the verb says that it reads storage.
pub fn load_config(path: String) -> Result(String, simplifile.FileError) {
  simplifile.read(path)
}
