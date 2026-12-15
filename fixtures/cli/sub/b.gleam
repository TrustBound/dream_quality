pub fn sub_b(result: Result(Int, String)) -> Int {
  case result {
    Error(_) -> 0
    Ok(value) -> value
  }
}
