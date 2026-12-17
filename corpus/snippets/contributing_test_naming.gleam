//// Test naming: each name states the behavior, not how it is tested.
//// Shown in docs/contributing/contributing.md.

import dream/http/error.{BadRequest, InternalServerError, NotFound}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{type UnitNode, describe, group, it}

pub fn tests() -> TestSuite {
  describe("HTTP errors", [status_tests(), message_tests()])
}

fn status_tests() -> UnitNode {
  group("status codes", [
    it("answers 404 when the resource does not exist", fn() {
      // Arrange
      let missing_user = NotFound("User not found")

      // Act
      let status = error.to_status_code(missing_user)

      // Assert
      status
      |> should()
      |> be_equal(404)
      |> or_fail_with("Expected 404")
    }),
  ])
}

fn message_tests() -> UnitNode {
  group("messages", [
    it("keeps the reason that a request is refused", fn() {
      // Arrange
      let refused = BadRequest("Invalid email format")

      // Act
      let reason = error.get_error_message(refused)

      // Assert
      reason
      |> should()
      |> be_equal("Invalid email format")
      |> or_fail_with("Expected the reason of the refused request")
    }),
    it("keeps the reason of a server failure", fn() {
      // Arrange
      let failure = InternalServerError("Database connection failed")

      // Act
      let reason = error.get_error_message(failure)

      // Assert
      reason
      |> should()
      |> be_equal("Database connection failed")
      |> or_fail_with("Expected the reason of the server failure")
    }),
  ])
}
