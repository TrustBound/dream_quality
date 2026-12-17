//// Rules with fixes, for the tests of the command `fix`. Each one reports a
//// text in the modules of `src`, and its fix puts another text there. Some
//// fixes break the code on purpose, so a test can see that the command
//// proves each fix and writes nothing when a proof fails.

import dream_quality.{
  type File, type Files, type Finding, type Rule, type Safety, type Settings,
  Edit, Fix, OnModules, Safe, Unsafe, add_fix, create_finding, create_rule,
  get_files, get_path, get_source,
}
import glance.{type Span, Span}
import gleam/bit_array
import gleam/list.{flat_map, index_map}
import gleam/string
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

/// Makes `1` a `2`: the compiled code changes.
pub fn one_to_two() -> Rule {
  create_rule(
    name: "Fix.OneToTwo",
    description: "No 1.",
    check: OnModules(find_one_to_two),
  )
}

fn find_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "2", safety: Safe, fixed: EachFinding),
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

/// Makes `1` a name that is not defined: the code no longer builds.
pub fn one_to_unknown() -> Rule {
  create_rule(
    name: "Fix.OneToUnknown",
    description: "No 1.",
    check: OnModules(find_one_to_unknown),
  )
}

fn find_one_to_unknown(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "unknown", safety: Safe, fixed: EachFinding),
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

/// Makes `1` a `1`: the problem stays.
pub fn one_to_one() -> Rule {
  create_rule(
    name: "Fix.OneToOne",
    description: "No 1.",
    check: OnModules(find_one_to_one),
  )
}

fn find_one_to_one(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "1", safety: Safe, fixed: EachFinding),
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

/// Makes `old` a `new`.
pub fn old_to_new() -> Rule {
  create_rule(
    name: "Fix.OldToNew",
    description: "No old.",
    check: OnModules(find_old_to_new),
  )
}

fn find_old_to_new(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "old", put: "new", safety: Safe, fixed: EachFinding),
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

fn find_no_new(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "new", put: "", safety: Safe, fixed: NoFinding),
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

fn find_no_note(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "// note\n", put: "", safety: Safe, fixed: EachFinding),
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

fn find_first_one_to_two(files: Files, _settings: Settings) -> List(Finding) {
  find_text(
    files,
    Replace(find: "1", put: "2", safety: Safe, fixed: FirstFinding),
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

fn find_twice_one(files: Files, _settings: Settings) -> List(Finding) {
  list.append(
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

/// Puts `0` before each `1` and makes the `1` a `2`, in one fix: an insert
/// at the start of the span that the other edit changes.
pub fn one_to_zero_two() -> Rule {
  create_rule(
    name: "Fix.OneToZeroTwo",
    description: "No 1.",
    check: OnModules(find_one_to_zero_two),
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

/// Two findings on each `1`, whose fixes insert `a` and `b` at its start:
/// two inserts at one place, with no certain order.
pub fn twice_insert() -> Rule {
  create_rule(
    name: "Fix.TwiceInsert",
    description: "No 1.",
    check: OnModules(find_twice_insert),
  )
}

fn find_twice_insert(files: Files, _settings: Settings) -> List(Finding) {
  list.append(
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
  let parts = string.split(source, text)
  list.take(parts, list.length(parts) - 1)
  |> list.fold(#(0, count_bytes(text), []), add_start)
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
  list.reverse(state.2)
}

fn count_bytes(text: String) -> Int {
  bit_array.byte_size(bit_array.from_string(text))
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

/// The rule of the doc of `add_fix`: a `Float` type gets an unsafe fix to
/// `Int`.
pub fn no_float() -> Rule {
  create_rule(
    name: "Shop.NoFloat",
    description: "No Float.",
    check: OnModules(find_floats),
  )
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
