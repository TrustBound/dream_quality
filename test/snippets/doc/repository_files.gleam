import dream_quality.{
  type AddedFile, type Finding, type Problem, type RepositoryFiles, type Rule,
  type RuleProblem, type Settings, AddedFile, OnRepository, create_file_finding,
  create_repository_files, create_rule, get_added_files, get_ignore_paths,
  get_ignored_paths, get_tracked_files, is_repository_check,
  run_rules_on_repository, validate_rules,
}
import gleam/list.{contains, filter, map}
import gleam/result
import gleam/string.{ends_with}

/// Reports each log file in Git, and a package where Git does not ignore
/// `x.log`.
pub fn no_logs() -> Rule {
  create_rule(
    name: "Git.NoLogs",
    description: "No log file is in Git, and Git ignores log files.",
    check: OnRepository(ignore_paths: get_log_paths, find: find_logs),
  )
}

/// A package that tracks `debug.log`, which the commit 1a2b3c4 added, and
/// where Git does not ignore `x.log`.
pub fn get_shop_files() -> RepositoryFiles {
  create_repository_files(
    tracked: ["src/shop.gleam", "debug.log"],
    added: [AddedFile(path: "debug.log", commit: "1a2b3c4", kept: True)],
    ignored: [],
  )
}

/// Two messages: Git does not ignore `x.log`, and `debug.log` is in Git.
pub fn get_log_messages() -> Result(List(String), List(RuleProblem)) {
  use rules <- result.map(validate_rules([no_logs()]))
  run_rules_on_repository(get_shop_files(), rules)
  |> map(get_message)
}

/// True: the rule reads the files of Git.
pub fn is_no_logs_repository_check() -> Bool {
  is_repository_check(no_logs())
}

/// ["x.log"]: the path that the run asks Git about.
pub fn get_no_logs_ignore_paths() -> List(String) {
  get_ignore_paths(no_logs())
}

/// ["1a2b3c4"]: the commit that added `debug.log`.
pub fn get_added_commits() -> List(String) {
  get_added_files(get_shop_files()) |> map(get_commit)
}

fn get_log_paths(_settings: Settings) -> List(String) {
  ["x.log"]
}

fn find_logs(files: RepositoryFiles, _settings: Settings) -> List(Finding) {
  let logs =
    get_tracked_files(files)
    |> filter(ends_with(_, ".log"))
    |> map(create_log_finding)
  case contains(get_ignored_paths(files), "x.log") {
    True -> logs
    False -> [create_ignore_finding(), ..logs]
  }
}

fn create_log_finding(path: String) -> Finding {
  create_file_finding(path, message: path <> " is in Git: remove it")
}

fn create_ignore_finding() -> Finding {
  create_file_finding(
    ".gitignore",
    message: "Git does not ignore x.log: add *.log to .gitignore",
  )
}

fn get_message(problem: Problem) -> String {
  problem.message
}

fn get_commit(file: AddedFile) -> String {
  file.commit
}
