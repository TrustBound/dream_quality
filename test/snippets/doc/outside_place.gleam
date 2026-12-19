import dream_quality.{type ReportedPlace, format_reported_place}

/// The words of the tool for a place that a rule reported outside a file.
pub fn format_outside_place(place: ReportedPlace, path path: String) -> String {
  format_reported_place(place) <> " of " <> path
}
