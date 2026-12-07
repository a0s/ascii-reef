# ASCII Reef in a terminal: the engine and the kit from ../common, as they are, and main.swift.
#
#   make            build/asciireef
#   make run        run it in this terminal
#   make check      build, then draw a frame of each scene without a terminal
#   make install    copy it to $(PREFIX)/bin
#   make clean
#
# Needs a Swift toolchain: on Linux one from swift.org (built and tested with 6.4.3), on a Mac Xcode's.

SWIFTC ?= swiftc
PREFIX ?= /usr/local
# As in the screen saver's Makefile: the scene has one owner, and the checks of exclusive access cost a quarter of a frame.
OPT    := -O -wmo -enforce-exclusivity=unchecked
COMMON := $(wildcard ../common/Engine/*.swift ../common/Kit/*.swift)

# The Swift runtime and Foundation go into the program, so it runs where Swift is not installed.
# LINK= links them dynamically instead: a much smaller file that needs the toolchain's libraries.
# On a Mac they are the system's: there is nothing to link in.
ifeq ($(shell uname -s),Darwin)
LINK   ?=
else
LINK   ?= -static-stdlib
endif

.PHONY: all run check install clean

all: build/asciireef

build/asciireef: main.swift $(COMMON)
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefTerminal main.swift $(COMMON) $(LINK) -o $@

run: build/asciireef
	build/asciireef

check: build/asciireef
	@set -e; for s in reef aquarium forest; do \
		out=$$(build/asciireef --dump --scene $$s --cols 100 --rows 30 --no-hud); \
		echo "$$out" | sed -n 1p; \
	done

install: build/asciireef
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 755 build/asciireef $(DESTDIR)$(PREFIX)/bin/asciireef

clean:
	rm -rf build
