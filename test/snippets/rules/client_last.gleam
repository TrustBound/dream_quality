pub type Connection {
  Connection(id: Int)
}

/// Flagged with LastOnly: the connection is first, before the id.
pub fn close(connection: Connection, id: Int) -> Int {
  connection.id + id
}

/// Passes: the connection is the last parameter without a label.
pub fn save_cart(id: Int, connection: Connection, by user: Int) -> Int {
  id + connection.id + user
}
