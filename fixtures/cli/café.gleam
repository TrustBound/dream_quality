pub fn menu_open(emoji: String) -> String {
  case emoji {
    "🎉" -> case emoji {
      "party" -> "🎉"
      _ -> "plain"
    }
    _ -> emoji
  }
}
