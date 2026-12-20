#!/bin/sh
# Keeps a checkout of the rule package dream_standards in
# build/dream_standards, at the ref that scripts/dream-standards-ref names,
# with its packages downloaded. The workflow Standards checks out the same
# ref, so a local run and the pull request use the same rules.
#
#   sh scripts/get-dream-standards.sh
#
# The first run clones the ref. A later run fetches it and moves the
# checkout to it. With no network, a later run keeps the checkout that is
# there, and says so with its commit. With no network and no checkout, it
# stops with an "Error:" and a "Fix:" line: there is no rule set to use.
set -eu

fail() {
  echo "Error: $1" >&2
  echo "Fix: $2" >&2
  exit 2
}

quality=$(cd "$(dirname "$0")/.." && pwd)
ref=$(tr -d '[:space:]' <"$quality/scripts/dream-standards-ref")
if [ -z "$ref" ]; then
  fail "scripts/dream-standards-ref names no ref." \
    "write the branch or the tag of dream_standards in scripts/dream-standards-ref, such as release/0.1.0."
fi
url=https://github.com/TrustBound/dream_standards.git
target="$quality/build/dream_standards"

if [ ! -d "$target/.git" ]; then
  mkdir -p "$quality/build"
  if ! git clone --quiet --depth 1 --branch "$ref" "$url" "$target"; then
    rm -rf "$target"
    fail "could not clone $ref of $url into build/dream_standards." \
      "connect to the network, and check that $ref is a branch or a tag of dream_standards, then run the script again."
  fi
elif git -C "$target" fetch --quiet --depth 1 origin "$ref"; then
  git -C "$target" checkout --quiet --detach FETCH_HEAD
else
  echo "Could not fetch $ref of $url, so build/dream_standards stays at $(git -C "$target" rev-parse --short HEAD)." >&2
fi

if ! (cd "$target" && gleam deps download >/dev/null 2>&1); then
  if [ ! -d "$target/build/packages" ]; then
    fail "could not download the packages of build/dream_standards." \
      "connect to the network, then run the script again."
  fi
  echo "Could not download the packages of build/dream_standards, so it keeps the ones that it has." >&2
fi
echo "build/dream_standards is at $(git -C "$target" rev-parse --short HEAD), the ref $ref."
