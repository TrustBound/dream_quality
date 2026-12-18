//// The package and the settings of the tests of rule packages.

import dream_quality.{create_int_setting}

import fixtures/packages.{create_package_with}

pub const three_source =
  "pub fn add(a: Int, b: Int, c: Int) -> Int {
  a + b + c
}
"

pub const nested_source =
  "pub fn grade(score: Int) -> String {
  case score {
    1 -> case score {
      _ -> \"low\"
    }
    _ -> \"high\"
  }
}
"

/// The package `shop_cart`, with a nested case, a function with three
/// parameters and its test.
pub fn create_shop_package(name: String) -> String {
  create_package_with(name, [
    #(
      "gleam.toml",
      "name = \"shop_cart\"\n\n[dependencies]\nshop_web = \"1.0.0\"\n",
    ),
    #("src/grade.gleam", nested_source),
    #("src/add.gleam", three_source),
    #("test/add_test.gleam", three_source),
  ])
}

/// The setting `max_unlabelled` of a rule of the tests.
pub fn code_limit_setting() {
  create_int_setting(
    name: "max_unlabelled",
    description: "The most parameters without a label.",
    default: 0,
    minimum: 0,
  )
}
