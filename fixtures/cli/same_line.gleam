pub fn f(result: Result(Result(Int, String), Nil)) -> Int {
  case result { Ok(inner) -> case load(inner) { Error(_) -> 0 Ok(v) -> v } Error(Nil) -> 1 }
}
