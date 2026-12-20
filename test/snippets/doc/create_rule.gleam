import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  create_line_finding, create_rule, get_files, get_source,
}
import gleam/list.{filter_map, flat_map, index_map}
import gleam/string.{contains, split}

/// A rule of your own: no line of a module holds `TODO`.
pub fn no_todo() -> Rule {
  create_rule(
    name: "Team.NoTodo",
    description: "A module holds no TODO.",
    check: OnModules(find_todos),
  )
}

fn find_todos(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_todos_in_file)
}

fn find_todos_in_file(file: File) -> List(Finding) {
  get_source(file)
  |> split("\n")
  |> index_map(get_todo_line)
  |> filter_map(create_todo_finding(file, _))
}

fn get_todo_line(text: String, index: Int) -> #(Int, Bool) {
  #(index + 1, contains(text, "TODO"))
}

fn create_todo_finding(file: File, line: #(Int, Bool)) -> Result(Finding, Nil) {
  case line {
    #(number, True) ->
      Ok(create_line_finding(file, line: number, message: "finish the TODO"))
    #(_, False) -> Error(Nil)
  }
}
