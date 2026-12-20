//// Optional rules about doc comments: each module has a `////` comment,
//// and each public function, type, constructor and constant in `src` has a
//// `///` comment. No rule is on until a team adds it to its standards.
////
//// A hidden module needs no doc comment for its public items. The rules read
//// which modules are hidden from the line `internal_modules` of the
//// `gleam.toml` of their package; without the line, Gleam hides the modules
//// under `<package>/internal/`. When `gleam.toml` cannot say whether a module
//// is hidden, because it is missing or does not parse, or because a pattern
//// has `?`, `[`, `{`, `\` or `!` or a `**` that may or may not match the
//// module, each rule gives one problem on `gleam.toml` that names the modules
//// and the patterns, and reports nothing else for those modules.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Settings, type TextFile,
  type Texts, type TextsSetting, OnModules, OnModulesAndTexts, OnTexts, Source,
  add_fix, create_file_finding, create_finding, create_line_finding, create_rule,
  create_text_finding, create_texts_setting, get_files, get_kind, get_paths,
  get_source, get_syntax, get_text, get_text_files, get_text_path, get_texts,
  set_ordered, set_texts,
}
import dream_quality/internal/hidden/visibility.{
  find_unplaced_findings, is_visible,
}
import dream_quality/internal/rule_fixes/guide_contents.{get_contents_fix}
import dream_quality/internal/rule_fixes/section_order.{
  type RankedLine, RankedLine, get_order_fix,
}
import dream_quality/internal/syntax/calls.{has_internal_attribute}
import dream_quality/internal/syntax/comments.{
  type Tokens, create_tokens, get_constructor_docs, get_definition_spans,
  get_doc_comment, has_module_comment,
}
import dream_quality/internal/syntax/tree.{
  compare_function_places, get_constant_name, get_function_name,
}
import dream_quality/markdown.{
  type Block, type Link, Fence, Heading, HtmlLink, ImageLink, TextLink,
  get_block_links, get_plain_text, parse_markdown,
}
import glance.{
  type Constant, type CustomType, type Definition, type Function, type Module,
  type Span, type TypeAlias, Public,
}
import gleam/bool.{negate}
import gleam/int.{compare}
import gleam/list.{
  any, append, contains, drop, filter, filter_map, find, flat_map, fold,
  index_map, map, reverse, sort, wrap,
}
import gleam/order.{type Order}
import gleam/pair.{new}
import gleam/result.{is_error, try, unwrap}
import gleam/string.{
  contains as contains_text, drop_start, ends_with, join, length, lowercase,
  split, split_once, starts_with, trim,
}

/// A `##` heading on the list, with its line and its place in the list.
type RankedSection {
  RankedSection(text: String, line: Int, rank: Int)
}

/// A file with its tokens and the spans of its definitions, read once for
/// the search of doc comments.
type DocFile {
  DocFile(file: File, module: Module, tokens: Tokens, spans: List(Span))
}

/// Makes the rule `Docs.ModuleDoc`: each module in `src` has a `////`
/// comment.
///
/// Returns the rule. It has no setting. It checks every module in `src`,
/// also a hidden one.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/module_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{module_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ModuleDoc`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(module_doc())
/// }
/// ```
pub fn module_doc() -> Rule {
  create_rule(
    name: "Docs.ModuleDoc",
    description: "Each module in src has a //// comment.",
    check: OnModules(find_modules_without_doc),
  )
}

/// Makes the rule `Docs.FunctionDoc`: each public function in `src` has a
/// doc comment.
///
/// Returns the rule. It has no setting. It skips the modules that the line
/// `internal_modules` of the `gleam.toml` of their package hides, or the
/// modules under `<package>/internal/` when it has no such line, and a function
/// with `@internal`, which is not in the docs. A function with a definition for
/// each `@target` has one place in the docs, so one doc comment for its name is
/// enough.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/function_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{function_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.FunctionDoc`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(function_doc())
/// }
/// ```
pub fn function_doc() -> Rule {
  create_rule(
    name: "Docs.FunctionDoc",
    description: "Each public function in src has a doc comment.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "**/gleam.toml"],
      find: find_functions_without_doc,
    ),
  )
}

/// Makes the rule `Docs.TypeDoc`: each public type and type alias in `src`
/// has a doc comment.
///
/// Returns the rule. It has no setting. It skips the modules that the line
/// `internal_modules` of the `gleam.toml` of their package hides, or the
/// modules under `<package>/internal/` when it has no such line, and a type
/// with `@internal`, which is not in the docs.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/type_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{type_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.TypeDoc`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(type_doc())
/// }
/// ```
pub fn type_doc() -> Rule {
  create_rule(
    name: "Docs.TypeDoc",
    description: "Each public type in src has a doc comment.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "**/gleam.toml"],
      find: find_types_without_doc,
    ),
  )
}

