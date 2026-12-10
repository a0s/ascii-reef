# The checks every platform runs on the code they share: `make -C common check`.
# `make -C common frames` prints a hash of every scene's frames, to compare before and after a change.
# `build/check cells DIR` and `build/check celldiff A B` say, cell by cell, what a change did to the picture.
# `build/check metrics SEEDS MINUTES` measures what the animals do; `build/check metrics-diff A B` compares two of those.
ifeq ($(shell uname -s),Darwin)
SWIFTC ?= xcrun swiftc
else
SWIFTC ?= swiftc
endif
COMMON := $(wildcard Engine/*.swift Kit/*.swift Creatures/*.swift)
CHECK  := $(wildcard Check/*.swift)

# An animal is drawn with its pen alone and knows the others by their bodies: no file in Creatures/ may name the
# picture, the scene, the place or its seabed, the troupes, a way round the language's rules, the checks' own list of
# species, or the seam the first three species once had.
FORBIDDEN := CellBuffer ReefScene Mirror( Unmanaged unsafeBitCast withUnsafe .plot( .stroke( Creatures.with \
	Veteran Commons Habitat Seabed SwimBounds CrabGround Troupe .mover
SPECIES := $(filter-out Creatures/All.swift,$(wildcard Creatures/*.swift))

.PHONY: check lint frames clean

check: lint build/check
	build/check

lint:
	@if grep -nF $(foreach w,$(FORBIDDEN),-e '$(w)') Creatures/*.swift; then \
		echo "lint: the lines above name what an animal may not reach: $(FORBIDDEN)"; exit 1; fi
	@if grep -nE '^[[:space:]]*([a-z]+[[:space:]]+)*(static|class)[[:space:]]+var[[:space:]]|^([a-z]+[[:space:]]+)*var[[:space:]]' \
		$(SPECIES); then \
		echo "lint: the lines above keep what all animals of a kind share, or every animal: each has its own"; exit 1; fi
	@for f in $(SPECIES); do for o in $(SPECIES); do n=$$(basename $$o .swift); [ $$o = $$f ] && continue; \
		if grep -nw "$$n" $$f; then echo "lint: $$f names another species, $$n: it knows others by their bodies"; exit 1; fi; \
	done; done

build/check: $(CHECK) $(COMMON)
	@mkdir -p build
	$(SWIFTC) -O -swift-version 5 -module-name ReefCheck $(COMMON) $(CHECK) -o $@

frames: build/check
	build/check frames

clean:
	rm -rf build
