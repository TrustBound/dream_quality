pub fn taste(x: Int, label: String) -> String {
  case label {
    "café" -> case x {
      1 -> "one"
      _ -> "many"
    }
    _ -> "none"
  }
}
