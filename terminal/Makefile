# ASCII Reef in a Linux terminal: the engine from ../Sources/AsciiReef, as it is, and main.swift.
#
#   make            build/asciireef
#   make run        run it in this terminal
#   make check      build, then draw a frame of each scene without a terminal
#   make install    copy it to $(PREFIX)/bin
#   make clean
#
# Needs a Swift toolchain for Linux (built and tested with 6.4.3).

SWIFTC ?= swiftc
PREFIX ?= /usr/local
# The Swift runtime and Foundation go into the program, so it runs where Swift is not installed.
# LINK= links them dynamically instead: a much smaller file that needs the toolchain's libraries.
LINK   ?= -static-stdlib
# As in the screen saver's Makefile: the scene has one owner, and the checks of exclusive access cost a quarter of a frame.
OPT    := -O -wmo -enforce-exclusivity=unchecked
ENGINE := $(addprefix ../Sources/AsciiReef/,$(addsuffix .swift,Core CellBuffer Seabed Fish Crab Jellyfish \
          Anemone Habitat Reef Weed Kelp Clam Aquarium Forest Scene))

ifeq ($(shell uname -s),Darwin)
$(error terminal/ builds on Linux. On a Mac, the screen saver itself is the way to see the reef)
endif

.PHONY: all run check install clean

all: build/asciireef

# Apple's simd module does not exist on Linux: simd.swift stands in for it, as a module of that name.
build/simd.o: simd.swift
	@mkdir -p build
	$(SWIFTC) -O -parse-as-library -module-name simd -emit-module -emit-module-path build/simd.swiftmodule \
		-c simd.swift -o build/simd.o

build/asciireef: main.swift $(ENGINE) build/simd.o
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefTerminal -I build \
		main.swift $(ENGINE) build/simd.o $(LINK) -o $@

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
