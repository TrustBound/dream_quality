pub type IntSetting {
  IntSetting(value: Int)
}

/// Flagged: no verb, and it can fail.
pub fn user_decoder(id: Int) -> Result(Int, Nil) {
  Ok(id)
}

/// Flagged: no verb, and the name does not say which thing it gives.
pub fn strict_depth(value: Int) -> IntSetting {
  IntSetting(value:)
}

/// Passes: the name ends with the last word of its type.
pub fn max_depth_setting(value: Int) -> IntSetting {
  IntSetting(value:)
}

/// Passes: the verb names the job.
pub fn get_depth(setting: IntSetting) -> Int {
  setting.value
}
