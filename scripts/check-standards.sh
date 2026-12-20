#!/bin/sh
# Runs the whole Dream rule set on this repository, as the workflow
# Standards does: it gets the rule package at the ref that
# scripts/dream-standards-ref names, and checks the package and the
# commits of the branch from the base, the branch of the remote that
# scripts/base-branch names. make check and the pre-push hook run it.
#
#   sh scripts/check-standards.sh
#
# With no network, the run uses the last fetch of the base and the checkout
# of the rule package that is there.
set -eu

quality=$(cd "$(dirname "$0")/.." && pwd)
branch=$(tr -d '[:space:]' <"$quality/scripts/base-branch")
sh "$quality/scripts/get-dream-standards.sh"
git -C "$quality" fetch --quiet origin "+$branch:refs/remotes/origin/$branch" 2>/dev/null ||
  echo "Could not fetch origin/$branch: the check uses the copy of it that is here." >&2
if ! git -C "$quality" rev-parse --quiet --verify "origin/$branch" >/dev/null; then
  echo "Error: there is no branch origin/$branch to check the commits from." >&2
  echo "Fix: connect to the network and run git fetch origin $branch, then run the check again." >&2
  exit 2
fi
cd "$quality"
sh scripts/check-dream-standards.sh build/dream_standards check --base="origin/$branch"
