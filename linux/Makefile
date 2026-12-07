# ASCII Reef on a Linux desktop.
#
#   make            build/ascii-reef, the screen saver in a window or on every display,
#                   and build/ascii-reef-settings, its settings window
#   make check      the shared check, then every scene drawn, captured and timed
#   make clean
#
# Needs a Swift toolchain from swift.org (built and tested with 6.4.3), pkg-config, and the
# development files of SDL2, Cairo, OpenGL ES 3 and GTK 4 (Ubuntu and Debian: libsdl2-dev
# libcairo2-dev libgles-dev libgtk-4-dev; Arch: sdl2 cairo libglvnd gtk4). With libmpv's
# (libmpv-dev, mpv) the ambient music plays as well.

SWIFTC     ?= swiftc
PKG_CONFIG ?= pkg-config
OPT        := -O -wmo -enforce-exclusivity=unchecked
COMMON     := $(wildcard ../common/Engine/*.swift ../common/Kit/*.swift)
PACKAGES   := sdl2 cairo glesv2
ifneq ($(shell $(PKG_CONFIG) --exists mpv && echo yes),)
PACKAGES   += mpv
AUDIO      := -DREEF_MPV
endif
GTK_CFLAGS := $(foreach f,$(shell $(PKG_CONFIG) --cflags gtk4),-Xcc $(f))
GTK_LIBS   := $(shell $(PKG_CONFIG) --libs gtk4)

.PHONY: all check clean

all: build/ascii-reef build/ambient.m4a build/ascii-reef-settings

build/ambient.m4a: ../macos/Resources/ambient.m4a
	@mkdir -p build
	cp $< $@

build/Viewer.o: Viewer.c Viewer.h
	@mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) -O2 -std=c11 -Wall -Wextra $(AUDIO) $(shell $(PKG_CONFIG) --cflags $(PACKAGES)) -c $< -o $@

build/ascii-reef: main.swift $(COMMON) build/Viewer.o Viewer.h
	$(SWIFTC) $(OPT) -swift-version 5 -parse-as-library -import-objc-header Viewer.h main.swift $(COMMON) \
		build/Viewer.o $(shell $(PKG_CONFIG) --libs $(PACKAGES)) -static-stdlib -o $@

build/ascii-reef-settings: $(wildcard settings/*.swift) $(COMMON) CGtk/module.modulemap CGtk/shim.h
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefSettings -I CGtk $(GTK_CFLAGS) \
		$(wildcard settings/*.swift) $(COMMON) $(GTK_LIBS) -static-stdlib -o $@

build/input-test: input-test.c Viewer.c Viewer.h
	@mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) -O2 -std=c11 -Wall -Wextra $(shell $(PKG_CONFIG) --cflags sdl2 cairo glesv2) $< \
		$(shell $(PKG_CONFIG) --libs sdl2 cairo glesv2) -lm -o $@

check: build/ascii-reef build/input-test
	$(MAKE) -C ../common check
	build/input-test
	sh check.sh build/ascii-reef

clean:
	rm -rf build
