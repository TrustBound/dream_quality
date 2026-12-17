import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, OnModules,
  create_example, create_finding, create_rule, get_files, get_syntax,
  set_examples, set_why,
}
import glance.{
  type CustomType, type Definition, type Variant, type VariantField,
  LabelledVariantField, NamedType,
}
import gleam/list.{any, filter, flat_map, map}
import gleam/option.{None}

/// No field with the name `total` has the type `Float`.
pub fn no_float_total() -> Rule {
  create_rule(
    name: "Shop.NoFloatTotal",
    description: "A field named `total` is not a `Float`.",
    check: OnModules(find_float_totals),
  )
  |> set_why(
    "A `Float` cannot hold each cent. We lost 3 cents on a real order.",
  )
  |> set_examples([
    create_example(
      path: "src/shop/cart.gleam",
      bad: "pub type Cart { Cart(total: Float) }",
      good: "pub type Cart { Cart(total: Int) }",
    ),
  ])
}

fn find_float_totals(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_in_file)
}

fn find_in_file(file: File) -> List(Finding) {
  get_syntax(file).custom_types
  |> filter(has_float_total)
  |> map(create_total_finding(_, file))
}

fn has_float_total(type_: Definition(CustomType)) -> Bool {
  type_.definition.variants
  |> flat_map(get_fields)
  |> any(is_float_total)
}

fn get_fields(variant: Variant) -> List(VariantField) {
  variant.fields
}

fn is_float_total(field: VariantField) -> Bool {
  case field {
    LabelledVariantField(
      label: "total",
      item: NamedType(name: "Float", module: None, ..),
    ) -> True
    _ -> False
  }
}

fn create_total_finding(type_: Definition(CustomType), file: File) -> Finding {
  create_finding(
    file,
    at: type_.definition.location,
    message: type_.definition.name <> " has a total that is a Float",
  )
}
