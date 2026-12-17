import gleam/int
import gleam/io

pub type PortError {
  NotANumber(text: String)
}

/// Flagged: the fallback hides why the port could not be read.
pub fn parse_port(text: String) -> Result(Int, PortError) {
  case parse_port_number(text) {
    Ok(port) -> Ok(port)
    Error(_) -> Ok(8080)
  }
}

/// Passes: the reason goes up to the caller.
pub fn parse_port_or_fail(text: String) -> Result(Int, PortError) {
  case parse_port_number(text) {
    Ok(port) -> Ok(port)
    Error(reason) -> Error(reason)
  }
}

/// Passes: the `Result` has a name first, and the name keeps the reason.
pub fn parse_port_after_log(text: String) -> Int {
  let parsed = parse_port_number(text)
  log_failure(parsed)
  case parsed {
    Ok(port) -> port
    Error(_) -> 8080
  }
}

/// Passes: `int.parse` fails with `Nil`, so there is no reason to keep.
pub fn parse_port_or_default(text: String) -> Int {
  case int.parse(text) {
    Ok(port) -> port
    Error(Nil) -> 8080
  }
}

fn log_failure(parsed: Result(Int, PortError)) -> Nil {
  case parsed {
    Ok(_) -> Nil
    Error(NotANumber(text:)) -> io.println_error("not a port: " <> text)
  }
}

fn parse_port_number(text: String) -> Result(Int, PortError) {
  case int.parse(text) {
    Ok(port) -> Ok(port)
    Error(Nil) -> Error(NotANumber(text:))
  }
}