/// Makes the rule `Docs.ConstructorDoc`: each constructor of a public type
/// in `src` has a doc comment.
///
/// Returns the rule. It has no setting. Nobody outside the module sees the
/// constructors of an opaque type, so the rule skips it. It skips the modules
/// that the line `internal_modules` of the `gleam.toml` of their package hides,
/// or the modules under `<package>/internal/` when it has no such line, and a
/// type with `@internal`, which is not in the docs. A doc comment on a field
/// does not count for the constructor.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/constructor_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{constructor_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ConstructorDoc`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(constructor_doc())
/// }
/// ```
pub fn constructor_doc() -> Rule {
  create_rule(
    name: "Docs.ConstructorDoc",
    description: "Each constructor of a public type in src has a doc comment.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "**/gleam.toml"],
      find: find_constructors_without_doc,
    ),
  )
}

/// Makes the rule `Docs.ConstantDoc`: each public constant in `src` has a
/// doc comment.
///
/// Returns the rule. It has no setting. It skips the modules that the line
/// `internal_modules` of the `gleam.toml` of their package hides, or the
/// modules under `<package>/internal/` when it has no such line, and a constant
/// with `@internal`, which is not in the docs. One doc comment for the name of
/// a constant with a definition for each `@target` is enough.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/constant_doc.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{constant_doc}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.ConstantDoc`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(constant_doc())
/// }
/// ```
pub fn constant_doc() -> Rule {
  create_rule(
    name: "Docs.ConstantDoc",
    description: "Each public constant in src has a doc comment.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "**/gleam.toml"],
      find: find_constants_without_doc,
    ),
  )
}

/// Makes the rule `Docs.FunctionExample`: the doc comment of each public
/// function in `src` has a block of Gleam code.
///
/// Returns the rule. It has no setting. A function with no doc comment also has
/// no example, so this rule reports it too. It skips the modules that the line
/// `internal_modules` of the `gleam.toml` of their package hides, or the
/// modules under `<package>/internal/` when it has no such line, and a function
/// with `@internal`, which is not in the docs. One example for the name of a
/// function with a definition for each `@target` is enough.
///
/// ### Add the rule <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/doc/rules/function_example.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{function_example}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The standards of a team with the rule `Docs.FunctionExample`.
/// pub fn create_shop_standards() -> Standards {
///   create_standards()
///   |> add_rule(function_example())
/// }
/// ```
pub fn function_example() -> Rule {
  create_rule(
    name: "Docs.FunctionExample",
    description: "The doc comment of each public function in src has a Gleam example.",
    check: OnModulesAndTexts(
      paths: ["gleam.toml", "**/gleam.toml"],
      find: find_functions_without_example,
    ),
  )
}

/// Makes the rule `Docs.FenceLanguage`: a code fence in a Markdown file
/// names no language, as in a fence that starts with three backticks and
/// nothing after them.
///
/// Returns the rule. It has no setting. It reads each Markdown file of the
/// package. Leave out a file with `set_exclude`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn fence_language() -> Rule {
  create_rule(
    name: "Docs.FenceLanguage",
    description: "Each code fence names its language.",
    check: OnTexts(paths: ["**/*.md"], find: find_unnamed_fences),
  )
}

/// Makes the rule `Docs.ReadmeMissingSection`: the README has no `##`
/// heading for a section of the list. A `*` in a name stands for any text,
/// as in `What is *?`.
///
/// Returns the rule with the setting `sections`: the names of the
/// sections, in their order. The README is `README.md` at the root.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn readme_missing_section(sections: List(String)) -> Rule {
  create_rule(
    name: "Docs.ReadmeMissingSection",
    description: "The README has each section of the list.",
    check: OnTexts(paths: ["README.md"], find: find_missing_sections),
  )
  |> set_texts(sections_setting(), sections)
}

/// Makes the rule `Docs.ReadmeExtraSection`: a `##` heading of the README
/// that is not on the list. A `###` heading is not a section, so a group
/// under Features gets no report.
///
/// Returns the rule with the setting `sections`, as for
/// `readme_missing_section`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn readme_extra_section(sections: List(String)) -> Rule {
  create_rule(
    name: "Docs.ReadmeExtraSection",
    description: "The README has no section that is not on the list.",
    check: OnTexts(paths: ["README.md"], find: find_extra_sections),
  )
  |> set_texts(sections_setting(), sections)
}

