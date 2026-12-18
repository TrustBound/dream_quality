# dream_quality Makefile

.PHONY: build test format lint check-snippets check clean docs

# Run the tests with the line coverage gate (fails below 100%).
test:
	@gleam test

# Build the package, with every warning as an error
build:
	@gleam build --warnings-as-errors

# Format code
format:
	@gleam format src test dev

# Run the short list of the standards of this repo, dev/our_standards.gleam.
# The whole Dream rule set: sh scripts/check-dream-standards.sh <dream_standards>
lint:
	@gleam run -m our_standards

# Check that every code block in the docs matches a tested snippet
check-snippets:
	@gleam run -m dream_snippets

# CI-style check: format check, build, tests, the tool on itself, the
# snippet check, and the docs
check:
	@gleam format --check src test dev
	@gleam build --warnings-as-errors
	@gleam test
	@gleam run -m our_standards
	@gleam run -m dream_snippets
	@gleam docs build

# Build the documentation
docs:
	@gleam docs build

clean:
	@rm -rf build
	@gleam deps clean
