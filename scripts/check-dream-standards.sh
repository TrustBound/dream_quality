#!/bin/sh
# Checks this Dream Quality checkout with the Dream rule set, as the package
# dream_standards gives it, with no publish and no network. Run it from any
# folder:
#
#   sh scripts/check-dream-standards.sh ../dream_standards
#   sh scripts/check-dream-standards.sh ../dream_standards check --base=release/0.1.0
#   sh scripts/check-dream-standards.sh ../dream_standards fix
#
# The first argument is the path of a dream_standards checkout. The script
# passes the other arguments on to the run, so `check`, `fix`, `--branch`
# and `--base` work as they do with dev/our_standards.gleam.
#
# The script copies the dream_standards checkout to a temporary folder and
# points its dream_quality dependency at this checkout, in gleam.toml and in
# manifest.toml, so that the build holds Dream Quality one time and keeps
# the versions that the manifest locks. A git package comes from the
# build/packages folder of one of the two checkouts, and a Hex package from
# the package cache of Gleam. The network is closed for each gleam command,
# so a missing package stops the script with an "Error:" and a "Fix:" line.
# The run uses the paths and the excludes of dev/our_standards.gleam, and
# also excludes fixtures/, whose files do not compile on purpose. It adds
# the rules of get_added_rules of dev/our_standards.gleam, and it alone
# writes the section of AGENTS.md and the checklist of the template of a
# pull request. The
# temporary folder is removed when the script ends, also after INT or TERM.
set -eu

fail() {
  echo "Error: $1" >&2
  echo "Fix: $2" >&2
  exit 2
}

if [ "$#" -lt 1 ] || [ -z "$1" ]; then
  fail "give the path of a dream_standards checkout as the first argument." \
    "run the script like this: sh scripts/check-dream-standards.sh ../dream_standards"
fi
if [ ! -f "$1/gleam.toml" ] || ! grep -q '^name = "dream_standards"$' "$1/gleam.toml"; then
  fail "$1 is not a dream_standards checkout." \
    "give the path of a folder whose gleam.toml has name = \"dream_standards\"."
fi
if [ ! -f "$1/manifest.toml" ]; then
  fail "$1 has no manifest.toml, so its versions are not locked." \
    "run gleam deps download in $1 one time, with the network on."
fi
standards=$(cd "$1" && pwd)
shift
quality=$(cd "$(dirname "$0")/.." && pwd)
if ! grep -q '^name = "dream_quality"$' "$quality/gleam.toml"; then
  fail "the script is not in a Dream Quality checkout." \
    "run the copy of the script in scripts/ of your Dream Quality checkout."
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/check-dream-standards.XXXXXX")
child=""
cleanup() {
  if [ -n "$child" ]; then
    pkill -TERM -P "$child" 2>/dev/null || true
    kill -TERM "$child" 2>/dev/null || true
  fi
  rm -rf "$work"
}
trap 'cleanup' EXIT
trap 'exit 130' INT TERM

# Runs gleam with the network closed. The shell waits for it as a child,
# so INT and TERM stop the script at once, and cleanup stops gleam too.
closed=http://127.0.0.1:9
run_gleam() {
  HTTP_PROXY=$closed HTTPS_PROXY=$closed http_proxy=$closed \
    https_proxy=$closed ALL_PROXY=$closed gleam "$@" &
  child=$!
  set +e
  wait "$child"
  gleam_status=$?
  set -e
  child=""
  return "$gleam_status"
}

# The copy of dream_standards, without its git folder and its build.
checker="$work/checker"
mkdir "$checker"
(cd "$standards" && tar -cf - --exclude ./.git --exclude ./build .) |
  (cd "$checker" && tar -xf -)

# Dream Quality from this checkout, in the requirements and in the lock.
sed -e "s|^dream_quality = .*|dream_quality = { path = \"$quality\" }|" \
  "$standards/gleam.toml" >"$checker/gleam.toml"
sed -E \
  -e "s|^dream_quality = .*|dream_quality = { path = \"$quality\" }|" \
  -e "/^  \{ name = \"dream_quality\"/s|(, otp_app = \"[^\"]*\")?, source = .*|, source = \"local\", path = \"$quality\" },|" \
  "$standards/manifest.toml" >"$checker/manifest.toml"

