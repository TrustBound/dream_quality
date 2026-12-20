pub fn get_price(size: Int, color: Int, is_sale: Bool) -> Int {
  case size {
    1 ->
      case color {
        1 ->
          case is_sale {
            True -> 5
            False -> 10
          }
        _ -> 12
      }
    _ -> 20
  }
}
