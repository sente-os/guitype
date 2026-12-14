SWITCH ?= guitype
OPAM = opam exec --switch=$(SWITCH) --

.DEFAULT_GOAL := help
.PHONY: help setup build test lint release

help: ## list targets
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-8s %s\n", $$1, $$2}'

setup: ## create the switch and install dependencies
	@opam switch list --short | grep -qx $(SWITCH) || opam switch create $(SWITCH) --empty -y
	opam repo add open-opam https://github.com/open-opam/opam-repository.git --switch=$(SWITCH) --rank=1
	opam install . --switch=$(SWITCH) --deps-only --with-test --with-dev-setup -y

build: ## build everything
	$(OPAM) dune build @all

test: ## run the tests that need no Haiku
	$(OPAM) dune test --force

lint: ## check the release build, the layout and the rules
	$(OPAM) dune build @all @fmt
	$(OPAM) dune build --profile release @all
	$(OPAM) litany check

release: ## tag VERSION and make its release
	open-opam release $(VERSION)
