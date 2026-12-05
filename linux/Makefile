BUILD := ../build/linux
LOCAL_SWIFTC := $(BUILD)/toolchain/usr/bin/swiftc
SWIFTC ?= $(if $(wildcard $(LOCAL_SWIFTC)),$(LOCAL_SWIFTC),swiftc)
PKG_CONFIG ?= pkg-config
PACKAGES := sdl2 cairo glesv2
ifneq ($(shell $(PKG_CONFIG) --exists mpv && echo yes),)
PACKAGES += mpv
AUDIO := -DREEF_MPV
endif
SWIFT_LINK ?= -static-stdlib
SWIFTFLAGS := -O -whole-module-optimization -swift-version 5
ENGINE := Core CellBuffer Seabed Fish Crab Anemone Habitat Reef Weed Clam Aquarium Scene
SOURCES := $(addprefix ../Sources/AsciiReef/,$(addsuffix .swift,$(ENGINE)))
BIN := $(BUILD)/ascii-reef

.PHONY: all check
all: $(BIN) $(BUILD)/ambient.m4a

$(BUILD)/ambient.m4a: ../Resources/ambient.m4a | $(BUILD)
	cp $< $@

$(BUILD):
	mkdir -p $@

$(BUILD)/simd.o $(BUILD)/simd.swiftmodule &: SIMD.swift | $(BUILD)
	$(SWIFTC) $(SWIFTFLAGS) -parse-as-library -module-name simd -emit-module -emit-module-path $(BUILD)/simd.swiftmodule -emit-object $< -o $(BUILD)/simd.o

$(BUILD)/Viewer.o: Viewer.c Viewer.h | $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) -O2 -std=c11 -Wall -Wextra $(AUDIO) $(shell $(PKG_CONFIG) --cflags $(PACKAGES)) -c $< -o $@

$(BIN): main.swift $(SOURCES) $(BUILD)/simd.o $(BUILD)/Viewer.o $(BUILD)/simd.swiftmodule Viewer.h
	$(SWIFTC) $(SWIFTFLAGS) $(SWIFT_LINK) -parse-as-library -I $(BUILD) -import-objc-header Viewer.h main.swift $(SOURCES) $(BUILD)/simd.o $(BUILD)/Viewer.o $(shell $(PKG_CONFIG) --libs $(PACKAGES)) -o $@

$(BUILD)/input-test: input-test.c Viewer.c Viewer.h | $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) -O2 -std=c11 -Wall -Wextra $(shell $(PKG_CONFIG) --cflags sdl2 cairo glesv2) $< $(shell $(PKG_CONFIG) --libs sdl2 cairo glesv2) -lm -o $@

check: $(BIN) $(BUILD)/input-test
	$(BUILD)/input-test
	sh check.sh $(BIN)