/// Makes the rule `Docs.ReadmeSectionOrder`: a `##` heading of the README
/// comes before a heading that the list puts first. It looks only at the
/// headings that are on the list.
///
/// It has a safe fix: `fix` puts the listed sections in the order of the
/// list, each with every line up to the next `##` section, and one blank
/// line between two sections. A section that the list does not name stays
/// in its place.
///
/// Returns the rule with the setting `sections`, as for
/// `readme_missing_section`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn readme_section_order(sections: List(String)) -> Rule {
  create_rule(
    name: "Docs.ReadmeSectionOrder",
    description: "The sections of the README are in the order of the list.",
    check: OnTexts(paths: ["README.md"], find: find_section_order),
  )
  |> set_texts(sections_setting(), sections)
}

/// Makes the rule `Docs.ReleaseNoteMissingSection`: a release note in
/// `releases/` has no `##` heading for a section of the list. Give only
/// the sections that each note must have.
///
/// Returns the rule with the setting `sections`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn release_note_missing_section(sections: List(String)) -> Rule {
  create_rule(
    name: "Docs.ReleaseNoteMissingSection",
    description: "Each release note has each section of the list.",
    check: OnTexts(paths: ["releases/*.md"], find: find_missing_sections),
  )
  |> set_texts(sections_setting(), sections)
}

/// Makes the rule `Docs.LinkText`: the whole text of a link in a Markdown
/// file is on the list, such as `click here`. Case does not count.
///
/// Returns the rule with the setting `texts`: the texts that name no
/// target.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn link_text(texts: List(String)) -> Rule {
  create_rule(
    name: "Docs.LinkText",
    description: "The text of a link describes its target.",
    check: OnTexts(paths: ["**/*.md"], find: find_link_texts),
  )
  |> set_texts(link_texts_setting(), texts)
}

/// Makes the rule `Docs.LinkTarget`: a relative link or image in a
/// Markdown file names a file that the package does not have. A link to
/// a web page, to a heading, to an `.html` page that HexDocs makes, or to
/// a place above the root gets no report.
///
/// Returns the rule. It has no setting.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn link_target() -> Rule {
  create_rule(
    name: "Docs.LinkTarget",
    description: "Each relative link names a file of the package.",
    check: OnTexts(paths: ["**/*.md"], find: find_missing_targets),
  )
}

/// Makes the rule `Docs.GuideExample`: a guide has no `gleam` code fence.
/// A guide shows how to do a task, so it shows code.
///
/// Returns the rule. Give the paths of the guides, such as
/// `docs/guides/*.md`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn guide_example(paths: List(String)) -> Rule {
  create_rule(
    name: "Docs.GuideExample",
    description: "Each guide has a Gleam code block.",
    check: OnTexts(paths:, find: find_guides_with_no_example),
  )
}

/// Makes the rule `Docs.GuideContents`: a guide has no link to a heading
/// of its own, such as a list of contents. Any link that starts with `#`
/// counts, so the rule does not check where the link goes.
///
/// It has a safe fix: `fix` writes `## Contents` before the first `##`
/// section, with a link to each `##` section. The links use the anchors
/// that GitHub makes. When the guide has a `## Contents` heading with no
/// link under it, the list takes the place of the text under it. There is
/// no fix when the guide has no `##` section, or when the text under its
/// `## Contents` heading holds code, HTML, a comment or a link definition.
///
/// Returns the rule. Give the paths of the guides, such as
/// `docs/guides/*.md`.
///
/// ### The rules of a README <a href="https://github.com/TrustBound/dream_quality/blob/1.0.0/test/snippets/rules/markdown_rules.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_quality/rules/docs.{
///   fence_language, guide_contents, guide_example, link_target, link_text,
///   readme_extra_section, readme_missing_section, readme_section_order,
///   release_note_missing_section,
/// }
/// import dream_quality/rules/modules.{necessary_files}
/// import dream_quality/standards.{type Standards, add_rule, create_standards}
///
/// /// The sections of the README of each package of the shop, in order.
/// const readme = ["What is *?", "Features", "Installation", "License"]
///
/// /// The standards of the docs of a shop.
/// pub fn get_docs_standards() -> Standards {
///   create_standards()
///   |> add_rule(
///     necessary_files(["README.md", "LICENSE", "CHANGELOG.md", "docs/guides/"]),
///   )
///   |> add_rule(readme_missing_section(readme))
///   |> add_rule(readme_extra_section(readme))
///   |> add_rule(readme_section_order(readme))
///   |> add_rule(
///     release_note_missing_section(["Key Highlights", "What's New", "Upgrading"]),
///   )
///   |> add_rule(fence_language())
///   |> add_rule(link_text(["click here", "here", "read more"]))
///   |> add_rule(link_target())
///   |> add_rule(guide_example(["docs/guides/*.md"]))
///   |> add_rule(guide_contents(["docs/guides/*.md"]))
/// }
/// ```
pub fn guide_contents(paths: List(String)) -> Rule {
  create_rule(
    name: "Docs.GuideContents",
    description: "Each guide links to its own headings.",
    check: OnTexts(paths:, find: find_guides_with_no_contents),
  )
}

