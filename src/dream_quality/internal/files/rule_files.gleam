//// Which files a rule reports in. The command and the test kit both use
//// it, so the include and the exclude of a rule work the same in both.

import dream_quality.{type Rule, get_exclude, get_include}
import dream_quality/internal/files/glob.{is_match}
import gleam/list.{any}

/// A rule skips a file that its `exclude` covers, or that its `include`
/// leaves out. The path is relative to the package root.
pub fn is_skipped(rule: Rule, path: String) -> Bool {
  any(get_exclude(rule), is_match(_, path)) || is_not_included(rule, path)
}

/// The rule has an include list, and no pattern of it matches the path.
fn is_not_included(rule: Rule, path: String) -> Bool {
  let include = get_include(rule)
  include != [] && !any(include, is_match(_, path))
}
