# The checks every platform runs on the code they share: `make -C common check`.
ifeq ($(shell uname -s),Darwin)
SWIFTC ?= xcrun swiftc
else
SWIFTC ?= swiftc
endif
COMMON := $(wildcard Engine/*.swift Kit/*.swift)

.PHONY: check clean

check: build/check
	build/check

build/check: Check/main.swift $(COMMON)
	@mkdir -p build
	$(SWIFTC) -O -swift-version 5 -module-name ReefCheck $(COMMON) Check/main.swift -o $@

clean:
	rm -rf build
