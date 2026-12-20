import gleam/dict.{type Dict}
import gleam/list

/// Flagged: nothing else in the file is named map.
pub fn double(items: List(Int)) -> List(Int) {
  list.map(items, twice)
}

/// Passes: dict.filter and list.filter clash, so both keep the module name.
pub fn keep_big(
  items: List(Int),
  table: Dict(Int, Int),
) -> #(List(Int), Dict(Int, Int)) {
  #(list.filter(items, is_big), dict.filter(table, is_big_entry))
}

fn twice(item: Int) -> Int {
  item * 2
}

fn is_big(item: Int) -> Bool {
  item > 10
}

fn is_big_entry(key: Int, value: Int) -> Bool {
  key + value > 10
}
