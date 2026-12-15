//// How serious an offense is. Configuration can override a rule's default.

/// The severity of an offense.
pub type Severity {
  /// A rule the repo treats as a hard failure.
  Error
  /// A rule the repo treats as advisory.
  Warn
  /// A rule the repo does not run.
  Off
}
