//// Rules with fixes, for the tests of the command `fix`. Each one reports a
//// text in the modules of `src`, and its fix puts another text there. Some
//// fixes break the code on purpose, so a test can see that the command
//// proves each fix and writes nothing when a proof fails.

import dream_quality.{
  type Edit, type File, type Files, type Finding, type Rule, type Safety,
  type Settings, type TextsSetting, AllFiles, EachFile, Edit, Fix, OnModules,
  Safe, Suggestion, Unsafe, add_fix, create_finding, create_rule,
  create_texts_setting, get_files, get_path, get_source, get_texts,
  set_allowed_inputs, set_input, set_texts,
}
import glance.{type Span, Span}
import gleam/bit_array.{byte_size, from_string}
import gleam/list.{
  any, append, first, flat_map, fold, index_map, length, reverse, take,
}
import gleam/result.{unwrap}
import gleam/string.{contains, split}
import simplifile.{write}
import snippets/fix/count_cents.{create_float_finding}

/// Which findings of a rule get a fix.
type Fixed {
  EachFinding
  FirstFinding
  NoFinding
}

/// What a rule looks for, and what its fix puts in its place.
type Replace {
  Replace(find: String, put: String, safety: Safety, fixed: Fixed)
}

/// An edit in a file that the fix names: the first `find` of the file at
/// `path` becomes `put`. A file that the package does not have gets an
/// edit of its first byte.
type OtherEdit {
  OtherEdit(path: String, find: String, put: String)
}

/// Makes `1` a `2`: the compiled code changes.
pub fn one_to_two() -> Rule {
  create_rule(
    name: "Fix.OneToTwo",
    description: "No 1.",
    check: OnModules(find_one_to_two),
  )
}

/// Makes `1` a `2`, as an unsafe fix.
pub fn unsafe_one_to_two() -> Rule {
  create_rule(
    name: "Fix.UnsafeOneToTwo",
    description: "No 1.",
    check: OnModules(find_unsafe_one_to_two),
  )
}

/// Makes `1` a name that is not defined: the code no longer builds.
pub fn one_to_unknown() -> Rule {
  create_rule(
    name: "Fix.OneToUnknown",
    description: "No 1.",
    check: OnModules(find_one_to_unknown),
  )
}

/// Puts an unused variable before `1`: the compiler warns.
pub fn one_to_unused() -> Rule {
  create_rule(
    name: "Fix.OneToUnused",
    description: "No lone 1.",
    check: OnModules(find_one_to_unused),
  )
}

/// Makes `1` a `1`: the problem stays.
pub fn one_to_one() -> Rule {
  create_rule(
    name: "Fix.OneToOne",
    description: "No 1.",
    check: OnModules(find_one_to_one),
  )
}

/// Gives the label `rate` the name `factor`: the compiled code stays, and
/// the public interface changes.
pub fn rate_to_factor() -> Rule {
  create_rule(
    name: "Fix.RateToFactor",
    description: "No label rate.",
    check: OnModules(find_rate_to_factor),
  )
}

/// Gives the label `rate` the name `factor`, as an unsafe fix.
pub fn unsafe_rate_to_factor() -> Rule {
  create_rule(
    name: "Fix.UnsafeRateToFactor",
    description: "No label rate.",
    check: OnModules(find_unsafe_rate_to_factor),
  )
}

/// Reports each `1`, with two suggestions: `2` and `3`.
pub fn one_to_two_or_three() -> Rule {
  create_rule(
    name: "Fix.OneToTwoOrThree",
    description: "No 1.",
    check: OnModules(find_one_to_two_or_three),
  )
}

/// Makes `old` a `new`.
pub fn old_to_new() -> Rule {
  create_rule(
    name: "Fix.OldToNew",
    description: "No old.",
    check: OnModules(find_old_to_new),
  )
}

/// Reports `new`, with no fix.
pub fn no_new() -> Rule {
  create_rule(
    name: "Fix.NoNew",
    description: "No new.",
    check: OnModules(find_no_new),
  )
}

/// Removes the comment line `// note`: the comments change.
pub fn no_note() -> Rule {
  create_rule(
    name: "Fix.NoNote",
    description: "No note.",
    check: OnModules(find_no_note),
  )
}

/// Reports each `1`, and fixes only the first: each round fixes one.
pub fn first_one_to_two() -> Rule {
  create_rule(
    name: "Fix.FirstOneToTwo",
    description: "No 1.",
    check: OnModules(find_first_one_to_two),
  )
}

