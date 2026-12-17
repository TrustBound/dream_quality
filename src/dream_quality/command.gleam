//// The command of a package: the module in `dev/` that holds the standards
//// of the package calls `run_command`.

import dream_quality/standards.{type Standards}

/// Runs the whole command.
@external(erlang, "dream_quality_main", "run_command")
pub fn run_command(standards: Standards) -> Nil
