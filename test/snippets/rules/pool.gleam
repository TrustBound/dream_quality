pub type Pool {
  Pool(size: Int)
}

/// Flagged: the module is the namespace, so `pool.pool_size` says pool
/// twice.
pub fn pool_size(pool: Pool) -> Int {
  pool.size
}

/// Passes: the name starts with a verb, so a caller writes `pool.get_size`.
pub fn get_size(pool: Pool) -> Int {
  pool.size
}

/// Passes: a conversion from the module's own type may start with the
/// module name.
pub fn pool_to_string(pool: Pool) -> String {
  "pool of " <> int_to_string(pool.size)
}

fn int_to_string(size: Int) -> String {
  case size {
    1 -> "1"
    _ -> "many"
  }
}
