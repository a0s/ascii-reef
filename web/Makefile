# ASCII Reef in a browser: the engine and the kit from ../common compiled to WebAssembly, and the page
# that shows them, which is the project's site.
#
#   make          build/site: the whole site, ready to be served from any folder
#   make wasm     only build/site/reef.wasm
#   make pages    only the page around it
#   make serve    the site on http://localhost:8731
#   make clean
#
# reef.wasm needs a Swift toolchain from swift.org and its Swift SDK for WebAssembly of the same version
# (swift.org, "Swift SDK for WebAssembly", installed with `swift sdk install`; built with 6.4.3).
# Xcode's toolchain cannot use that SDK: on a Mac, build it in a swift:<version> container.

SWIFTC   ?= swiftc
PORT     ?= 8731
OPT      := -O -wmo -enforce-exclusivity=unchecked
# the settings file and the processor's rasterizer have no place on a page
COMMON   := $(filter-out %/SettingsFile.swift %/Raster.swift,$(wildcard ../common/Engine/*.swift ../common/Kit/*.swift ../common/Creatures/*.swift))
WASM_SDK ?= $(firstword $(wildcard $(HOME)/.swiftpm/swift-sdks/*_wasm.artifactbundle/*/wasm32-unknown-wasip1))
RUNTIME  := $(WASM_SDK)/swift.xctoolchain/usr/lib/swift_static
TARGET   := -target wasm32-unknown-wasip1 -sdk $(WASM_SDK)/WASI.sdk -resource-dir $(RUNTIME)
PAGES    := $(shell find site -type f ! -name .DS_Store)

.PHONY: all wasm pages serve clean

all: wasm pages

wasm: build/site/reef.wasm

# Foundation.swift stands in for Foundation, which would add 55 MB.
build/stub/Foundation.o: Foundation.swift
	@test -n "$(WASM_SDK)" || { echo "no Swift SDK for WebAssembly (swift sdk install …)"; exit 1; }
	@mkdir -p build/stub
	$(SWIFTC) -O -wmo -swift-version 5 -parse-as-library -module-name Foundation $(TARGET) \
		-emit-module -emit-module-path build/stub/Foundation.swiftmodule -emit-object -o $@ $<

build/site/reef.wasm: main.swift $(COMMON) build/stub/Foundation.o
	@mkdir -p build/site
	$(SWIFTC) $(OPT) -swift-version 5 -parse-as-library -module-name AsciiReefWeb $(TARGET) -static-stdlib \
		-I build/stub -Xclang-linker -resource-dir -Xclang-linker $(RUNTIME)/clang \
		-Xclang-linker -mexec-model=reactor -Xlinker --strip-debug \
		main.swift $(COMMON) build/stub/Foundation.o -o $@

pages: $(PAGES) ../macos/Resources/ambient.m4a
	@mkdir -p build/site
	@for f in $(PAGES:site/%=%); do mkdir -p "build/site/$$(dirname "$$f")" && cp "site/$$f" "build/site/$$f"; done
	cp ../macos/Resources/ambient.m4a build/site/
	@touch build/site/.nojekyll

serve: pages
	@test -f build/site/reef.wasm || echo "no build/site/reef.wasm yet: the page shows its still picture (make wasm)"
	python3 -m http.server $(PORT) --bind 127.0.0.1 --directory build/site

clean:
	rm -rf build
