import dream_quality.{set_exclude, set_name}
import dream_quality/rules/code.{banned_calls}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// The calls that give local time.
const local_time_calls = [
  "gleam/time/calendar.local_offset", "calendar:local_time", "erlang:localtime",
]

/// The standards of a team that uses UTC outside the user interface.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> add_rule(
    banned_calls(calls: local_time_calls)
    |> set_name("Time.NoLocalTime")
    |> set_exclude(["src/shop/views/**"]),
  )
}
