pub fn log_start() -> Int {
  get_level("info")
}

pub fn log_stop() -> Int {
  get_level("error")
}

/// Flagged: a spelling mistake in a call still compiles.
fn get_level(name: String) -> Int {
  case name {
    "info" -> 1
    _ -> 2
  }
}

/// Passes: the compiler checks each level.
pub type Level {
  Info
  Failure
}

pub fn get_level_number(level: Level) -> Int {
  case level {
    Info -> 1
    Failure -> 2
  }
}
