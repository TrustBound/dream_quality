pub fn hidden_case(x: Int) -> Int {
  case x {
    1 -> case x {
      _ -> 2
    }
    _ -> 3
  }
}
