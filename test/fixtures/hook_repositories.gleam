//// Git repositories with the hooks of the standards, for the tests of the
//// hooks. A template repository is made once: a package that has a copy
//// of the source of this tool in `dev/`, a recorded problem in
//// `src/shop/cart.gleam`, the hooks of `hook install`, and a private
//// folder that the pre-commit hook built once. Each test copies it, and
//// runs its Git steps as a shell script in the copy.
////
//// A copy of the template keeps the built private folder: the copy
//// writes its own path into the folder, as the hook does after a build.
//// So the first commit of a test does not compile the tool again. A
//// build has no path in it, so its copy works in the new folder. The
//// tests of an empty, moved, copied or broken private folder make that
//// state in their own steps, and the hook builds again.
////
//// The source of the tool is in the repository, and not a path
//// dependency: the hooks build a copy of the staged files in the Git
//// folder, and with a path dependency Gleam resolves the versions again
//// with Hex for each new copy.
////
//// No test fetches anything. The template depends only on the packages
//// from Hex that the tool needs, at the exact versions of the manifest of
//// the root package, so Gleam takes them from its own cache, which the
//// download of the root package filled. A dependency of the root from Git
//// or a path is not a dependency of the template: its source goes into
//// `dev/`, next to the source of the tool. So a new version of a
//// dependency changes only `gleam.toml` and `manifest.toml` of the root.

import fixtures/packages.{get_current_directory, save_file}
import gleam/dict.{type Dict}
import gleam/list.{append, each, filter, filter_map, map}
import gleam/result
import gleam/set.{type Set}
import gleam/string.{join, split, starts_with, trim}
import simplifile.{copy_directory, create_directory_all, delete, read}
import tom.{type Toml}

/// The folder of all repositories of the hook tests. Spotlight on macOS
/// does not index a folder whose name ends in `.noindex`, so it does not
/// read the many files that each test writes.
const folder = "build/hooks.noindex"

/// The folder of the template repository.
const template = "build/hooks.noindex/test-hook-template"

/// Makes the template repository. Each test of the hooks copies it.
pub fn create_hook_template() -> Result(Nil, String) {
  let _ = delete(template)
  let assert Ok(Nil) = copy_directory("src", template <> "/dev")
  let assert Ok(Nil) = create_directory_all(template <> "/src/shop")
  let dependencies = create_template_dependencies()
  each(dependencies.copied, copy_dependency_source)
  save_file(template <> "/gleam.toml", dependencies.gleam_toml)
  save_file(template <> "/manifest.toml", dependencies.manifest)
  save_file(template <> "/dev/our_standards.gleam", shop_standards)
  save_file(template <> "/STANDARDS.md", shop_document)
  save_file(template <> "/.gitignore", "build\n")
  case run_steps(template, template_steps) {
    #(0, _) -> Ok(Nil)
    #(_, output) -> Error("the template of the hook tests: " <> output)
  }
}

/// Deletes the repositories of the hook tests, after the last test. The
/// shell deletes them, because a delete file by file from Erlang takes
/// longer than the time of a hook of the tests.
pub fn delete_hook_repositories() -> Result(Nil, String) {
  case run_steps(".", "rm -rf " <> folder) {
    #(0, _) -> Ok(Nil)
    #(_, output) -> Error("the repositories of the hook tests: " <> output)
  }
}

/// Copies the template repository to `build/hooks.noindex/test-hook-<name>`, and gives
/// its folder. It first deletes that folder and each folder of the test
/// next to it, `test-hook-<name>-*`. On APFS the copy shares the blocks of the template.
pub fn create_hooked_repository(name: String) -> String {
  let root = folder <> "/test-hook-" <> name
  // A run that stopped before its last step can leave the folders of a
  // test, such as its remote. Git then pushes to an old remote.
  let assert #(0, _) = run_steps(".", "rm -rf " <> root <> " " <> root <> "-*")
  let assert #(0, _) = run_steps(".", "copy " <> template <> " " <> root)
  let assert #(0, _) = run_steps(root, place_steps)
  get_current_directory() <> "/" <> root
}

