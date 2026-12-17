import gleam/option.{type Option, None}

pub fn send_welcome(to: String) -> String {
  send_mail(to, None)
}

pub fn send_reset(to: String) -> String {
  send_mail(to, None)
}

/// Flagged: each call gives None for copy_to.
fn send_mail(to: String, copy_to: Option(String)) -> String {
  case copy_to {
    option.Some(copy) -> to <> ", " <> copy
    None -> to
  }
}
