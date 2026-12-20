import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/unit.{it}
import gleam/list

/// Flagged: the sum and its assertion are one pipe, under no line.
pub fn adds_in_one_pipe() {
  it("adds the prices", fn() {
    list.fold([1, 2], 0, add)
    |> should
    |> be_equal(3)
    |> or_fail_with("Expected 3")
  })
}

/// Passes: the sum has a name, and each line has a statement under it.
pub fn adds_with_a_name() {
  it("adds the prices", fn() {
    // Arrange
    let prices = [1, 2]

    // Act
    let total = list.fold(prices, 0, add)

    // Assert
    total
    |> should
    |> be_equal(3)
    |> or_fail_with("Expected 3")
  })
}

fn add(total: Int, price: Int) -> Int {
  total + price
}
