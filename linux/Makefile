# ASCII Reef on a Linux desktop.
#
#   make            build/ascii-reef, the screen saver in a window or on every display,
#                   and build/ascii-reef-settings, its settings window
#   make check      the shared check, then every scene drawn, captured and timed
#   make ui-check   the programs used as a person uses them, in a Wayland session with no screen
#                   (needs sway, grim, wtype, jq, python3-pyatspi)
#   make install    both, for this user, under $(PREFIX) (~/.local): the settings window in the menu
#   make install-gnome   also starts the saver when a GNOME session is idle (a user service)
#   make dist       build/ascii-reef-linux-ARCH.tar.gz and its .sha256, what install.sh installs
#   make uninstall
#   make clean
#
# Needs a Swift toolchain from swift.org (built and tested with 6.4.3), pkg-config, and the
# development files of SDL2, Cairo, OpenGL ES 3 and GTK 4 (Ubuntu and Debian: libsdl2-dev
# libcairo2-dev libgles-dev libgtk-4-dev; Arch: sdl2 cairo libglvnd gtk4). With libmpv's
# (libmpv-dev, mpv) the ambient music plays as well.

SWIFTC     ?= swiftc
PKG_CONFIG ?= pkg-config
OPT        := -O -wmo -enforce-exclusivity=unchecked
COMMON     := $(wildcard ../common/Engine/*.swift ../common/Kit/*.swift ../common/Creatures/*.swift)
PACKAGES   := sdl2 cairo glesv2
ifneq ($(shell $(PKG_CONFIG) --exists mpv && echo yes),)
PACKAGES   += mpv
AUDIO      := -DREEF_MPV
endif
GTK_CFLAGS := $(foreach f,$(shell $(PKG_CONFIG) --cflags gtk4),-Xcc $(f))
# the settings window plays the ambient loop too, where libmpv is
ifneq ($(AUDIO),)
GTK_CFLAGS += -I CMpv
endif
GTK_LIBS   := $(shell $(PKG_CONFIG) --libs gtk4)

PREFIX     ?= $(HOME)/.local
HERE       := $(PREFIX)/share/ascii-reef
UNITS      := $(HOME)/.config/systemd/user

.PHONY: all check ui-check install install-gnome dist uninstall clean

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

build/ascii-reef-settings: $(wildcard settings/*.swift) $(COMMON) CGtk/module.modulemap CGtk/shim.h CMpv/module.modulemap
	@mkdir -p build
	$(SWIFTC) $(OPT) -swift-version 5 -module-name AsciiReefSettings -I CGtk $(GTK_CFLAGS) \
		$(wildcard settings/*.swift) $(COMMON) $(GTK_LIBS) -static-stdlib -o $@

build/input-test: input-test.c Viewer.c Viewer.h
	@mkdir -p build
	$(CC) $(CPPFLAGS) $(CFLAGS) -O2 -std=c11 -Wall -Wextra $(shell $(PKG_CONFIG) --cflags sdl2 cairo glesv2) $< \
		$(shell $(PKG_CONFIG) --libs sdl2 cairo glesv2) -lm -o $@

check: build/ascii-reef build/input-test
	$(MAKE) -C ../common check
	sh ../common/Check/golden/flags.sh build/ascii-reef ../common/Check/golden/flags-linux
	build/input-test
	sh check.sh build/ascii-reef

ui-check: all
	bash test/ui-check.sh

install: all
	@case "$(PREFIX)" in /*) ;; *) echo "PREFIX must be an absolute path"; exit 1;; esac
	@case "$(PREFIX)" in *[!A-Za-z0-9/._-]*) echo "PREFIX may hold letters, digits and / . _ - only"; exit 1;; esac
	install -d "$(HERE)" "$(PREFIX)/bin" "$(PREFIX)/share/applications"
	install -m 755 build/ascii-reef build/ascii-reef-settings gnome/ascii-reef-idle "$(HERE)/"
	install -m 644 build/ambient.m4a "$(HERE)/"
	ln -sf "$(HERE)/ascii-reef" "$(HERE)/ascii-reef-settings" "$(PREFIX)/bin/"
	sed 's|^Exec=.*|Exec=$(HERE)/ascii-reef-settings|' gnome/ascii-reef-settings.desktop \
		> "$(PREFIX)/share/applications/ascii-reef-settings.desktop"

install-gnome: install
	install -d "$(UNITS)"
	sed 's|^ExecStart=.*|ExecStart=$(HERE)/ascii-reef-idle|' gnome/ascii-reef-idle.service > "$(UNITS)/ascii-reef-idle.service"
	systemctl --user daemon-reload
	systemctl --user enable --now ascii-reef-idle.service
	systemctl --user restart ascii-reef-idle.service

DIST := ascii-reef-linux-$(shell uname -m).tar.gz
dist: all
	rm -rf build/dist && mkdir -p build/dist/ascii-reef
	cp build/ascii-reef build/ascii-reef-settings build/ambient.m4a gnome/ascii-reef-idle gnome/ascii-reef-idle.service \
		gnome/ascii-reef-settings.desktop build/dist/ascii-reef/
	strip build/dist/ascii-reef/ascii-reef build/dist/ascii-reef/ascii-reef-settings
	tar czf build/$(DIST) --owner=0 --group=0 -C build/dist ascii-reef
	cd build && sha256sum $(DIST) > $(DIST).sha256

uninstall:
	-systemctl --user disable --now ascii-reef-idle.service 2>/dev/null
	rm -f "$(UNITS)/ascii-reef-idle.service" "$(PREFIX)/share/applications/ascii-reef-settings.desktop"
	rm -f "$(PREFIX)/bin/ascii-reef" "$(PREFIX)/bin/ascii-reef-settings"
	rm -rf "$(HERE)"

clean:
	rm -rf build
