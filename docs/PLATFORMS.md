# Platforms: what goes where, and what to touch when something is added

ASCII Reef runs on more than one platform. The scenes are written once; each
platform only puts them on its screen. This page says which layer owns what,
and for each kind of change, every place it has to reach, so a new creature or
scene works everywhere in the release that brings it.

## The layers

| Folder | What it is | May use |
| --- | --- | --- |
| `common/Engine` | The scenes: creatures, scenery, physics, the rasterizer that turns them into cells. | Swift and Foundation only. `simd` only behind `#if canImport(simd)`. |
| `common/Kit` | What every front-end needs around the scenes: the options and their defaults (`Options.swift`), the settings file (`SettingsFile.swift`), how a picture is cut into cells (`Layout.swift`), how a frame is composed (`Compose.swift`), a frame drawn on the processor (`Raster.swift`), the `simd` stand-in. | The same as the engine. |
| `macos/` | The screen saver bundle, its Metal renderer, the options window, the tools. | Anything Apple. |
| `terminal/` | The scenes in a terminal with 24-bit colour: Linux, a Raspberry Pi, a Mac. | Foundation and libc. |
| `linux/` | The Linux desktop: the settings window (GTK 4) and, to come, the full-screen saver. | GTK 4, Cairo, OpenGL. |
| `web/` | The site: the scenes compiled to WebAssembly and drawn on the page. | The Swift standard library and WASI's C library; in the page, WebGL 2. |

Front-ends never hold what a scene does or what an option means. If two
front-ends would have to write the same thing, it belongs in `common/`.

## When something is added

### A creature, or a new part of one, in a scene that exists

1. `common/Engine`: its file, and its place in `Scene.swift` (made, advanced, drawn).
2. If it has options: fields in `SceneOptions` (`common/Kit/Options.swift`), each
   with an entry in `SceneOptions.fields` (its key, a sentence saying what it
   does, its range) and a line in `apply(to:)`. The macOS property list and the
   Linux settings file pick it up from that table; nothing else needs writing
   for storage. Every creature knob has a spread under it and every creature
   a count.
3. The options windows, by hand, in the same order on both: `macos/Sources/Stage.swift`
   and `linux/settings/Controls.swift`.
4. `terminal/main.swift`: a key or a flag, if it is something to switch on and off.
5. The site, if it is worth showing there: a control in `web/site/index.html`
   with the option's key, and a sentence about it.
6. The table of files in [DEVELOPMENT.md](DEVELOPMENT.md) and the README's
   description of the options; `CHANGELOG.md`.

### A new scene

1. `common/Engine`: a `SceneKind` case and its habitat (as `Reef.swift`,
   `Aquarium.swift`, `Forest.swift`), its scenery in `Scenery` with `scene` and `title`.
2. `common/Kit/Scenes.swift`: the scene in `SceneKind.shown`, with its title,
   tab, property list prefix, whether it has a floor, and who is there by
   default; and a case in `SceneChoice` (`common/Kit/Options.swift`). The menus
   and tabs of both options windows, the choice of a random scene, the
   settings file and the macOS property list are built from that list.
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
  (CodeQL's runner has Swift 6.3) give up on them ("unable to type-check this
  expression in reasonable time"). Sum the parts in the same order, so the
  picture stays the same to the pixel.
- Floating-point results may differ between Linux's C library and macOS's, so
  frames are compared within a platform, not across.

## Before a pull request

- Everywhere: `make -C common check` (the Mac's `make check` runs it too): the
  scenes, their options and the settings file agree, and every scene draws.
- macOS: `make check`, and a frame from `make frame` against one from `main`
  when nothing was meant to change the picture.
- Linux, on a Linux machine with Swift: `make -C terminal check`, `make -C linux`,
  and the settings window opened once. For a Raspberry Pi 4 the aarch64 build
  is run under `qemu-aarch64 -cpu cortex-a72`.
- The site, where Swift's SDK for WebAssembly is installed: `make -C web`, and
  the page opened once. It is the build that says when `common/` has come to
  use something of Foundation that `web/Foundation.swift` does not have.
- CodeQL runs on every pull request to `main` and has to pass before it merges.
