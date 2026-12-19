//// The proof of a move. A line of the baseline follows a definition to a
//// new place only when Git proves it: the old place is gone, and its code
//// in Git is the same as the code of one definition now, except for its
//// own name (see `get_item_code`). That place must have no line yet. In all other cases the
//// lines stay, and the run names the place that is gone.

import dream_quality/internal/baseline/baseline_files.{
  type BaselineLine, set_line_place,
}
import dream_quality/internal/baseline/branch.{type Repository, load_commit_file}
import dream_quality/internal/baseline/comparison.{get_gone_places}
import dream_quality/internal/baseline/places.{
  type Item, find_item, get_item_code, get_items,
}
import dream_quality/internal/files/root_paths.{join_root}
import dream_quality/internal/system/failure.{
  type Failure, ReadFailed, load_text,
}
import dream_quality/result.{type GonePlace, GoneFile, GoneItem} as _run_result
import gleam/dict.{type Dict, delete, get, insert, to_list}
import gleam/list.{
  any, append, filter, flat_map, flatten, fold, map, partition, try_map, unique,
}
import gleam/option.{type Option, None, Some, from_result, values}
import gleam/result.{map as map_result, try, unwrap}
import glexer/token.{type Token}
import simplifile.{Enoent, read}

/// Where the run reads the old version of a file.
pub type OldFiles {
  /// The last commit: Git shows the file at `HEAD`.
  LastCommit(repository: Repository)
  /// The copy of the package at the commit where the branch began.
  CopiedCommit(root: String)
  /// The package is not in Git, so no line moves.
  NoOldFiles
}

/// Where the files are, now and before.
type Reader {
  Reader(root: String, old_files: OldFiles)
}

/// A proven move of the lines of one place.
type Move {
  Move(path: String, place: String, new_path: String, new_place: String)
}

/// The lines, with the lines of each proven move at their new place.
/// `items` has the definitions of each file now, by its path from `root`.
pub fn apply_moves(
  lines: Dict(String, List(BaselineLine)),
  items items: Dict(String, List(Item)),
  root root: String,
  old_files old_files: OldFiles,
) -> Result(Dict(String, List(BaselineLine)), Failure) {
  get_gone_places(lines, items:)
  |> flat_map(get_gone_item_places(_, lines))
  |> try_map(find_move(_, lines:, items:, read: Reader(root:, old_files:)))
  |> map_result(values)
  |> map_result(fold(_, lines, apply_move))
}

/// The path and the place of each line of a place that is gone. Of a file
/// that is gone, each place of its lines.
fn get_gone_item_places(
  gone: GonePlace,
  lines: Dict(String, List(BaselineLine)),
) -> List(#(String, String)) {
  case gone {
    GoneItem(path:, place:, ..) -> [#(path, place)]
    GoneFile(path:, ..) ->
      get(lines, path)
      |> unwrap([])
      |> map(get_line_place)
      |> unique
      |> map(create_pair(path, _))
  }
}

fn get_line_place(line: BaselineLine) -> String {
  line.place
}

fn create_pair(path: String, place: String) -> #(String, String) {
  #(path, place)
}

/// The one definition now with the code of the old place. Two or more
/// with that code prove nothing, and neither does an old file that is not
/// there or has no such place.
fn find_move(
  gone: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
  items items: Dict(String, List(Item)),
  read read: Reader,
) -> Result(Option(Move), Failure) {
  let #(path, place) = gone
  use old_source <- try(load_old_source(read.old_files, path))
  case old_source {
    None -> Ok(None)
    Some(source) ->
      find_item(get_items(path, source), place)
      |> from_result
      |> find_moved_item(source:, gone:, lines:, items:, read:)
  }
}

fn find_moved_item(
  found: Option(Item),
  source source: String,
  gone gone: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
  items items: Dict(String, List(Item)),
  read read: Reader,
) -> Result(Option(Move), Failure) {
  case found {
    None -> Ok(None)
    Some(item) -> {
      let code = get_item_code(source, item)
      use places <- try(
        try_map(to_list(items), get_same_code_places(_, code:, root: read.root)),
      )
      Ok(find_single_move(flatten(places), gone:, lines:))
    }
  }
}

fn find_single_move(
  places: List(#(String, String)),
  gone gone: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
) -> Option(Move) {
  case places {
    [place] -> create_move(gone, to: place, lines:)
    _ -> None
  }
}

/// A place with lines already is not a new name of the old place.
fn create_move(
  gone: #(String, String),
  to to: #(String, String),
  lines lines: Dict(String, List(BaselineLine)),
) -> Option(Move) {
  let #(new_path, new_place) = to
  case has_place_lines(lines, path: new_path, place: new_place) {
    True -> None
    False -> Some(Move(path: gone.0, place: gone.1, new_path:, new_place:))
  }
}

fn has_place_lines(
  lines: Dict(String, List(BaselineLine)),
  path path: String,
  place place: String,
) -> Bool {
  get(lines, path)
  |> unwrap([])
  |> any(is_at_place(_, place))
}

fn is_at_place(line: BaselineLine, place: String) -> Bool {
  line.place == place
}

/// The places of one file now whose code is `code`.
fn get_same_code_places(
  entry: #(String, List(Item)),
  code code: List(Token),
  root root: String,
) -> Result(List(#(String, String)), Failure) {
  let #(path, items) = entry
  use source <- try(load_text(join_root(root, path)))
  filter(items, has_code(_, source:, code:))
  |> map(get_item_pair(_, path))
  |> Ok
}

fn has_code(item: Item, source source: String, code code: List(Token)) -> Bool {
  get_item_code(source, item) == code
}

fn get_item_pair(item: Item, path: String) -> #(String, String) {
  #(path, item.name)
}

/// The text of a file before, or `None` when it was not there.
fn load_old_source(
  old_files: OldFiles,
  path: String,
) -> Result(Option(String), Failure) {
  case old_files {
    LastCommit(repository:) -> load_commit_file(repository, path)
    CopiedCommit(root:) -> load_copied_file(join_root(root, path))
    NoOldFiles -> Ok(None)
  }
}

fn load_copied_file(path: String) -> Result(Option(String), Failure) {
  case read(path) {
    Ok(text) -> Ok(Some(text))
    Error(Enoent) -> Ok(None)
    Error(cause) -> Error(ReadFailed(path, cause))
  }
}

fn apply_move(
  lines: Dict(String, List(BaselineLine)),
  move: Move,
) -> Dict(String, List(BaselineLine)) {
  let #(moving, staying) =
    get(lines, move.path)
    |> unwrap([])
    |> partition(is_at_place(_, move.place))
  let kept = set_path_lines(lines, path: move.path, path_lines: staying)
  get(kept, move.new_path)
  |> unwrap([])
  |> append(map(moving, set_line_place(_, move.new_place)))
  |> set_path_lines(kept, path: move.new_path, path_lines: _)
}

fn set_path_lines(
  lines: Dict(String, List(BaselineLine)),
  path path: String,
  path_lines path_lines: List(BaselineLine),
) -> Dict(String, List(BaselineLine)) {
  case path_lines {
    [] -> delete(lines, path)
    _ -> insert(lines, path, path_lines)
  }
}
