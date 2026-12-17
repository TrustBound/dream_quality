//// Naming conventions: Retrieval
////
//// `get_{noun}` gets a part out of a value: an item from a collection, or a
//// property of one item. A lookup that would have the same name as a
//// property says what it searches by.

import dream/http.{type Cookie, type Header, type Request}
import gleam/option.{type Option}

pub type RequestDetails {
  RequestDetails(
    content_type: Option(String),
    session: Option(Cookie),
    page: Option(String),
  )
}

pub fn summarize_request(request: Request) -> RequestDetails {
  let content_type = http.get_header(request.headers, "Content-Type")
  let session = http.get_cookie(request.cookies, "session")
  let page = http.get_query_param(request.query, "page")
  RequestDetails(content_type:, session:, page:)
}

pub fn list_names(cookie: Cookie, header: Header) -> List(String) {
  let cookie_name = http.get_cookie_name(cookie)
  let header_name = http.get_header_name(header)
  [cookie_name, header_name]
}

pub fn list_values(cookie: Cookie, header: Header) -> List(String) {
  let cookie_value = http.get_cookie_value(cookie)
  let header_value = http.get_header_value(header)
  [cookie_value, header_value]
}

pub fn find_theme(cookies: List(Cookie)) -> Option(String) {
  http.get_cookie_value_by_name(cookies, "theme")
}

// A property name with no verb
pub fn cookie_name(cookie: Cookie) -> String {
  http.get_cookie_name(cookie)
}
