//// Which files a rule reports in. The command and the test kit both use
//// it, so the include and the exclude of a rule work the same in both.

import dream_quality.{type Rule, get_exclude, get_include}
import dream_quality/internal/glob
import gleam/list

/// A rule skips a file that its `exclude` covers, or that its `include`
/// leaves out. The path is relative to the package root.
pub fn is_skipped(rule: Rule, path: String) -> Bool {
  let include = get_include(rule)
  list.any(get_exclude(rule), glob.is_match(_, path))
  || { include != [] && !list.any(include, glob.is_match(_, path)) }
}