/// Two fixes for each `1`, which both change it.
pub fn twice_one() -> Rule {
  create_rule(
    name: "Fix.TwiceOne",
    description: "No 1.",
    check: OnModules(find_twice_one),
  )
}

/// A problem at the start of each module, with a safe fix whose edit ends
/// past the end of the text.
pub fn edit_past_end() -> Rule {
  create_rule(
    name: "Fix.EditPastEnd",
    description: "An edit past the end.",
    check: OnModules(find_edit_past_end),
  )
}

fn find_edit_past_end(files: Files, _settings: Settings) -> List(Finding) {
  list.map(get_files(files), create_past_end_finding)
}

fn create_past_end_finding(file: File) -> Finding {
  create_finding(file, at: Span(0, 3), message: "the start")
  |> add_fix(
    Fix(title: "Clear past the end", safety: Safe, edits: [
      Edit(path: get_path(file), span: Span(0, 100_000), text: ""),
    ]),
  )
}

/// As `twice_one`, with unsafe fixes, so the first fix can change the
/// compiled code.
pub fn twice_one_unsafe() -> Rule {
  create_rule(
    name: "Fix.TwiceOneUnsafe",
    description: "No 1.",
    check: OnModules(find_twice_one_unsafe),
  )
}

/// A problem on each `1`. The first `1` of a file has two unsafe fixes:
/// remove it, or make it `2`. Each removal brings the same two fixes to
/// the next `1`, so they meet again in each round.
pub fn peel_one() -> Rule {
  create_rule(
    name: "Fix.PeelOne",
    description: "No 1.",
    check: OnModules(find_peel_one),
  )
}

/// A problem on each `1` with a safe fix, an unsafe fix and a suggestion.
/// Their titles and texts have braces and letters outside ASCII, and the
/// unsafe fix edits the file twice, then `src/note.gleam`, then the file
/// again.
pub fn three_fixes() -> Rule {
  create_rule(
    name: "Fix.ThreeFixes",
    description: "No 1.",
    check: OnModules(find_three_fixes),
  )
}

/// Puts `0` before each `1` and makes the `1` a `2`, in one fix: an insert
/// at the start of the span that the other edit changes.
pub fn one_to_zero_two() -> Rule {
  create_rule(
    name: "Fix.OneToZeroTwo",
    description: "No 1.",
    check: OnModules(find_one_to_zero_two),
  )
}

/// Two findings on each `1`, whose fixes insert `a` and `b` at its start:
/// two inserts at one place, with no certain order.
pub fn twice_insert() -> Rule {
  create_rule(
    name: "Fix.TwiceInsert",
    description: "No 1.",
    check: OnModules(find_twice_insert),
  )
}

/// The rule of the doc of `add_fix`: a `Float` type gets an unsafe fix to
/// `Int`.
pub fn no_float() -> Rule {
  create_rule(
    name: "Shop.NoFloat",
    description: "No Float.",
    check: OnModules(find_floats),
  )
}