fn find_modules_without_doc(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  files
  |> get_files
  |> filter(is_source)
  |> filter_map(find_module_without_doc)
}

fn is_source(file: File) -> Bool {
  get_kind(file) == Source
}

fn find_module_without_doc(file: File) -> Result(Finding, Nil) {
  case has_module_comment(create_tokens(get_source(file))) {
    True -> Error(Nil)
    False ->
      Ok(create_line_finding(
        file,
        line: 1,
        message: "this module has no //// comment: add one that says what the module is for",
      ))
  }
}

fn find_functions_without_doc(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_public_item_findings(
    files,
    texts:,
    find: find_functions_without_doc_in_file,
  )
}

/// The findings of `find` in each file of `src` that Gleam surely leaves
/// public, by the line `internal_modules` of the `gleam.toml` of its
/// package or by its default, and one finding for each `gleam.toml` that
/// cannot place a module.
fn find_public_item_findings(
  files: Files,
  texts texts: Texts,
  find find: fn(File) -> List(Finding),
) -> List(Finding) {
  let sources = files |> get_files |> filter(is_source)
  sources
  |> filter(is_visible(_, texts:))
  |> flat_map(find)
  |> append(find_unplaced_findings(sources, texts:), _)
}

fn create_doc_file(file: File) -> DocFile {
  let module = get_syntax(file)
  DocFile(
    file:,
    module:,
    tokens: create_tokens(get_source(file)),
    spans: get_definition_spans(module),
  )
}

fn find_functions_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  let functions = filter(doc_file.module.functions, is_public_function)
  let documented =
    functions
    |> filter(has_doc(doc_file, _))
    |> map(get_function_name)
  functions
  |> omit_repeated_names
  |> filter(is_not_named(_, documented))
  |> filter_map(find_function_without_doc(doc_file, _))
}

fn has_doc(doc_file: DocFile, definition: Definition(Function)) -> Bool {
  get_doc_comment(
    doc_file.tokens,
    spans: doc_file.spans,
    span: definition.definition.location,
  )
  != Error(Nil)
}

/// The functions with the first definition of each name, in source order.
fn omit_repeated_names(
  functions: List(Definition(Function)),
) -> List(Definition(Function)) {
  functions
  |> sort(compare_function_places)
  |> fold([], add_new_name)
  |> reverse
}

fn add_new_name(
  kept: List(Definition(Function)),
  definition: Definition(Function),
) -> List(Definition(Function)) {
  case
    list.contains(map(kept, get_function_name), get_function_name(definition))
  {
    True -> kept
    False -> [definition, ..kept]
  }
}

/// Whether no name of the list is the name of the function. A function with
/// a definition for each `@target` has one page in the docs, so one doc
/// comment for the name is enough.
fn is_not_named(definition: Definition(Function), names: List(String)) -> Bool {
  !list.contains(names, get_function_name(definition))
}

fn is_public_function(definition: Definition(Function)) -> Bool {
  definition.definition.publicity == Public
  && !has_internal_attribute(definition)
}

fn find_function_without_doc(
  doc_file: DocFile,
  definition: Definition(Function),
) -> Result(Finding, Nil) {
  let function = definition.definition
  find_missing_doc(
    doc_file,
    function.location,
    "the public function "
      <> function.name
      <> " has no doc comment: add one that says what it does and what it returns",
  )
}

fn find_missing_doc(
  doc_file: DocFile,
  span: Span,
  message message: String,
) -> Result(Finding, Nil) {
  case get_doc_comment(doc_file.tokens, spans: doc_file.spans, span:) {
    Ok(_) -> Error(Nil)
    Error(Nil) -> Ok(create_finding(doc_file.file, at: span, message:))
  }
}

fn find_types_without_doc(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_public_item_findings(files, texts:, find: find_types_without_doc_in_file)
}

fn find_types_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  append(
    doc_file.module.custom_types
      |> filter(is_public_custom_type)
      |> filter_map(find_custom_type_without_doc(doc_file, _)),
    doc_file.module.type_aliases
      |> filter(is_public_type_alias)
      |> filter_map(find_type_alias_without_doc(doc_file, _)),
  )
}

fn is_public_custom_type(definition: Definition(CustomType)) -> Bool {
  definition.definition.publicity == Public
  && !has_internal_attribute(definition)
}

fn is_public_type_alias(definition: Definition(TypeAlias)) -> Bool {
  definition.definition.publicity == Public
  && !has_internal_attribute(definition)
}

fn find_custom_type_without_doc(
  doc_file: DocFile,
  definition: Definition(CustomType),
) -> Result(Finding, Nil) {
  let custom_type = definition.definition
  find_missing_doc(
    doc_file,
    custom_type.location,
    format_type_message(custom_type.name),
  )
}

