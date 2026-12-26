SHELL = /bin/bash

prefix ?= /usr/local
bindir ?= $(prefix)/bin
libdir ?= $(prefix)/lib
srcdir = Sources

REPODIR = $(shell pwd)
BUILDDIR = $(REPODIR)/.build
SOURCES = $(shell find $(srcdir) -name "*.swift")

.DEFAULT_GOAL = build-for-release

build-for-release: $(SOURCES)
	@swift build \
		-c release \
		--disable-sandbox \
		--build-path "$(BUILDDIR)"

.PHONY: install
install: build-for-release
	@install -d "$(bindir)"
	@install "$(wildcard $(BUILDDIR)/**/release/iosdevdirectory)" "$(bindir)"

.PHONY: uninstall
uninstall:
	@rm -rf "$(bindir)/iosdevdirectory"

.PHONY: distclean
distclean:
	@rm -f $(BUILDDIR)/release

.PHONY: clean
clean: distclean
	@rm -rf $(BUILDDIR)
