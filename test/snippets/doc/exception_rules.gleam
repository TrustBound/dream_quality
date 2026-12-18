import dream_quality.{set_severity}
import dream_quality/rules/exceptions.{no_reason, unused}
import dream_quality/severity.{Off, Warn}
import dream_quality/standards.{type Standards, create_standards, set_rule}

/// The four rules of the exceptions are on in each new standards. This
/// team makes an exception that covers nothing a warning, and turns off
/// the rule that asks for a reason.
pub fn create_shop_standards() -> Standards {
  create_standards()
  |> set_rule(unused() |> set_severity(Warn))
  |> set_rule(no_reason() |> set_severity(Off))
}
