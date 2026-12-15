# dream_standards Makefile

.PHONY: build test format check clean docs

# Run the tests with the line coverage gate (fails below 100%).
test:
	@gleam test

# Build the package
build:
	@gleam build

# Format code
format:
	@gleam format src test

# CI-style check: format check, build, tests
check:
	@gleam format --check src test
	@gleam build
	@gleam test

# Build the documentation
docs:
	@gleam docs build

clean:
	@rm -rf build
	@gleam deps clean