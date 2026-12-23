.PHONY: build run test check package clean

RELEASE_ROOT := _build/default/rel

build: ## Compile and assemble the server release
	rebar3 release

run: build ## Run the game on http://localhost:8080
	bin/run.sh

test: ## Rules, world and protocol tests, then the front end and the scripts
	rebar3 eunit
	node --test "test/web/*_test.js" "test/deploy/*_test.js"

check: test ## Everything above, plus static analysis
	rebar3 xref
	rebar3 dialyzer
	shellcheck -x bin/*.sh deploy/*.sh

package: build ## Pack the release for a server
	tar --create --gzip --owner=0 --group=0 --directory $(RELEASE_ROOT) --file _build/environmental_factors.tar.gz environmental_factors

clean:
	rm -rf _build
