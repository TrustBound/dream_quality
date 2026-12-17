//// Lines of Gleam for the tests of definition and file exceptions: each
//// function has one problem of one rule, on a known line.

/// A function of 8 lines with a case nested inside a case on its third
/// line.
pub fn get_nested_function(name: String) -> List(String) {
  [
    "pub fn " <> name <> "(x: Int) -> Int {",
    "  case x {",
    "    1 -> case x {",
    "      _ -> 2",
    "    }",
    "    _ -> 3",
    "  }",
    "}",
  ]
}

/// A function of 6 lines that drops the reason of the error of a call on
/// its fourth line.
pub fn get_discard_function(name: String) -> List(String) {
  [
    "pub fn " <> name <> "(text: String) -> Int {",
    "  case int.parse(text) {",
    "    Ok(value) -> value",
    "    Error(_) -> 0",
    "  }",
    "}",
  ]
}
