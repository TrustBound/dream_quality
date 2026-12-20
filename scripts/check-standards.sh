#!/bin/sh
# Runs the whole Dream rule set on this repository, as the workflow
# Standards does: it gets the rule package at the ref that
# scripts/dream-standards-ref names, and checks the package and the
# commits of the branch from the base, the branch of the remote with the
# same name. make check and the pre-push hook run it.
#
#   sh scripts/check-standards.sh
#
# The base is read from the same file, so the commits before the start of
# the branch are not counted. With no network, the run uses the last fetch
# of the base and the checkout of the rule package that is there.
set -eu

quality=$(cd "$(dirname "$0")/.." && pwd)
ref=$(tr -d '[:space:]' <"$quality/scripts/dream-standards-ref")
sh "$quality/scripts/get-dream-standards.sh"
git -C "$quality" fetch --quiet origin "+$ref:refs/remotes/origin/$ref" 2>/dev/null ||
  echo "Could not fetch origin/$ref: the check uses the copy of it that is here." >&2
if ! git -C "$quality" rev-parse --quiet --verify "origin/$ref" >/dev/null; then
  echo "Error: there is no branch origin/$ref to check the commits from." >&2
  echo "Fix: connect to the network and run git fetch origin $ref, then run the check again." >&2
  exit 2
fi
cd "$quality"
sh scripts/check-dream-standards.sh build/dream_standards check --base="origin/$ref"
