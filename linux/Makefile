# ASCII Reef on a Linux desktop.
#
#   make            build/ascii-reef-settings, the settings window
#   make clean
#
# Needs a Swift toolchain from swift.org (built and tested with 6.4.3) and GTK 4's
# development files (Ubuntu and Debian: libgtk-4-dev; Arch: gtk4).

SWIFTC     ?= swiftc
PKG_CONFIG ?= pkg-config
OPT        := -O -wmo -enforce-exclusivity=unchecked
COMMON     := $(wildcard ../common/Engine/*.swift ../common/Kit/*.swift)
GTK_CFLAGS := $(foreach f,$(shell $(PKG_CONFIG) --cflags gtk4),-Xcc $(f))
GTK_LIBS   := $(shell $(PKG_CONFIG) --libs gtk4)

.PHONY: all clean

all: build/ascii-reef-settings

build/ascii-reef-settings: $(wildcard settings/*.swift) $(COMMON) CGtk/module.modulemap CGtk/shim.h
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefSettings -I CGtk $(GTK_CFLAGS) \
		$(wildcard settings/*.swift) $(COMMON) $(GTK_LIBS) -static-stdlib -o $@

clean:
	rm -rf build
