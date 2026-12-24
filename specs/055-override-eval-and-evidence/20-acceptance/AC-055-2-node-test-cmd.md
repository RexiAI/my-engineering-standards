# AC-055 (Task 2): Node test-command detection

## AC-055-07 — `test` and `test:e2e` both run
Given a child repo whose package.json has `"scripts": {"test": "x", "test:e2e": "y"}`
When `spec-gate-defaults.sh test-cmd` runs
Then it prints `npm test && npm run test:e2e` and exits 0

## AC-055-08 — `test` only is unchanged
Given package.json with `"scripts": {"test": "x"}`
When `test-cmd` runs
Then it prints `npm test`

## AC-055-09 — No `test` script falls through to the next rule
Given package.json `{}` and a `go.mod`
When `test-cmd` runs
Then it prints `go test ./...`

## AC-055-10 — No `test` script and no other stack fails loudly
Given package.json `{"scripts": {"build": "x"}}` and no other stack marker
When `test-cmd` runs
Then it exits 1 and stderr contains `no test stack detected`

## AC-055-11 — `test` outside `scripts` does not count
Given package.json `{"name": "test", "scripts": {"lint": "x"}}` and a `go.mod`
When `test-cmd` runs
Then it prints `go test ./...`

## AC-055-12 — Python keeps precedence
Given a repo with both `pyproject.toml` and package.json with a `test` script
When `test-cmd` runs
Then it prints a pytest command
