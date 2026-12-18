/// Flagged: a public function that writes no return type.
pub fn get_total(price: Int, count: Int) {
  price * count
}

/// Passes: the public function writes its return type.
pub fn get_tax(price: Int) -> Int {
  get_share(price) / 5
}

/// Passes: a private function can leave the type out.
fn get_share(price: Int) {
  price / 2
}