fn find_type_alias_without_doc(
  doc_file: DocFile,
  definition: Definition(TypeAlias),
) -> Result(Finding, Nil) {
  let alias = definition.definition
  find_missing_doc(doc_file, alias.location, format_type_message(alias.name))
}

fn format_type_message(name: String) -> String {
  "the public type "
  <> name
  <> " has no doc comment: add one that says what it holds"
}

fn find_constructors_without_doc(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_public_item_findings(
    files,
    texts:,
    find: find_constructors_without_doc_in_file,
  )
}

fn find_constructors_without_doc_in_file(file: File) -> List(Finding) {
  let tokens = create_tokens(get_source(file))
  get_syntax(file).custom_types
  |> filter(has_public_constructors)
  |> flat_map(find_constructors_without_doc_in_type(file, _, tokens))
}

fn has_public_constructors(definition: Definition(CustomType)) -> Bool {
  definition.definition.publicity == Public && is_open_type(definition)
}

/// A type that is not opaque, and not hidden with `@internal`.
fn is_open_type(definition: Definition(CustomType)) -> Bool {
  !definition.definition.opaque_ && !has_internal_attribute(definition)
}

fn find_constructors_without_doc_in_type(
  file: File,
  definition: Definition(CustomType),
  tokens tokens: Tokens,
) -> List(Finding) {
  let span = definition.definition.location
  get_constructor_docs(tokens, span)
  |> filter(is_without_doc)
  |> map(create_constructor_finding(file, span, _))
}

fn is_without_doc(constructor: #(String, Bool)) -> Bool {
  !constructor.1
}

fn create_constructor_finding(
  file: File,
  span: Span,
  constructor constructor: #(String, Bool),
) -> Finding {
  create_finding(
    file,
    at: span,
    message: "the constructor "
      <> constructor.0
      <> " has no doc comment: add one that says when it is used",
  )
}

fn find_constants_without_doc(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_public_item_findings(
    files,
    texts:,
    find: find_constants_without_doc_in_file,
  )
}

fn find_constants_without_doc_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  let constants = filter(doc_file.module.constants, is_public_constant)
  let documented =
    constants
    |> filter(has_constant_doc(doc_file, _))
    |> map(get_constant_name)
  constants
  |> filter(is_unknown_constant(_, documented))
  |> sort(compare_constant_places)
  |> fold([], add_new_constant)
  |> reverse
  |> filter_map(find_constant_without_doc(doc_file, _))
}

fn has_constant_doc(
  doc_file: DocFile,
  definition: Definition(Constant),
) -> Bool {
  get_doc_comment(
    doc_file.tokens,
    spans: doc_file.spans,
    span: definition.definition.location,
  )
  != Error(Nil)
}

/// Whether no name of the list is the name of the constant. A constant with
/// a definition for each `@target` needs one doc comment for its name.
fn is_unknown_constant(
  definition: Definition(Constant),
  names: List(String),
) -> Bool {
  !list.contains(names, get_constant_name(definition))
}

fn compare_constant_places(
  a: Definition(Constant),
  b: Definition(Constant),
) -> Order {
  compare(a.definition.location.start, b.definition.location.start)
}

fn add_new_constant(
  kept: List(Definition(Constant)),
  definition: Definition(Constant),
) -> List(Definition(Constant)) {
  case
    list.contains(map(kept, get_constant_name), get_constant_name(definition))
  {
    True -> kept
    False -> [definition, ..kept]
  }
}

fn is_public_constant(definition: Definition(Constant)) -> Bool {
  definition.definition.publicity == Public
  && !has_internal_attribute(definition)
}

fn find_constant_without_doc(
  doc_file: DocFile,
  definition: Definition(Constant),
) -> Result(Finding, Nil) {
  let constant = definition.definition
  find_missing_doc(
    doc_file,
    constant.location,
    "the public constant "
      <> constant.name
      <> " has no doc comment: add one that says what it is",
  )
}

fn find_functions_without_example(
  files: Files,
  texts: Texts,
  settings _settings: Settings,
) -> List(Finding) {
  find_public_item_findings(
    files,
    texts:,
    find: find_functions_without_example_in_file,
  )
}

fn find_functions_without_example_in_file(file: File) -> List(Finding) {
  let doc_file = create_doc_file(file)
  let functions = filter(doc_file.module.functions, is_public_function)
  let with_example =
    functions
    |> filter(has_example(doc_file, _))
    |> map(get_function_name)
  functions
  |> omit_repeated_names
  |> filter(is_not_named(_, with_example))
  |> map(create_example_finding(file, _))
}

