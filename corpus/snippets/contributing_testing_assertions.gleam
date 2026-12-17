//// Assertions in dream_test. Shown in docs/contributing/testing.md.

import dream/http/error.{NotFound}
import dream/http/params
import dream/http/request.{Get}
import dream_test/matchers.{
  be_empty, be_equal, be_error, be_false, be_none, be_ok, be_some, be_true,
  contain, contain_string, or_fail_with, should,
}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{type UnitNode, describe, group, it}
import fixtures/request as test_request
import gleam/int
import gleam/option.{Some}

pub fn tests() -> TestSuite {
  describe("assertions", [
    it("checks one value", fn() {
      // All assertions follow the pattern:
      // value |> should() |> matcher() |> or_fail_with("message")
      error.to_status_code(NotFound("User not found"))
      |> should()
      |> be_equal(404)
      |> or_fail_with("Expected 404")
    }),
    it("chains matchers", fn() {
      let request =
        test_request.create_request_with_params(Get, "/users/42", [
          #("id", "42"),
        ])

      // Matchers can be chained:
      params.require_int(request, "id")
      |> should()
      |> be_ok()
      |> be_equal(42)
      |> or_fail_with("Expected id 42")
    }),
    other_matcher_tests(),
  ])
}

fn other_matcher_tests() -> UnitNode {
  group("other matchers", [
    it("has no items in an empty list", fn() {
      []
      |> should()
      |> be_empty()
      |> or_fail_with("Expected an empty list")
    }),
    it("refuses a word as a number", fn() {
      int.parse("eighty")
      |> should()
      |> be_error()
      |> be_equal(Nil)
      |> or_fail_with("Expected Error(Nil)")
    }),
    it("finds that 3 is not even", fn() {
      int.is_even(3)
      |> should()
      |> be_false()
      |> or_fail_with("Expected False")
    }),
    it("gives no number for a word", fn() {
      option.from_result(int.parse("eighty"))
      |> should()
      |> be_none()
      |> or_fail_with("Expected None")
    }),
    it("keeps the port in an option", fn() {
      Some(8080)
      |> should()
      |> be_some()
      |> be_equal(8080)
      |> or_fail_with("Expected Some(8080)")
    }),
    it("finds that 4 is even", fn() {
      int.is_even(4)
      |> should()
      |> be_true()
      |> or_fail_with("Expected True")
    }),
    it("finds a name in a list", fn() {
      ["Ada", "Grace"]
      |> should()
      |> contain("Ada")
      |> or_fail_with("Expected the list to contain Ada")
    }),
    it("finds a name in a greeting", fn() {
      "Hello, Ada!"
      |> should()
      |> contain_string("Ada")
      |> or_fail_with("Expected the text to contain Ada")
    }),
  ])
}