# The git packages of the lock, from a checkout that has downloaded them
# at the same commit.
packages="$checker/build/packages"
mkdir -p "$packages"
printf '[packages]\n' >"$packages/packages.toml"
git_lines=""
for entry in $(sed -n -E 's/^  \{ name = "([^"]*)", version = "([^"]*)",.*source = "git",.*commit = "([^"]*)".*/\1:\2:\3/p' \
  "$checker/manifest.toml"); do
  name=${entry%%:*}
  rest=${entry#*:}
  version=${rest%%:*}
  commit=${rest#*:}
  found=""
  for root in "$quality" "$standards"; do
    if [ -d "$root/build/packages/$name" ] &&
      grep -q "^commit = \"$commit\"$" "$root/build/packages/packages.toml" 2>/dev/null; then
      cp -R "$root/build/packages/$name" "$packages/$name"
      found=yes
      break
    fi
  done
  if [ -z "$found" ]; then
    fail "the git package $name at commit $commit is not downloaded." \
      "run gleam deps download in $quality or in $standards, with the network on."
  fi
  printf '%s = "%s"\n' "$name" "$version" >>"$packages/packages.toml"
  git_lines="$git_lines
[git.$name]
commit = \"$commit\"
"
done
printf '%s\n' "$git_lines" >>"$packages/packages.toml"

# The run: the Dream rule set on this checkout, with the rules that this
# repository adds, Functions.FewParameters and Tests.FixtureProjects, from a copy of
# dev/our_standards.gleam (copied as dream_quality_own_standards, beside the
# dev modules of dream_standards), and with its paths and excludes, and fixtures/.
# This run alone writes the section of AGENTS.md and the checklist of the
# template of a pull request, so they hold every rule and every item.
mkdir -p "$checker/dev"
cp "$quality/dev/our_standards.gleam" "$checker/dev/dream_quality_own_standards.gleam"
cat >"$checker/dev/check_dream_standards.gleam" <<GLEAM
import dream_quality/command.{run_command_line}
import dream_quality/standards.{
  add_package, add_rule, create_standards, set_agent_document, set_exclude,
  set_paths, set_root,
}
import dream_standards.{create_dream_standards}
import dream_quality_own_standards.{get_added_rules}
import gleam/list.{fold}

pub fn main() -> Nil {
  create_standards()
  |> add_package(create_dream_standards())
  |> fold(over: get_added_rules(), from: _, with: add_rule)
  |> set_root("$quality")
  |> set_paths(["src", "test"])
  |> set_exclude([
    "test/fixtures/valid.gleam", "test/snippets/rules/**", "fixtures/**",
  ])
  |> set_agent_document("AGENTS.md")
  |> run_command_line
}
GLEAM

# The short list of dev/our_standards.gleam holds rules of the Dream rule
# set, so that a commit is checked as the pull request is. Each of its rules
# must be in the Dream rule set, or in get_added_rules, with the same
# severity, include, exclude and settings. A rule on the list `allowed`
# may differ, for the reason beside it.
cat >"$checker/dev/compare_quick_list.gleam" <<'GLEAM'
import dream_quality.{
  type Rule, format_setting_value, get_exclude, get_include, get_name,
  get_setting_name, get_setting_values, get_severity,
}
import dream_quality/standards.{
  add_package, add_rule, create_standards, get_rules,
}
import dream_quality_own_standards.{
  create_dream_quality_standards, get_added_rules,
}
import dream_standards.{create_dream_standards}
import gleam/io
import gleam/list
import gleam/string

/// The rules of the short list that may differ from the Dream rule set,
/// each with its reason.
const allowed: List(#(String, String)) = []

@external(erlang, "erlang", "halt")
fn halt(code: Int) -> Nil

pub fn main() -> Nil {
  let dream =
    create_standards()
    |> add_package(create_dream_standards())
    |> list.fold(over: get_added_rules(), from: _, with: add_rule)
    |> get_rules
  let differences =
    create_dream_quality_standards()
    |> get_rules
    |> list.filter_map(fn(rule) { compare_rule(rule, dream) })
  case differences {
    [] -> Nil
    _ -> {
      io.println_error(string.join(differences, "\n"))
      halt(2)
    }
  }
}

fn compare_rule(rule: Rule, dream: List(Rule)) -> Result(String, Nil) {
  let name = get_name(rule)
  let quick = describe_rule(rule)
  case list.key_find(allowed, name), list.find(dream, fn(other) { get_name(other) == name }) {
    Ok(_), _ -> Error(Nil)
    Error(Nil), Error(Nil) ->
      Ok(name <> ": the short list has it, and the Dream rule set does not")
    Error(Nil), Ok(other) ->
      case describe_rule(other) == quick {
        True -> Error(Nil)
        False ->
          Ok(name <> ": the short list has " <> quick <> ", and the Dream rule set has " <> describe_rule(other))
      }
  }
}

fn describe_rule(rule: Rule) -> String {
  let settings =
    get_setting_values(rule)
    |> list.map(fn(value) {
      get_setting_name(value) <> " = " <> format_setting_value(value)
    })
    |> list.sort(string.compare)
  "severity "
  <> string.inspect(get_severity(rule))
  <> ", include ["
  <> string.join(get_include(rule), ", ")
  <> "], exclude ["
  <> string.join(get_exclude(rule), ", ")
  <> "], settings ["
  <> string.join(settings, "; ")
  <> "]"
}
GLEAM

# On the first gleam command in a new folder, Gleam has no fingerprint of
# the path package dream_quality yet, so it resolves the versions again,
# which needs the network. That try writes the fingerprint, and the second
# try reads the versions from manifest.toml. A package that is really
# missing fails both tries.
cd "$checker"
if ! run_gleam deps download >"$work/download.log" 2>&1; then
  if ! run_gleam deps download >"$work/download.log" 2>&1; then
    cat "$work/download.log" >&2
    fail "a package of $standards/manifest.toml is not downloaded, or the requirements of this checkout are not the ones that the manifest locks." \
      "run gleam deps download in $standards with the network on, then run the script again."
  fi
fi
if ! run_gleam build >"$work/build.log" 2>&1; then
  cat "$work/build.log" >&2
  fail "the checker package did not build; the lines above give the error." \
    "repair the error in this checkout or in $standards, then run the script again."
fi
if ! run_gleam run --no-print-progress -m compare_quick_list; then
  fail "the short list of dev/our_standards.gleam differs from the Dream rule set; the lines above name each rule." \
    "give each rule of the short list the settings of the Dream rule set, or add it to allowed in this script with its reason."
fi
if run_gleam run --no-print-progress -m check_dream_standards -- "$@"; then
  exit 0
else
  exit "$gleam_status"
fi
