import dream_quality.{
  type File, type Finding, Edit, Fix, Unsafe, add_fix, create_finding, get_path,
}
import glance.{type Span}

/// A finding on a `Float` total, with a fix that makes the type `Int`. The
/// fix changes the API, so it runs only with `fix --unsafe`.
pub fn create_float_finding(file: File, type_: Span) -> Finding {
  create_finding(file, at: type_, message: "this total is a Float")
  |> add_fix(
    Fix(
      title: "Count cents",
      safety: Unsafe(because: "the type of the field changes"),
      edits: [Edit(path: get_path(file), span: type_, text: "Int")],
    ),
  )
}
