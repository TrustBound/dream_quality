# dream_quality Makefile

.PHONY: build test format lint check-snippets check clean docs hooks

# The base of each check: the branch of the remote that
# scripts/dream-standards-ref names. A check counts only the commits of the
# branch from there.
STANDARDS_BASE = origin/$(shell tr -d '[:space:]' < scripts/dream-standards-ref)

# Run the tests with the line coverage gate (fails below 100%).
test:
	@gleam test

# Build the package, with every warning as an error
build:
	@gleam build --warnings-as-errors

# Format code
format:
	@gleam format src test dev

# Run the short list of the standards of this repo, dev/our_standards.gleam,
# on the package and on the commits of the branch from its base.
# The whole Dream rule set: sh scripts/check-standards.sh
lint:
	@gleam run -m our_standards -- check --base=$(STANDARDS_BASE)

# Check that every code block in the docs matches a tested snippet
check-snippets:
	@gleam run -m dream_snippets

# CI-style check: format check, build, tests, the tool on itself, the
# snippet check, the docs, and the whole Dream rule set
check:
	@gleam format --check src test dev
	@gleam build --warnings-as-errors
	@gleam test
	@gleam run -m our_standards -- check --base=$(STANDARDS_BASE)
	@gleam run -m dream_snippets
	@gleam docs build
	@sh scripts/check-standards.sh

# Install the hooks of the short list, and make the pre-push hook run the
# whole Dream rule set too
hooks:
	@gleam run -m our_standards -- hook install
	@hook="$$(git rev-parse --git-path hooks)/pre-push"; \
	grep -q 'scripts/check-standards.sh' "$$hook" || \
	printf '%s\n' 'sh scripts/check-standards.sh || exit 1' >> "$$hook"

# Build the documentation
docs:
	@gleam docs build

clean:
	@rm -rf build
	@gleam deps clean
