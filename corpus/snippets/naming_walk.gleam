//// Naming conventions: walk
////
//// `walk_{noun}` visits every part of a nested value, at every level.

import gleam/list

pub type Folder {
  Folder(files: List(String), folders: List(Folder))
}

pub fn walk_folder(folder: Folder) -> List(String) {
  list.append(folder.files, list.flat_map(folder.folders, walk_folder))
}

pub fn get_folder(folder: Folder) -> List(String) {
  walk_folder(folder)
}
