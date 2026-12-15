pub fn classify(x: Int) -> String {
  case x {
    0 -> "zero"
    _ ->
      case x {
        1 -> "one"
        _ -> "many"
      }
  }
}
