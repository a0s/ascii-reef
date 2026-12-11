# The checks every platform runs on the code they share: `make -C common check`.
# `make -C common frames` prints a hash of every scene's frames, to compare before and after a change.
# `build/check cells DIR` and `build/check celldiff A B` say, cell by cell, what a change did to the picture.
# `build/check metrics SEEDS MINUTES [FIRST_SEED [STEP_HZ]]` measures what the animals do (STEP_HZ 120: steps of 1/120 s); `build/check metrics-diff A B` compares two of those.
# `make shots NAME=<key>`, `make mesh NAME=<key>` and `make creature NAME=<key>` show one animal (see below).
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

.PHONY: check lint frames clean shots mesh creature

check: lint build/check
	build/check

# The rules are about the code alone: a word in a comment breaks none, one in a string does.
CODE = awk -f Check/code.awk

lint:
	@bad=; for f in Creatures/*.swift; do hits=$$($(CODE) $$f | grep -nF $(foreach w,$(FORBIDDEN),-e '$(w)')); \
		[ -z "$$hits" ] || { echo "$$hits" | sed "s|^|$$f:|"; bad=1; }; done; \
	if [ -n "$$bad" ]; then echo "lint: the lines above name what an animal may not reach: $(FORBIDDEN)"; exit 1; fi
	@bad=; for f in $(SPECIES); do hits=$$($(CODE) $$f | grep -nE \
		'^[[:space:]]*([a-z]+[[:space:]]+)*(static|class)[[:space:]]+var[[:space:]]|^([a-z]+[[:space:]]+)*var[[:space:]]'); \
		[ -z "$$hits" ] || { echo "$$hits" | sed "s|^|$$f:|"; bad=1; }; done; \
	if [ -n "$$bad" ]; then echo "lint: the lines above keep what all animals of a kind share, or every animal: each has its own"; exit 1; fi
	@for f in $(SPECIES); do for o in $(SPECIES); do n=$$(basename $$o .swift); [ $$o = $$f ] && continue; \
		hits=$$($(CODE) $$f | grep -nw "$$n"); [ -z "$$hits" ] && continue; echo "$$hits" | sed "s|^|$$f:|"; \
		echo "lint: $$f names another species, $$n: it knows others by their bodies"; exit 1; \
	done; done

build/check: $(CHECK) $(COMMON)
	@mkdir -p build
	$(SWIFTC) -O -swift-version 5 -module-name ReefCheck $(COMMON) $(CHECK) -o $@

frames: build/check
	build/check frames

# `make shots NAME=<key>`: pictures of one animal into shots/<key>/ at the top of the repository, one for each scene of
# its home and one close up, at seed 7, 12 s in, at noon. AT=8 (or AT=8,8.5,9: moments of one run), HOUR=6, SEED=3
# and ALONE=1 (nobody else in the scenes of its home) take them otherwise, into files named for it.
# `make creature NAME=<key>`: it alone, in a window on macOS and in the terminal elsewhere
shots: build/check
	@[ -n "$(NAME)" ] || { echo "make shots NAME=<key> [AT=seconds[,seconds...]] [HOUR=0-23.99] [SEED=n] [ALONE=1]"; exit 2; }
	build/check shots $(NAME) ../shots/$(NAME)$(if $(AT), --at $(AT))$(if $(HOUR), --hour $(HOUR))$(if $(SEED), --seed $(SEED))$(if $(ALONE), --alone)

# `make mesh NAME=<key>`: into shots/<key>/mesh/, the triangles, threads and dots it draws, seen from five sides at
# three moments, a pixel to a cell; the close-up in characters from its eye, the animal in the middle at one size
# whatever its size; and a sheet of them all
mesh: build/check
	@[ -n "$(NAME)" ] || { echo "make mesh NAME=<key>"; exit 2; }
	build/check mesh $(NAME) ../shots/$(NAME)/mesh

creature:
	@[ -n "$(NAME)" ] || { echo "make creature NAME=<key>"; exit 2; }
ifeq ($(shell uname -s),Darwin)
	$(MAKE) -C .. creature NAME=$(NAME)
else
	$(MAKE) -C ../terminal build/asciireef
	../terminal/build/asciireef --creature $(NAME)
endif

clean:
	rm -rf build
