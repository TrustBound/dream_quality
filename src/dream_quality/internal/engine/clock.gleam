//// The clock that times each rule of a run and each try of `fix`. A check
//// never reads it.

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
