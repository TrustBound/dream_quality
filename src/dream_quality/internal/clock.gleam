//// The clock that times each rule of a run. Only the engine reads it, and
//// a check never does.

/// The unit of the clock, which Erlang names `microsecond`.
type TimeUnit {
  Microsecond
}

/// The time of a clock that only goes forward, in microseconds. Only the
/// difference of two readings has a meaning.
pub fn get_microseconds() -> Int {
  get_monotonic_time(Microsecond)
}

@external(erlang, "erlang", "monotonic_time")
fn get_monotonic_time(unit: TimeUnit) -> Int
