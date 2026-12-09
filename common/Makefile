# The checks every platform runs on the code they share: `make -C common check`.
# `make -C common frames` prints a hash of every scene's frames, to compare before and after a change.
# `build/check cells DIR` and `build/check celldiff A B` say, cell by cell, what a change did to the picture.
ifeq ($(shell uname -s),Darwin)
SWIFTC ?= xcrun swiftc
else
SWIFTC ?= swiftc
endif
COMMON := $(wildcard Engine/*.swift Kit/*.swift Creatures/*.swift)
CHECK  := $(wildcard Check/*.swift)

.PHONY: check frames clean

check: build/check
	build/check

build/check: $(CHECK) $(COMMON)
	@mkdir -p build
	$(SWIFTC) -O -swift-version 5 -module-name ReefCheck $(COMMON) $(CHECK) -o $@

frames: build/check
	build/check frames

clean:
	rm -rf build
