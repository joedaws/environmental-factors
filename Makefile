.PHONY: build run test check clean

build: ## Compile and assemble the server release
	rebar3 release

run: build ## Run the game on http://localhost:8080
	bin/run.sh

test: ## Rules, world and protocol tests, then the front-end checks
	rebar3 eunit
	node --test "test/web/*_test.js"

check: test ## Everything above, plus static analysis
	rebar3 xref
	rebar3 dialyzer
	shellcheck -x bin/*.sh

clean:
	rm -rf _build