/// The shell function `copy`, which copies a folder. On APFS, `cp -c`
/// makes a copy that shares the blocks of the first. Where `cp` has no
/// `-c`, a plain copy runs, with no part of the first try left over.
const copy_function =
  "copy() { cp -Rc \"$1\" \"$2\" 2> /dev/null || { rm -rf \"$2\" && cp -R \"$1\" \"$2\"; }; }"

/// Writes the path of the private folder of a copy into the folder.
const place_steps =
  "printf '%s\\n' \"$(git rev-parse --absolute-git-dir)/dream_quality/%2F\" > .git/dream_quality/%2F/place"

/// Runs `steps` with `sh` in `root`, with the Git settings of the tests
/// and the shell functions of `prelude`. Gives the exit code, and the
/// output with the errors.
pub fn run_steps(root: String, steps: String) -> #(Int, String) {
  run_program(
    "sh",
    arguments: [
      "-c",
      join(
        [
          prelude,
          "tool_root='" <> get_current_directory() <> "'",
          copy_function,
          steps,
        ],
        "\n",
      ),
    ],
    folder: root,
  )
}

/// The Git settings of the tests: none of this computer, a fixed author,
/// and no editor. `bad <name>` prints a function with a nested case, and
/// `good <name>` one with no problem. `try_both` makes a commit with a new
/// problem, then a commit of correct code, and prints both exit codes.
const prelude =
  "set -u
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com GIT_EDITOR=true
bad() { printf 'pub fn %s(x) {\\n  case x {\\n    1 ->\\n      case x {\\n        2 -> 1\\n        _ -> 2\\n      }\\n    _ -> 3\\n  }\\n}\\n' \"$1\"; }
good() { printf 'pub fn %s(x) {\\n  x + 1\\n}\\n' \"$1\"; }
room=.git/dream_quality/%2F
try_both() {
  bad extra >> src/shop/page.gleam; git commit -qam bad > /dev/null 2>&1; b=$?
  [ $b = 0 ] && git reset -q --soft HEAD~1
  good show > src/shop/page.gleam; good later >> src/shop/page.gleam
  git commit -qam good > /dev/null 2>&1; g=$?
  echo \"bad $b good $g\"
}
# Runs a command with no terminal, so that a hook cannot ask a question.
no_tty() { perl -MPOSIX -e 'my $p = fork; if ($p) { waitpid($p, 0); exit($? >> 8) } setsid(); exec @ARGV' \"$@\"; }
# Runs a command in a terminal, and gives the answer $1 to the question of a hook.
answer() { python3 -c '
import os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    os.execvp(\"sh\", [\"sh\", \"-c\", sys.argv[2]])
seen = b\"\"
sent = False
while True:
    try:
        data = os.read(fd, 1024)
    except OSError:
        break
    if not data:
        break
    seen += data
    if not sent and b\"[y/N]\" in seen:
        os.write(fd, sys.argv[1].encode() + b\"\\n\")
        sent = True
sys.stdout.write(seen.decode(errors=\"replace\"))
_, status = os.waitpid(pid, 0)
sys.exit(os.waitstatus_to_exitcode(status))
' \"$1\" \"$2\"; }
# Copies the package into the folder $1, commits it, and installs its hooks.
# The package is a copy of the root package, so it starts with a copy of the
# two builds of the root package: its own, and the one in its private folder.
# So no test builds the same package from nothing. $1 is a plain name.
add_package() {
  mkdir -p \"$1\" && cp -R gleam.toml manifest.toml dev src STANDARDS.md standards_baseline .gitignore \"$1/\" || return 1
  copy build \"$1/build\" || return 1
  git add -A \"$1\" && git commit --no-verify -qm \"fix: the package $1\" || return 1
  (cd \"$1\" && gleam run --no-print-progress -m our_standards -- hook install > /dev/null 2>&1) || return 1
  seed_seat \"$(git rev-parse --absolute-git-dir)\" \"%2F$1\" \"$1/\"
}
# Gives a new private folder the build of the root package, as the hook
# would after its first build, so no test builds the same package from
# nothing when it only moves it: $1 is the Git folder, $2 the name of the
# private folder, $3 the folder of the package in the tree, with a / at its
# end or empty, and $4 the build to copy, by default the one of the root.
seed_seat() {
  seat=\"$1/dream_quality/$2\"
  mkdir -p \"$seat/tree/$3\" && copy \"${4:-$room/tree/build}\" \"$seat/tree/$3build\" && printf '%s\\n' \"$seat\" > \"$seat/place\"
}
# Makes each package from Hex in manifest.toml a path dependency to the
# download of this tool in $tool_root/build/packages, at the same version,
# and writes manifest.toml again. Gleam asks Hex for the versions of each
# package that has a path dependency, also with a manifest, unless every
# dependency is a path. A test that adds a path dependency runs this
# first, so that it needs no network.
local_dependencies() {
  names=$(sed -n 's/^  { name = \"\\([^\"]*\\)\".*source = \"hex\".*/\\1/p' manifest.toml)
  [ -n \"$names\" ] || return 1
  { sed '/^\\[dependencies\\]/,$d' gleam.toml; echo '[dependencies]'
    for name in $names; do printf '%s = { path = \"%s/build/packages/%s\" }\\n' \"$name\" \"$tool_root\" \"$name\"; done
  } > gleam.tmp && mv gleam.tmp gleam.toml || return 1
  gleam deps download > /dev/null 2>&1
}
# Adds the rule Git.BranchWip, which reports a branch whose name starts with WIP, and commits it.
ask_branch_rule() {
  sed -e 's/  type Message, type MessageFinding, type Settings, Commit, OnMessages,/  type Message, type MessageFinding, type Settings, BranchName, Commit, OnMessages,/' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(create_rule(name: \\\"Git.BranchWip\\\", description: \\\"A branch is finished.\\\", check: OnMessages([BranchName], find_wip))) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the rule of branches' > /dev/null
}
# Adds the rules Git.ForbiddenFiles and Git.ForbiddenFilesIgnored for .env files, and commits them.
ask_secret_rules() {
  sed -e 's|^import dream_quality/rules/code.{no_nested_case}|import dream_quality/rules/code.{no_nested_case} import dream_quality/rules/git.{create_forbidden_paths, forbidden_files, forbidden_files_ignored}|' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(forbidden_files(create_forbidden_paths(patterns: [\\\"**\\/.env\\\"]))) |> add_rule(forbidden_files_ignored(create_forbidden_paths(patterns: [\\\"**\\/.env\\\"]))) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the rules of secret files' > /dev/null
}
# Adds the item Docs.Read for src to the standards, with the checklist at the moment $1, and commits it.
ask_checklist() {
  sed -e 's/  type Message, type MessageFinding, type Settings, Commit, OnMessages,/  type Message, type MessageFinding, type Settings, ByReader, Commit, OnMessages, set_include,/' \\
    -e 's/  add_rule, create_standards, set_baseline, set_document, set_paths,/  AtEachCommit, InPullRequest, add_rule, create_standards, set_baseline, set_checklist_moment, set_document, set_paths,/' \\
    -e \"s/  |> set_baseline(\\\"standards_baseline\\\")/  |> add_rule(create_rule(name: \\\"Docs.Read\\\", description: \\\"The change reads well\\\", check: ByReader(steps: [\\\"Read the change.\\\"], good: \\\"It reads well.\\\", fix: \\\"Write it again.\\\")) |> set_include([\\\"src\\/**\\\"])) |> set_checklist_moment($1) |> set_baseline(\\\"standards_baseline\\\")/\" \\
    dev/our_standards.gleam > standards.tmp && mv standards.tmp dev/our_standards.gleam || return 1
  gleam run --no-print-progress -m our_standards > /dev/null 2>&1
  git add -A && git commit --no-verify -qm 'fix: the checklist' > /dev/null
}"

/// Makes the repository, records the problem of `load`, writes the files
/// of the standards, makes the first commit, installs the hooks, and runs
/// the pre-commit hook once, which builds the private folder and stages
/// nothing.
const template_steps =
  "bad load > src/shop/cart.gleam && good save >> src/shop/cart.gleam
good show > src/shop/page.gleam
git init -q -b main || exit 1
gleam run --no-print-progress -m our_standards -- baseline record Lint.NoNestedCase > /dev/null || exit 1
gleam run --no-print-progress -m our_standards > /dev/null || exit 1
git add -A && git commit -qm first || exit 1
gleam run --no-print-progress -m our_standards -- hook install > /dev/null || exit 1
.git/hooks/pre-commit > /dev/null 2>&1 || exit 1
[ -f .git/dream_quality/%2F/tree/build/dev/erlang/shop/ebin/shop.app ] && [ -z \"$(git status --porcelain)\" ]"

/// The `gleam.toml` and `manifest.toml` of the template, and the
/// dependencies of the root whose source goes into `dev/`.
type TemplateDependencies {
  TemplateDependencies(
    /// The text of `gleam.toml`.
    gleam_toml: String,
    /// The text of `manifest.toml`.
    manifest: String,
    /// The dependencies of the root from Git or a path.
    copied: List(String),
  )
}

/// Reads the dependencies of the root package and its manifest, and makes
/// the files of the template from them.
fn create_template_dependencies() -> TemplateDependencies {
  let assert Ok(root_text) = read("gleam.toml")
  let assert Ok(root) = tom.parse(root_text)
  let assert Ok(dependencies) = tom.get_table(root, ["dependencies"])
  let from_hex = filter_map(dict.to_list(dependencies), get_hex_range)
  let copied_names = filter_map(dict.to_list(dependencies), get_other_name)
  let assert Ok(manifest_text) = read("manifest.toml")
  let assert Ok(manifest) = tom.parse(manifest_text)
  let assert Ok(packages) = tom.get_array(manifest, ["packages"])
  let requirements = dict.from_list(filter_map(packages, get_requirements))
  let names = map(from_hex, get_first)
  let needed = add_needed(names, requirements:, needed: set.new())
  // The source of a copied dependency builds only with its own
  // dependencies, so each one must be in the template already.
  let assert [] =
    copied_names
    |> list.flat_map(get_package_requirements(_, requirements))
    |> filter(is_missing(_, needed))
  TemplateDependencies(
    gleam_toml: "name = \"shop\"\nversion = \"1.0.0\"\n\n[dependencies]\n"
      <> join(map(from_hex, create_dependency_line), "\n")
      <> "\n",
    manifest: create_manifest(manifest_text, needed:, names:),
    copied: copied_names,
  )
}

/// The name and the range of versions of a dependency from Hex, whose
/// value is a range, and not a table with `git` or `path`.
fn get_hex_range(
  dependency: #(String, Toml),
) -> Result(#(String, String), Nil) {
  case dependency.1 {
    tom.String(range) -> Ok(#(dependency.0, range))
    _ -> Error(Nil)
  }
}

/// The name of a dependency from Git or a path.
fn get_other_name(dependency: #(String, Toml)) -> Result(String, Nil) {
  case dependency.1 {
    tom.String(_) -> Error(Nil)
    _ -> Ok(dependency.0)
  }
}

/// The first part of a pair.
fn get_first(pair: #(String, String)) -> String {
  pair.0
}

/// The line of `gleam.toml` for a dependency from Hex.
fn create_dependency_line(dependency: #(String, String)) -> String {
  dependency.0 <> " = \"" <> dependency.1 <> "\""
}

/// The name of a package of the manifest, with the names of the packages
/// that it needs.
fn get_requirements(package: Toml) -> Result(#(String, List(String)), Nil) {
  case package {
    tom.InlineTable(fields) -> get_table_requirements(fields)
    _ -> Error(Nil)
  }
}

/// The name and the requirements of one table of the manifest.
fn get_table_requirements(
  fields: Dict(String, Toml),
) -> Result(#(String, List(String)), Nil) {
  use name <- result.try(result.replace_error(
    tom.get_string(fields, ["name"]),
    Nil,
  ))
  use needs <- result.map(result.replace_error(
    tom.get_array(fields, ["requirements"]),
    Nil,
  ))
  #(name, filter_map(needs, get_text))
}

/// The text of a TOML string.
fn get_text(value: Toml) -> Result(String, Nil) {
  case value {
    tom.String(text) -> Ok(text)
    _ -> Error(Nil)
  }
}

/// Adds each package in `names`, and each package that it needs, to
/// `needed`.
fn add_needed(
  names: List(String),
  requirements requirements: Dict(String, List(String)),
  needed needed: Set(String),
) -> Set(String) {
  case names {
    [] -> needed
    [name, ..rest] -> add_needed_name(name, rest:, requirements:, needed:)
  }
}

/// Adds one package and the packages that it needs, then the rest.
fn add_needed_name(
  name: String,
  rest rest: List(String),
  requirements requirements: Dict(String, List(String)),
  needed needed: Set(String),
) -> Set(String) {
  case set.contains(needed, name) {
    True -> add_needed(rest, requirements:, needed:)
    False ->
      add_needed(
        append(get_package_requirements(name, requirements), rest),
        requirements:,
        needed: set.insert(needed, name),
      )
  }
}

/// The packages that one package of the manifest needs.
fn get_package_requirements(
  name: String,
  requirements: Dict(String, List(String)),
) -> List(String) {
  result.unwrap(dict.get(requirements, name), [])
}

/// Whether a package is not in `needed`.
fn is_missing(name: String, needed: Set(String)) -> Bool {
  !set.contains(needed, name)
}

/// The manifest of the template: the lines of the root manifest for each
/// needed package, and the requirements of the dependencies from Hex.
fn create_manifest(
  manifest: String,
  needed needed: Set(String),
  names names: List(String),
) -> String {
  let lines = split(manifest, "\n")
  "packages = [\n"
  <> join(filter(lines, is_needed_package(_, set.to_list(needed))), "\n")
  <> "\n]\n\n[requirements]\n"
  <> join(filter(lines, is_requirement_of(_, names)), "\n")
  <> "\n"
}

/// Whether a line of the manifest is the table of a needed package.
fn is_needed_package(line: String, needed: List(String)) -> Bool {
  list.any(needed, is_package_line(line, _))
}

/// Whether a line of the manifest is the table of the package `name`.
fn is_package_line(line: String, name: String) -> Bool {
  starts_with(trim(line), "{ name = \"" <> name <> "\",")
}

/// Whether a line of the manifest is the requirement of one of `names`.
fn is_requirement_of(line: String, names: List(String)) -> Bool {
  list.any(names, is_requirement_line(line, _))
}

/// Whether a line of the manifest is the requirement of `name`.
fn is_requirement_line(line: String, name: String) -> Bool {
  starts_with(line, name <> " = {")
}

/// Copies the source of a dependency of the root, from the download of the
/// root package, into `dev/` of the template.
fn copy_dependency_source(name: String) -> Nil {
  let assert Ok(Nil) =
    copy_directory("build/packages/" <> name <> "/src", template <> "/dev")
  Nil
}

const shop_standards =
  "import dream_quality.{
  type Message, type MessageFinding, type Settings, Commit, OnMessages,
  create_message_finding, create_rule,
}
import dream_quality/command.{run_command_line}
import dream_quality/rules/code.{no_nested_case}
import dream_quality/standards.{
  add_rule, create_standards, set_baseline, set_document, set_paths,
}
import gleam/string

pub fn main() -> Nil {
  create_standards()
  |> add_rule(no_nested_case(max_depth: 1))
  |> add_rule(create_rule(
    name: \"Git.NoWip\",
    description: \"A commit is finished.\",
    check: OnMessages([Commit], find_wip),
  ))
  |> set_baseline(\"standards_baseline\")
  |> set_document(\"STANDARDS.md\")
  |> set_paths([\"src\"])
  |> run_command_line
}

fn find_wip(message: Message, _settings: Settings) -> List(MessageFinding) {
  case string.starts_with(message.title, \"WIP\") {
    True -> [create_message_finding(line: 1, message: \"the commit is not finished\")]
    False -> []
  }
}
"

const shop_document =
  "# Our standards

Our own text.

<!-- dream_quality:start -->
<!-- dream_quality:end -->

More of our own text.
"

@external(erlang, "dream_quality_fix", "run_program")
fn run_program(
  program: String,
  arguments arguments: List(String),
  folder folder: String,
) -> #(Int, String)