fn has_example(doc_file: DocFile, definition: Definition(Function)) -> Bool {
  case
    get_doc_comment(
      doc_file.tokens,
      spans: doc_file.spans,
      span: definition.definition.location,
    )
  {
    Ok(text) -> string.contains(text, "```gleam")
    Error(Nil) -> False
  }
}

fn create_example_finding(
  file: File,
  definition: Definition(Function),
) -> Finding {
  create_finding(
    file,
    at: definition.definition.location,
    message: "the doc comment of "
      <> definition.definition.name
      <> " has no Gleam example: add one with its imports",
  )
}

fn sections_setting() -> TextsSetting {
  create_texts_setting(
    name: "sections",
    description: "The names of the ## sections, in their order. A * stands for any text.",
    default: [],
  )
  |> set_ordered
}

fn link_texts_setting() -> TextsSetting {
  create_texts_setting(
    name: "texts",
    description: "The texts of a link that name no target.",
    default: [],
  )
}

fn find_unnamed_fences(texts: Texts, _settings: Settings) -> List(Finding) {
  flat_map(get_text_files(texts), find_unnamed_fences_in_file)
}

fn find_unnamed_fences_in_file(file: TextFile) -> List(Finding) {
  get_text(file)
  |> parse_markdown
  |> filter_map(create_fence_finding(_, file))
}

fn create_fence_finding(block: Block, file: TextFile) -> Result(Finding, Nil) {
  case block {
    Fence(language: "", line:, ..) ->
      Ok(create_text_finding(
        file,
        line:,
        message: "this code fence names no language: write it after the opening fence, such as gleam, or text illustration for a drawing",
      ))
    _ -> Error(Nil)
  }
}

/// Each `##` heading of a file, with its line.
fn get_sections(file: TextFile) -> List(#(String, Int)) {
  get_text(file)
  |> parse_markdown
  |> filter_map(get_section)
}