/// Reports src/shop.gleam while src/shop/price.gleam has a `1`, and its
/// unsafe fix makes that `1` a `2`: the edit is in another file than the
/// problem.
pub fn price_one_to_two() -> Rule {
  create_rule(
    name: "Fix.PriceOneToTwo",
    description: "No 1 in the price.",
    check: OnModules(find_price_one_to_two),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// As `price_one_to_two`, and the fix also makes the `1` of src/shop.gleam
/// a `2`: one fix with edits in two files.
pub fn both_one_to_two() -> Rule {
  create_rule(
    name: "Fix.BothOneToTwo",
    description: "No 1 in the price or the total.",
    check: OnModules(find_both_one_to_two),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// As `both_one_to_two`, and two edits of the fix change the same place of
/// src/shop/price.gleam.
pub fn both_overlap() -> Rule {
  create_rule(
    name: "Fix.BothOverlap",
    description: "No 1 in the price or the total.",
    check: OnModules(find_both_overlap),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// A fix that names a module the package does not have.
pub fn missing_file() -> Rule {
  create_rule(
    name: "Fix.MissingFile",
    description: "No 1 in the price.",
    check: OnModules(find_missing_file),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// A fix that edits the file at `path`, as a run gives it, while
/// src/shop/price.gleam has a `1`.
pub fn edit_path(path: String) -> Rule {
  create_rule(
    name: "Fix.EditPath",
    description: "No 1 in the price.",
    check: OnModules(find_edit_path),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
  |> set_texts(edit_path_setting(), [path])
}

/// A fix that names a module outside the package, by a path with `..`.
pub fn outside_file() -> Rule {
  create_rule(
    name: "Fix.OutsideFile",
    description: "No 1 in the price.",
    check: OnModules(find_outside_file),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// A fix that names a file of the package that is not a Gleam module.
pub fn text_file() -> Rule {
  create_rule(
    name: "Fix.TextFile",
    description: "No 1 in the price.",
    check: OnModules(find_text_file),
  )
  |> set_allowed_inputs([EachFile, AllFiles])
  |> set_input(AllFiles)
}

/// As `unsafe_one_to_two`, and when it sees a `2`, which only the copy has
/// after a fix, it writes `7` to src/shop.gleam of the package
/// build/test-fix/<package>, as a person who changes the file while `fix`
/// works. Each test names its own package, so tests that run at the same
/// time never write to the same file.
pub fn touched_one_to_two(package package: String) -> Rule {
  create_rule(
    name: "Fix.TouchedOneToTwo",
    description: "No 1.",
    check: OnModules(fn(files, settings) {
      find_touched_one_to_two(files, settings, package:)
    }),
  )
}

fn edit_path_setting() -> TextsSetting {
  create_texts_setting(
    name: "path",
    description: "The path that the fix edits.",
    default: [],
  )
}

fn find_edit_path(files: Files, settings: Settings) -> List(Finding) {
  get_texts(settings, edit_path_setting())
  |> flat_map(create_edit_path_findings(files, _))
}

fn create_edit_path_findings(files: Files, path: String) -> List(Finding) {
  find_price_problem(files, [OtherEdit(path:, find: "1", put: "2")])
}

fn find_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "2", safety: Safe, fixed: EachFinding),
  )
}

fn find_unsafe_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(
      find: "1",
      put: "2",
      safety: Unsafe(because: "the number changes"),
      fixed: EachFinding,
    ),
  )
}

fn find_one_to_unknown(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "unknown", safety: Safe, fixed: EachFinding),
  )
}

fn find_one_to_unused(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(
      find: "  1\n}",
      put: "  let unused = 0\n  2\n}",
      safety: Safe,
      fixed: EachFinding,
    ),
  )
}

fn find_one_to_one(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "1", safety: Safe, fixed: EachFinding),
  )
}

fn find_rate_to_factor(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(
      find: "rate rate:",
      put: "factor rate:",
      safety: Safe,
      fixed: EachFinding,
    ),
  )
}

fn find_unsafe_rate_to_factor(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  find_text(
    files,
    Replace(
      find: "rate rate:",
      put: "factor rate:",
      safety: Unsafe(because: "the label is public"),
      fixed: EachFinding,
    ),
  )
}

fn find_one_to_two_or_three(
  files: Files,
  _settings: Settings,
) -> List(Finding) {
  flat_map(get_files(files), find_suggested_in_file)
}

fn find_suggested_in_file(file: File) -> List(Finding) {
  get_text_starts(get_source(file), "1")
  |> list.map(create_suggested_finding(_, file))
}

/// A finding on the `1` at `start`, with the suggestions `2` and `3`.
fn create_suggested_finding(start: Int, file: File) -> Finding {
  let span = Span(start, start + 1)
  create_finding(file, at: span, message: "this is 1")
  |> add_fix(
    Fix(title: "Put 2", safety: Suggestion, edits: [
      Edit(path: get_path(file), span:, text: "2"),
    ]),
  )
  |> add_fix(
    Fix(title: "Put 3", safety: Suggestion, edits: [
      Edit(path: get_path(file), span:, text: "3"),
    ]),
  )
}

fn find_old_to_new(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "old", put: "new", safety: Safe, fixed: EachFinding),
  )
}

fn find_no_new(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "new", put: "", safety: Safe, fixed: NoFinding),
  )
}

fn find_no_note(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "// note\n", put: "", safety: Safe, fixed: EachFinding),
  )
}

fn find_first_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "2", safety: Safe, fixed: FirstFinding),
  )
}

fn find_twice_one(files: Files, _settings: Settings) -> List(Finding) {
  append(
    find_text(
      files,
      Replace(find: "1", put: "2", safety: Safe, fixed: EachFinding),
    ),
    find_text(
      files,
      Replace(find: "1", put: "3", safety: Safe, fixed: EachFinding),
    ),
  )
}

