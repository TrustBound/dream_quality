//// The named types inside a type, at every level, from
//// `types.walk_named_types`.

import dream_quality/types.{Function, Named, Tuple, Variable, walk_named_types}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}

pub fn tests() -> TestSuite {
  let int = Named(package: "", module: "gleam", name: "Int", parameters: [])
  let text = Named(package: "", module: "gleam", name: "String", parameters: [])
  let list =
    Named(package: "", module: "gleam", name: "List", parameters: [
      int,
    ])
  let option =
    Named(
      package: "gleam_stdlib",
      module: "gleam/option",
      name: "Option",
      parameters: [
        list,
      ],
    )
  describe("the named types inside a type", [
    it("gives the outer type first, then each type in its parameters", fn() {
      // Act
      let found = walk_named_types(option)

      // Assert
      found
      |> should
      |> be_equal([option, list, int])
      |> or_fail_with("Expected Option(List(Int)), List(Int), then Int")
    }),

    it("gives the return of a function before its parameters", fn() {
      // Act
      let found =
        walk_named_types(Function(parameters: [int, list], return: text))

      // Assert
      found
      |> should
      |> be_equal([text, int, list, int])
      |> or_fail_with("Expected String, Int, List(Int), then Int")
    }),

    it("gives each element of a tuple, and the same type each time", fn() {
      // Act
      let found = walk_named_types(Tuple(elements: [int, Variable(id: 0), int]))

      // Assert
      found
      |> should
      |> be_equal([int, int])
      |> or_fail_with("Expected Int two times, and nothing for the variable")
    }),

    it("gives nothing for a type variable or an empty tuple", fn() {
      // Act
      let found = [
        walk_named_types(Variable(id: 3)),
        walk_named_types(Tuple([])),
      ]

      // Assert
      found
      |> should
      |> be_equal([[], []])
      |> or_fail_with("Expected no named type")
    }),

    it("finds a named type deep inside a function in a tuple", fn() {
      // Act
      let found =
        walk_named_types(
          Tuple(elements: [Function(parameters: [option], return: Variable(1))]),
        )

      // Assert
      found
      |> should
      |> be_equal([option, list, int])
      |> or_fail_with("Expected Option(List(Int)), List(Int), then Int")
    }),
  ])
}
