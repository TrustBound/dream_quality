//// A copy of a folder that stops at the first file or folder that it
//// cannot read or write, and names it. simplifile 2.7.0 `copy_directory`
//// returns `Ok` when a file inside the folder is not copied, and the
//// copies of `fix` and of the run on the start of a branch must hold each
//// file of the folder.

import gleam/list.{try_each}
import gleam/result.{map_error, try}
import simplifile.{
  type FileError, copy_file, create_directory_all, is_directory, read_directory,
}

/// The file or folder that the copy could not read or write, and why.
pub type FolderCopyError {
  FolderCopyError(path: String, cause: FileError)
}

/// Copies the folder at `from` to `to`, with each file and folder in it.
///
/// Returns the first path that failed, with its cause, and stops there.
pub fn copy_folder(
  at from: String,
  to to: String,
) -> Result(Nil, FolderCopyError) {
  use Nil <- try(convert_file_error_to_copy_error(create_directory_all(to), to))
  use names <- try(convert_file_error_to_copy_error(read_directory(from), from))
  try_each(names, copy_entry(_, from:, to:))
}

fn copy_entry(
  name: String,
  from from: String,
  to to: String,
) -> Result(Nil, FolderCopyError) {
  let source = from <> "/" <> name
  let target = to <> "/" <> name
  use folder <- try(convert_file_error_to_copy_error(
    is_directory(source),
    source,
  ))
  case folder {
    True -> copy_folder(at: source, to: target)
    False ->
      convert_file_error_to_copy_error(
        copy_file(at: source, to: target),
        source,
      )
  }
}

fn convert_file_error_to_copy_error(
  result: Result(a, FileError),
  path: String,
) -> Result(a, FolderCopyError) {
  map_error(result, FolderCopyError(path, _))
}
