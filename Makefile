PREFIX ?= $(HOME)/.local

.PHONY: test test-unit test-integration install link uninstall

test: test-unit test-integration

test-unit:
	bats tests/unit

test-integration:
	bats tests/integration

install:
	./install.sh

link:
	ln -sf "$(CURDIR)/bin/anycron" "$(PREFIX)/bin/anycron"

uninstall:
	rm -f "$(PREFIX)/bin/anycron"
