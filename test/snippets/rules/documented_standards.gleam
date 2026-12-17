import dream_quality.{
  create_example, set_examples, set_exclude, set_include, set_link, set_name,
  set_severity, set_why,
}
import dream_quality/rules/code.{few_parameters, no_nested_case, no_panic}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{
  type Standards, add_rule, create_standards, set_document, set_root,
  set_short_document,
}

/// The standards of a shop that write STANDARDS.md and STANDARDS_SHORT.md
/// at each full run in the package at `root`.
pub fn get_documented_standards(root: String) -> Standards {
  create_standards()
  |> add_rule(
    no_nested_case(max_depth: 1)
    |> set_why(
      "Each level adds a condition that the reader must remember. A function gives that condition a name.",
    )
    |> set_examples([
      create_example(
        path: "src/shop/cart.gleam",
        bad: "pub fn get_price(open: Bool, member: Bool) -> Int {\n  case open {\n    True ->\n      case member {\n        True -> 1\n        False -> 2\n      }\n    False -> 0\n  }\n}\n",
        good: "pub fn get_price(open: Bool, member: Bool) -> Int {\n  case open, member {\n    True, True -> 1\n    True, False -> 2\n    False, _ -> 0\n  }\n}\n\npub fn get_fence() -> String {\n  \"\n```gleam\n\"\n}\n",
      ),
    ])
    |> set_link("https://example.com/shop/nested-case"),
  )
  |> add_rule(
    few_parameters(max_unlabelled: 2)
    |> set_severity(Warn)
    |> set_exclude(["test/**"]),
  )
  |> add_rule(
    few_parameters(max_unlabelled: 4)
    |> set_name("Functions.FewParametersInTests")
    |> set_include(["test/**"]),
  )
  |> add_rule(no_panic() |> set_severity(Off))
  |> set_document("STANDARDS.md")
  |> set_short_document("STANDARDS_SHORT.md")
  |> set_root(root)
}
