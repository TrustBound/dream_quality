/// Flagged with `few_parameters(max_unlabelled: 2)`: which number is the
/// timeout?
pub fn run_jobs(jobs: List(String), limit: Int, timeout: Int) -> Int {
  limit + timeout + count(jobs)
}

/// Passes: the labels say what each number is at the call.
pub fn run_jobs_labelled(
  jobs: List(String),
  limit limit: Int,
  timeout timeout: Int,
) -> Int {
  limit + timeout + count(jobs)
}

fn count(jobs: List(String)) -> Int {
  case jobs {
    [] -> 0
    [_, ..rest] -> 1 + count(rest)
  }
}