fn find_twice_one_unsafe(files: Files, _settings: Settings) -> List(Finding) {
  let because = "it changes the number"
  append(
    find_text(
      files,
      Replace(find: "1", put: "2", safety: Unsafe(because:), fixed: EachFinding),
    ),
    find_text(
      files,
      Replace(find: "1", put: "3", safety: Unsafe(because:), fixed: EachFinding),
    ),
  )
}

fn find_peel_one(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_peel_in_file)
}

fn find_peel_in_file(file: File) -> List(Finding) {
  case get_text_starts(get_source(file), "1") {
    [] -> []
    [start, ..rest] -> [
      create_peel_finding(start, file)
        |> add_fix(create_peel_fix(file, start:, title: "Remove 1", text: ""))
        |> add_fix(create_peel_fix(file, start:, title: "Put 2", text: "2")),
      ..list.map(rest, create_peel_finding(_, file))
    ]
  }
}

fn create_peel_finding(start: Int, file: File) -> Finding {
  create_finding(file, at: Span(start, start + 1), message: "this is 1")
}

fn create_peel_fix(
  file: File,
  start start: Int,
  title title: String,
  text text: String,
) -> dream_quality.Fix {
  Fix(title:, safety: Unsafe(because: "it changes the number"), edits: [
    Edit(path: get_path(file), span: Span(start, start + 1), text:),
  ])
}

fn find_three_fixes(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_three_in_file)
}

fn find_three_in_file(file: File) -> List(Finding) {
  let path = get_path(file)
  use start <- list.map(get_text_starts(get_source(file), "1"))
  let one = Span(start, start + 1)
  create_finding(file, at: one, message: "this is 1")
  |> add_fix(
    Fix(title: "Put {0}", safety: Safe, edits: [
      Edit(path:, span: one, text: "é{2}"),
    ]),
  )
  |> add_fix(
    Fix(
      title: "Remove 1 and note it",
      safety: Unsafe(because: "it {changes} the number"),
      edits: [
        Edit(path:, span: one, text: ""),
        Edit(path:, span: Span(start + 1, start + 1), text: "!"),
        Edit(path: "src/note.gleam", span: Span(0, 0), text: "// 1 \"é\"\n"),
        Edit(path:, span: Span(0, 0), text: "// note\n"),
      ],
    ),
  )
  |> add_fix(
    Fix(title: "Name it «one»", safety: Suggestion, edits: [
      Edit(path:, span: one, text: "one"),
    ]),
  )
}

fn find_one_to_zero_two(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_zero_two_in_file)
}

fn find_zero_two_in_file(file: File) -> List(Finding) {
  get_text_starts(get_source(file), "1")
  |> list.map(create_zero_two_finding(_, file))
}

fn create_zero_two_finding(start: Int, file: File) -> Finding {
  let path = get_path(file)
  create_finding(file, at: Span(start, start + 1), message: "this is 1")
  |> add_fix(
    Fix(title: "Put 02", safety: Safe, edits: [
      Edit(path:, span: Span(start, start), text: "0"),
      Edit(path:, span: Span(start, start + 1), text: "2"),
    ]),
  )
}

fn find_twice_insert(files: Files, _settings: Settings) -> List(Finding) {
  append(
    flat_map(get_files(files), find_insert_in_file(_, "a")),
    flat_map(get_files(files), find_insert_in_file(_, "b")),
  )
}

fn find_insert_in_file(file: File, text: String) -> List(Finding) {
  get_text_starts(get_source(file), "1")
  |> list.map(create_insert_finding(_, file:, text:))
}

fn create_insert_finding(
  start: Int,
  file file: File,
  text text: String,
) -> Finding {
  create_finding(file, at: Span(start, start + 1), message: "this is 1")
  |> add_fix(
    Fix(title: "Put " <> text, safety: Safe, edits: [
      Edit(path: get_path(file), span: Span(start, start), text:),
    ]),
  )
}

fn find_text(files: Files, replace: Replace) -> List(Finding) {
  flat_map(get_files(files), find_in_file(_, replace))
}

fn find_in_file(file: File, replace: Replace) -> List(Finding) {
  get_text_starts(get_source(file), replace.find)
  |> index_map(pair_index)
  |> list.map(create_text_finding(_, file, replace))
}

/// The first byte of each place of the text in the source.
fn get_text_starts(source: String, text: String) -> List(Int) {
  let parts = split(source, text)
  take(parts, length(parts) - 1)
  |> fold(#(0, count_bytes(text), []), add_start)
  |> get_starts
}

fn add_start(
  state: #(Int, Int, List(Int)),
  part: String,
) -> #(Int, Int, List(Int)) {
  let #(position, size, starts) = state
  let start = position + count_bytes(part)
  #(start + size, size, [start, ..starts])
}

