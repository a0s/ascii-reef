# ASCII Reef in a terminal: the engine and the kit from ../common, as they are, and main.swift.
#
#   make            build/asciireef
#   make run        run it in this terminal
#   make check      build, then draw a frame of each scene without a terminal
#   make install    copy it to $(PREFIX)/bin
#   make static     build/asciireef-<arch>-static: no dependencies at all, for any Linux of that architecture
#   make clean
#
# Needs a Swift toolchain: on Linux one from swift.org (built and tested with 6.4.3), on a Mac Xcode's.

SWIFTC ?= swiftc
PREFIX ?= /usr/local
# As in the screen saver's Makefile: the scene has one owner, and the checks of exclusive access cost a quarter of a frame.
OPT    := -O -wmo -enforce-exclusivity=unchecked
COMMON := $(wildcard ../common/Engine/*.swift ../common/Kit/*.swift ../common/Creatures/*.swift)

# The Swift runtime and Foundation go into the program, so it runs where Swift is not installed.
# LINK= links them dynamically instead: a much smaller file that needs the toolchain's libraries.
# On a Mac they are the system's: there is nothing to link in.
ifeq ($(shell uname -s),Darwin)
LINK   ?=
else
LINK   ?= -static-stdlib
endif

# A fully static program needs Swift's Static Linux SDK (swift.org, "Static Linux SDK"), installed with
# `swift sdk install`. ARCH picks x86_64 or aarch64. The aarch64 one does not run on the ARMv8.0 cores of a
# Raspberry Pi 3, 4 or CM4 with the SDK of Swift 6.4.3 (swiftlang/swift#93987, fixed in later SDKs):
# for those, build on aarch64 Linux with `make`, against an old enough glibc.
ARCH       ?= $(shell uname -m)
STATIC_SDK ?= $(firstword $(wildcard $(HOME)/.swiftpm/swift-sdks/*static-linux*/*/swift-linux-musl))
static_root = $(firstword $(wildcard $(STATIC_SDK)/musl-*.sdk/$(1)))

.PHONY: all run check install clean static

all: build/asciireef

build/asciireef: main.swift $(COMMON)
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefTerminal main.swift $(COMMON) $(LINK) -o $@

static: build/asciireef-$(ARCH)-static

build/asciireef-%-static: main.swift $(COMMON)
	@test -n "$(call static_root,$*)" || { echo "no Static Linux SDK for $* (swift sdk install …)"; exit 1; }
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefTerminal -target $*-swift-linux-musl \
		-sdk $(call static_root,$*) -resource-dir $(call static_root,$*)/usr/lib/swift_static \
		-Xclang-linker -resource-dir -Xclang-linker $(call static_root,$*)/usr/lib/swift/clang \
		-static-executable main.swift $(COMMON) -o $@

run: build/asciireef
	build/asciireef

check: build/asciireef
	$(MAKE) -C ../common check
	sh ../common/Check/golden/flags.sh build/asciireef ../common/Check/golden/flags-terminal
	@set -e; for s in reef aquarium forest surface; do \
		out=$$(build/asciireef --dump --scene $$s --cols 100 --rows 30 --no-hud); \
		echo "$$out" | sed -n 1p; \
	done

install: build/asciireef
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 755 build/asciireef $(DESTDIR)$(PREFIX)/bin/asciireef

clean:
	rm -rf build
