pub type Connection {
  Connection(id: Int)
}

/// Flagged: the connection is between two plain parameters.
pub fn save_order(id: Int, connection: Connection, total: Int) -> Int {
  id + connection.id + total
}

/// Passes: the connection is the subject, so it is first.
pub fn close(connection: Connection) -> Int {
  connection.id
}

/// Passes: the connection is the last parameter without a label.
pub fn save_cart(id: Int, connection: Connection, by user: Int) -> Int {
  id + connection.id + user
}
