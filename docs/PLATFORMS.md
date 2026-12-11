# Platforms: what goes where, and what to touch when something is added

ASCII Reef runs on more than one platform. The scenes are written once; each
platform only puts them on its screen. This page says which layer owns what,
and for each kind of change, every place it has to reach, so a new creature or
scene works everywhere in the release that brings it.

## The layers

| Folder | What it is | May use |
| --- | --- | --- |
| `common/Engine` | The scenes: the places, the scenery, the physics, the rasterizer that turns them into cells, and the interface the animals are written against. | Swift and Foundation only. `simd` only behind `#if canImport(simd)`. |
| `common/Creatures` | The animals, one file each, and the list of them. | The same as the engine, and of the engine only what `Creature.swift` gives. |
| `common/Kit` | What every front-end needs around the scenes: the options and their defaults (`Options.swift`), the settings file (`SettingsFile.swift`), how a picture is cut into cells (`Layout.swift`), how a frame is composed (`Compose.swift`), a frame drawn on the processor (`Raster.swift`), the `simd` stand-in. | The same as the engine. |
| `macos/` | The screen saver bundle, its Metal renderer, the options window, the tools. | Anything Apple. |
| `terminal/` | The scenes in a terminal with 24-bit colour: Linux, a Raspberry Pi, a Mac. | Foundation and libc. |
| `linux/` | The Linux desktop: the settings window (GTK 4) and, to come, the full-screen saver. | GTK 4, Cairo, OpenGL. |
| `web/` | The site: the scenes compiled to WebAssembly and drawn on the page. | The Swift standard library and WASI's C library; in the page, WebGL 2. |

Front-ends never hold what a scene does or what an option means. If two
front-ends would have to write the same thing, it belongs in `common/`.

## When something is added

### A creature, or a new part of one, in a scene that exists

A new animal is one file in `common/Creatures` and a line in `All.swift`, written against `Creature.swift`, `Pen.swift`
and `Room.swift` alone, as the fish, the crab and the jellyfish are: [CREATURES.md](CREATURES.md) says what it may use
and what it is held to. What its species says about itself makes everything else: the settings file and the macOS
property list, the options windows on both platforms (`Panel`), `--set` and `--<key> N` on every command line
(`SceneFlags`), `reefctl`, the site's options (`reef_species`), `make creature` and `make shots`. No other file is
touched. A new knob of an animal that is already there is a `Species.Knob` in its file, and its `set(_:to:)`.

For our own animals the README's description of the options, the site's three translated groups in
`web/site/index.html` and its `pl/` and `zh/` copies, and `CHANGELOG.md` are written by hand.

### A new scene

1. `common/Engine`: a `SceneKind` case and its habitat (as `Reef.swift`,
   `Aquarium.swift`, `Forest.swift`, `Surface.swift`), its scenery in `Scenery` with `scene` and `title`. The
   habitat says what it is in a static `Place`, as a species does in `Species`: its
   title and tab, a sentence about it, its property list prefix, whether it
   has a floor, and its knobs (`Place.Knob`: a key, a title, a sentence, and
   its kind: a number with a range, the usual value, a step and a unit, or a
   choice of words, the first the default, each with its name in a menu),
   which it is given by `set(_:to:)`, a number or a word, whenever one is
   turned, the scene running. `SceneKind.place`
   names it.
2. `common/Kit/Scenes.swift`: the scene in `SceneKind.shown`, and who is there
   by default; and a case in `SceneChoice` (`common/Kit/Options.swift`). The
   menus and tabs of both options windows, the choice of a random scene, the
   settings file and the macOS property list are built from that list and
   from each scene's `Place`; its knobs get a block over the animals' in
   both windows, a slider for a number and a menu for a choice, keys in its section of the settings file and in
   the property list, `--set <scene>.<key>=` on every command line, and a
   group on the site (`reef_places`), with nothing more written for them.
3. What is still written by hand: the `Makefile`'s scene targets and
   `make check`'s runs of the host, `macos/Tools/reefctl`, and on the site the
   list of scenes in `web/main.swift` and `web/site/reef.js` and their buttons
   and scenery in `web/site/`.
4. `make -C common check` says what does not agree with the list: a
   `SceneChoice` without its scene, scenery of a scene that is not shown, a
   scene that draws nothing.

### An option for the saver as a whole

`Preferences` and `Preferences.fields` in `common/Kit/Options.swift`; an
accessor in `macos/Sources/Settings.swift`; a control in both options windows;
whatever each front-end does with it.

### A change to how a frame looks

The Metal shader in `macos/Sources/Renderer.swift`, `Compose.swift` and
`Raster.swift`, the desktop saver's OpenGL shader on Linux and the site's in
`web/site/reef.js` are five writings of one picture: they change together. `build/reef-render --cpu` draws a
frame with `Raster`; next to the same frame from Metal it must stay within 1/255
a channel.

## Rules that keep the engine portable

- No AppKit, CoreGraphics, CoreText, Metal, Dispatch tricks or `os` in `common/`.
- Long arithmetic expressions in parts: compilers older than the one on the Mac
  (Swift 6.3, for one) give up on them ("unable to type-check this
  expression in reasonable time"). Sum the parts in the same order, so the
  picture stays the same to the pixel.
- Floating-point results may differ between Linux's C library and macOS's, so
  frames are compared within a platform, not across.

## Before a pull request

- Everywhere: `make -C common check` (the Mac's `make check` runs it too): the
  scenes, their options and the settings file agree, and every scene draws.
- When nothing was meant to change the picture: `make -C common -s frames` before and after, and the two outputs are the same.
- macOS: `make check`, and a frame from `make frame` against one from `main`
  when nothing was meant to change the picture.
- Linux, on a Linux machine with Swift: `make -C terminal check`, `make -C linux`,
  and the settings window opened once. For a Raspberry Pi 4 the aarch64 build
  is run under `qemu-aarch64 -cpu cortex-a72`.
- The site, where Swift's SDK for WebAssembly is installed: `make -C web`, and
  the page opened once. It is the build that says when `common/` has come to
  use something of Foundation that `web/Foundation.swift` does not have.
- Semgrep (the code) and zizmor (the workflows) run on every pull request to
  `main` and have to pass before it merges.