fn get_section(block: Block) -> Result(#(String, Int), Nil) {
  case block {
    Heading(level: 2, text:, line:, in_container: False) ->
      Ok(#(get_plain_text(text), line))
    _ -> Error(Nil)
  }
}

fn find_missing_sections(texts: Texts, settings: Settings) -> List(Finding) {
  let names = get_texts(settings, sections_setting())
  flat_map(get_text_files(texts), find_missing_in_file(_, names))
}

fn find_missing_in_file(file: TextFile, names: List(String)) -> List(Finding) {
  let headings = list.map(get_sections(file), get_heading_text)
  names
  |> filter(is_missing_section(_, headings))
  |> list.map(create_missing_section_finding(_, file))
}

fn get_heading_text(section: #(String, Int)) -> String {
  section.0
}

fn is_missing_section(name: String, headings: List(String)) -> Bool {
  !any(headings, is_name_match(name, _))
}

fn create_missing_section_finding(name: String, file: TextFile) -> Finding {
  create_file_finding(
    get_text_path(file),
    message: "no ## heading is \"" <> name <> "\": add the section",
  )
}

fn find_extra_sections(texts: Texts, settings: Settings) -> List(Finding) {
  let names = get_texts(settings, sections_setting())
  flat_map(get_text_files(texts), find_extra_in_file(_, names))
}

fn find_extra_in_file(file: TextFile, names: List(String)) -> List(Finding) {
  get_sections(file)
  |> filter(is_extra_section(_, names))
  |> list.map(create_extra_section_finding(_, file))
}

fn is_extra_section(section: #(String, Int), names: List(String)) -> Bool {
  get_section_rank(section.0, names) |> is_error
}

fn create_extra_section_finding(
  section: #(String, Int),
  file: TextFile,
) -> Finding {
  create_text_finding(
    file,
    line: section.1,
    message: "## "
      <> section.0
      <> " is not a section of the list: make it a ### group of a section of the list, or remove it",
  )
}

fn find_section_order(texts: Texts, settings: Settings) -> List(Finding) {
  let names = get_texts(settings, sections_setting())
  flat_map(get_text_files(texts), find_order_in_file(_, names))
}

/// Each listed heading that a heading after it, with a lower rank, must
/// come before.
fn find_order_in_file(file: TextFile, names: List(String)) -> List(Finding) {
  let sections = get_sections(file)
  let fix = get_order_fix(file, map(sections, rank_line(_, names)))
  sections
  |> filter_map(find_ranked_section(_, names))
  |> find_late_sections(file)
  |> map(add_fix(_, fix))
}

fn rank_line(section: #(String, Int), names: List(String)) -> RankedLine {
  RankedLine(line: section.1, rank: get_section_rank(section.0, names))
}

fn find_ranked_section(
  section: #(String, Int),
  names: List(String),
) -> Result(RankedSection, Nil) {
  get_section_rank(section.0, names)
  |> result.map(RankedSection(text: section.0, line: section.1, rank: _))
}

fn find_late_sections(
  sections: List(RankedSection),
  file: TextFile,
) -> List(Finding) {
  case sections {
    [] -> []
    [section, ..rest] ->
      rest
      |> find(is_before(_, section))
      |> result.map(create_order_finding(section, earlier: _, file:))
      |> result.map(wrap)
      |> unwrap([])
      |> append(find_late_sections(rest, file))
  }
}

fn is_before(later: RankedSection, section: RankedSection) -> Bool {
  later.rank < section.rank
}

fn create_order_finding(
  section: RankedSection,
  earlier earlier: RankedSection,
  file file: TextFile,
) -> Finding {
  create_text_finding(
    file,
    line: section.line,
    message: "## "
      <> section.text
      <> " comes before ## "
      <> earlier.text
      <> ", which the list puts first: move it after ## "
      <> earlier.text,
  )
}

/// The place of the first name of the list that the heading matches.
fn get_section_rank(text: String, names: List(String)) -> Result(Int, Nil) {
  names
  |> index_map(new)
  |> find(is_rank_of(_, text))
  |> result.map(get_rank)
}

fn is_rank_of(ranked: #(String, Int), text: String) -> Bool {
  is_name_match(ranked.0, text)
}

fn get_rank(ranked: #(String, Int)) -> Int {
  ranked.1
}

/// The text matches the name, where a `*` of the name stands for any
/// text.
fn is_name_match(name: String, text: String) -> Bool {
  case split_once(name, "*") {
    Error(Nil) -> name == text
    Ok(#(first, rest)) -> is_star_match(text, first:, rest: split(rest, "*"))
  }
}

fn is_star_match(
  text: String,
  first first: String,
  rest rest: List(String),
) -> Bool {
  starts_with(text, first)
  && is_rest_match(drop_start(text, length(first)), rest)
}

/// The parts after a `*`, in order, with the last one at the end of the
/// text.
fn is_rest_match(text: String, parts: List(String)) -> Bool {
  case parts {
    [part, next, ..more] ->
      is_part_found(split_once(text, part), [next, ..more])
    _ -> ends_with(text, join(parts, ""))
  }
}

fn is_part_found(
  found: Result(#(String, String), Nil),
  rest: List(String),
) -> Bool {
  case found {
    Ok(#(_before, after)) -> is_rest_match(after, rest)
    Error(Nil) -> False
  }
}

fn find_link_texts(texts: Texts, settings: Settings) -> List(Finding) {
  let banned =
    get_texts(settings, link_texts_setting())
    |> list.map(lowercase)
  flat_map(get_text_files(texts), find_link_texts_in_file(_, banned))
}

fn find_link_texts_in_file(
  file: TextFile,
  banned: List(String),
) -> List(Finding) {
  get_file_links(file)
  |> filter_map(create_link_text_finding(_, file:, banned:))
}

fn create_link_text_finding(
  link: #(Link, Int),
  file file: TextFile,
  banned banned: List(String),
) -> Result(Finding, Nil) {
  case link.0 {
    TextLink(text:, ..) ->
      find_link_text_problem(trim(text), line: link.1, file:, banned:)
    ImageLink(..) | HtmlLink(..) -> Error(Nil)
  }
}

fn find_link_text_problem(
  text: String,
  line line: Int,
  file file: TextFile,
  banned banned: List(String),
) -> Result(Finding, Nil) {
  case contains(banned, lowercase(text)) {
    True ->
      Ok(create_text_finding(
        file,
        line:,
        message: "the text of this link is \""
          <> text
          <> "\", which does not name its target: write words that describe the target",
      ))
    False -> Error(Nil)
  }
}

/// Each link of the headings and paragraphs of the file, with its line.
fn get_file_links(file: TextFile) -> List(#(Link, Int)) {
  get_text(file)
  |> parse_markdown
  |> get_block_links
}

fn find_missing_targets(texts: Texts, _settings: Settings) -> List(Finding) {
  let paths = get_paths(texts)
  flat_map(get_text_files(texts), find_missing_targets_in_file(_, paths))
}

fn find_missing_targets_in_file(
  file: TextFile,
  paths: List(String),
) -> List(Finding) {
  let folder = get_folder(get_text_path(file))
  get_file_links(file)
  |> filter_map(find_link_target_problem(_, file:, folder:, paths:))
}

fn find_link_target_problem(
  link: #(Link, Int),
  file file: TextFile,
  folder folder: List(String),
  paths paths: List(String),
) -> Result(Finding, Nil) {
  use target <- try(get_markdown_target(link.0))
  use path <- try(get_local_target(target, folder:))
  case is_package_path(path, paths) {
    True -> Error(Nil)
    False ->
      Ok(create_text_finding(
        file,
        line: link.1,
        message: path
          <> " is not a file of the package: correct the link, or add the file",
      ))
  }
}

fn get_link_target(link: Link) -> String {
  case link {
    TextLink(target:, ..) | ImageLink(target:, ..) | HtmlLink(target:) -> target
  }
}

/// The target of a Markdown link. The rule does not check the targets of
/// HTML links.
fn get_markdown_target(link: Link) -> Result(String, Nil) {
  case link {
    TextLink(target:, ..) | ImageLink(target:, ..) -> Ok(target)
    HtmlLink(..) -> Error(Nil)
  }
}

/// The folders of the path of the file, from the root.
fn get_folder(path: String) -> List(String) {
  path
  |> split("/")
  |> reverse
  |> drop(1)
  |> reverse
}

/// The path from the root that a relative target names. A web address,
/// a heading, an `.html` page, a target with `%`, and a target above the
/// root give an error, because the rule cannot know if they exist.
fn get_local_target(
  target: String,
  folder folder: List(String),
) -> Result(String, Nil) {
  let path = trim_suffix(trim_suffix(target, "#"), "?")
  case is_relative_target(path) {
    True -> join_relative_path(split(path, "/"), folder: reverse(folder))
    False -> Error(Nil)
  }
}

fn trim_suffix(target: String, sign: String) -> String {
  case split_once(target, sign) {
    Ok(#(before, _after)) -> before
    Error(Nil) -> target
  }
}

fn is_relative_target(path: String) -> Bool {
  case path, has_scheme(path) {
    "", _ | "/" <> _, _ | _, True -> False
    _, False -> is_plain_file_target(path)
  }
}

fn is_plain_file_target(path: String) -> Bool {
  !ends_with(path, ".html") && !contains_text(path, "%")
}

/// A target such as `https://` or `mailto:` has a scheme: a `:` before
/// any `/`.
fn has_scheme(path: String) -> Bool {
  case split_once(path, ":") {
    Ok(#(scheme, _rest)) -> !contains_text(scheme, "/")
    Error(Nil) -> False
  }
}

/// The parts of the target on top of the folder, from the last folder.
fn join_relative_path(
  parts: List(String),
  folder folder: List(String),
) -> Result(String, Nil) {
  case parts, folder {
    [], _ -> Ok(join(reverse(folder), "/"))
    [".", ..rest], _ | ["", ..rest], _ -> join_relative_path(rest, folder:)
    ["..", ..], [] -> Error(Nil)
    ["..", ..rest], [_, ..up] -> join_relative_path(rest, folder: up)
    [part, ..rest], _ -> join_relative_path(rest, folder: [part, ..folder])
  }
}

/// A file of the package, or a folder that holds one.
fn is_package_path(path: String, paths: List(String)) -> Bool {
  contains(paths, path) || any(paths, starts_with(_, path <> "/"))
}

fn find_guides_with_no_example(
  texts: Texts,
  _settings: Settings,
) -> List(Finding) {
  get_text_files(texts)
  |> filter(has_no_example)
  |> map(create_no_example_finding)
}

fn has_no_example(file: TextFile) -> Bool {
  get_text(file)
  |> parse_markdown
  |> any(is_gleam_fence)
  |> negate
}

/// The part of the language before a comma, in lower case: `gleam,ignore`
/// is a Gleam block.
fn get_language_name(language: String) -> String {
  case split_once(language, ",") {
    Ok(#(name, _options)) -> lowercase(name)
    Error(Nil) -> lowercase(language)
  }
}

fn is_gleam_fence(block: Block) -> Bool {
  case block {
    Fence(language:, ..) -> get_language_name(language) == "gleam"
    _ -> False
  }
}

fn create_no_example_finding(file: TextFile) -> Finding {
  create_file_finding(
    get_text_path(file),
    message: "this guide has no gleam code fence: show the code of the task in a gleam block",
  )
}

fn find_guides_with_no_contents(
  texts: Texts,
  _settings: Settings,
) -> List(Finding) {
  get_text_files(texts)
  |> filter(has_no_heading_link)
  |> map(create_no_contents_finding)
}

fn has_no_heading_link(file: TextFile) -> Bool {
  get_file_links(file)
  |> any(is_heading_link)
  |> negate
}

fn is_heading_link(link: #(Link, Int)) -> Bool {
  starts_with(get_link_target(link.0), "#")
}

fn create_no_contents_finding(file: TextFile) -> Finding {
  let finding =
    create_file_finding(
      get_text_path(file),
      message: "this guide has no link to one of its own headings: add a list of contents with links to its sections",
    )
  case get_contents_fix(file) {
    Ok(fix) -> add_fix(finding, fix)
    Error(Nil) -> finding
  }
}
