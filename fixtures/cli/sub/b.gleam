pub fn sub_b(result: Result(Int, String)) -> Int {
  case load(result) {
    Error(_) -> 0
    Ok(value) -> value
  }
}
