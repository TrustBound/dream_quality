pub fn mixed_open(result: Result(Int, String)) -> Int {
  case result {
    Error(_) -> 0
    Ok(value) -> case value {
      1 -> 1
      _ -> 2
    }
  }
}