fn get_starts(state: #(Int, Int, List(Int))) -> List(Int) {
  reverse(state.2)
}

fn count_bytes(text: String) -> Int {
  byte_size(from_string(text))
}

fn pair_index(start: Int, index: Int) -> #(Int, Int) {
  #(start, index)
}

fn create_text_finding(
  place: #(Int, Int),
  file file: File,
  replace replace: Replace,
) -> Finding {
  let #(start, index) = place
  let span = Span(start, start + count_bytes(replace.find))
  let finding =
    create_finding(file, at: span, message: "this is " <> replace.find)
  let fix =
    Fix(title: "Put " <> replace.put, safety: replace.safety, edits: [
      Edit(path: get_path(file), span:, text: replace.put),
    ])
  case replace.fixed, index {
    EachFinding, _ | FirstFinding, 0 -> add_fix(finding, fix)
    FirstFinding, _ | NoFinding, _ -> finding
  }
}

fn find_floats(files: Files, _settings: Settings) -> List(Finding) {
  flat_map(get_files(files), find_file_floats)
}

fn find_file_floats(file: File) -> List(Finding) {
  get_text_starts(get_source(file), "Float")
  |> list.map(create_float_span)
  |> list.map(create_float_finding(file, _))
}

fn create_float_span(start: Int) -> Span {
  Span(start, start + 5)
}

fn find_price_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "src/shop/price.gleam", find: "1", put: "2"),
  ])
}

fn find_both_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "src/shop.gleam", find: "1", put: "2"),
    OtherEdit(path: "src/shop/price.gleam", find: "1", put: "2"),
  ])
}

fn find_both_overlap(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "src/shop.gleam", find: "1", put: "2"),
    OtherEdit(path: "src/shop/price.gleam", find: "1", put: "2"),
    OtherEdit(path: "src/shop/price.gleam", find: "1", put: "3"),
  ])
}

fn find_missing_file(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "src/shop/missing.gleam", find: "1", put: "2"),
  ])
}

fn find_outside_file(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "src/../../outside.gleam", find: "1", put: "2"),
  ])
}

fn find_text_file(files: Files, _settings: Settings) -> List(Finding) {
  find_price_problem(files, [
    OtherEdit(path: "README.md", find: "1", put: "2"),
  ])
}

/// One finding in src/shop.gleam while src/shop/price.gleam has a `1`, with
/// an unsafe fix of the edits.
fn find_price_problem(files: Files, edits: List(OtherEdit)) -> List(Finding) {
  let all = get_files(files)
  case
    list.find(all, has_path(_, "src/shop.gleam")),
    list.find(all, has_price_one)
  {
    Ok(shop), Ok(_) -> [create_price_finding(shop, all:, edits:)]
    _, _ -> []
  }
}

fn create_price_finding(
  shop: File,
  all all: List(File),
  edits edits: List(OtherEdit),
) -> Finding {
  create_finding(shop, at: Span(0, 3), message: "the price has a 1")
  |> add_fix(Fix(
    title: "Put 2 in the price",
    safety: Unsafe(because: "the number changes"),
    edits: list.map(edits, create_other_edit(_, all)),
  ))
}

fn has_path(file: File, path: String) -> Bool {
  get_path(file) == path
}

fn has_price_one(file: File) -> Bool {
  get_path(file) == "src/shop/price.gleam" && contains(get_source(file), "1")
}

fn create_other_edit(edit: OtherEdit, all: List(File)) -> Edit {
  let start =
    list.find(all, has_path(_, edit.path))
    |> result.map(get_source)
    |> unwrap("")
    |> get_text_starts(edit.find)
    |> first
    |> unwrap(0)
  Edit(
    path: edit.path,
    span: Span(start, start + count_bytes(edit.find)),
    text: edit.put,
  )
}

fn find_touched_one_to_two(
  files: Files,
  settings: Settings,
  package package: String,
) -> List(Finding) {
  case any(get_files(files), has_two) {
    True -> touch_package(package)
    False -> Nil
  }
  find_unsafe_one_to_two(files, settings)
}

fn has_two(file: File) -> Bool {
  contains(get_source(file), "2")
}

fn touch_package(package: String) -> Nil {
  let assert Ok(Nil) =
    write(
      to: "build/test-fix/" <> package <> "/src/shop.gleam",
      contents: "pub fn get_total() -> Int {\n  7\n}\n",
    )
  Nil
}
