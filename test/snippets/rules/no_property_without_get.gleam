pub type Cookie {
  Cookie(name: String, value: String)
}

/// Flagged: the name has no verb.
pub fn cookie_name(cookie: Cookie) -> String {
  cookie.name
}

/// Passes: the name starts with get_.
pub fn get_cookie_value(cookie: Cookie) -> String {
  cookie.value
}
