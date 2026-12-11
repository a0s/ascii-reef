# ASCII Reef in a browser

The project's site, https://ascii-reef.github.io/. What moves on it is not
a recording: it is the screen saver's own engine and kit, compiled from
`../common` as they are to WebAssembly, drawing the reef, the aquarium, the
kelp forest and the surface on the page.

```sh
cd web
make
make serve      # http://localhost:8731
```

`make` puts the whole site in `build/site`: `reef.wasm`, the page from `site/`
and the ambient loop from `../macos/Resources`. It is plain files and can be
served from any folder.

`reef.wasm` needs a Swift toolchain from https://www.swift.org/install/ and its
Swift SDK for WebAssembly of the same version, installed with
`swift sdk install` (built with 6.4.3). Xcode's toolchain cannot use that SDK:
on a Mac, build it in a `swift:<version>` container. `make pages` builds only
the page around it, which needs nothing, and without `reef.wasm` the page shows
a still picture in its place.

## What is in it

| File | What is in it |
| --- | --- |
| `main.swift` | The engine behind a few C calls: open a scene for a canvas of some size, step it, where its three layers are, set an option. |
| `Foundation.swift` | A stand-in for Foundation, compiled as a module of that name. The real one adds 55 MB; the scenes use its arithmetic, a formatted string and a capitalized word. |
| `site/reef.js` | Loads `reef.wasm`, gives it the little of WASI the Swift runtime asks for, and draws a scene on a canvas with WebGL 2. |
| `site/site.js`, `site/site.css`, `site/index.html` | The page. |

## How it works

- The grid comes from `Layout` in common/Kit, for the canvas's size in pixels,
  as on the Mac.
- Each frame does what the screen saver does: `advance` by the time since the
  last frame, then `render`, with the scene's options applied by
  `SceneOptions.apply`. The page asks for 30 frames a second and only for the
  canvases that can be seen.
- The shader in `site/reef.js` is the Linux desktop's OpenGL ES shader without
  the status line: the water, the backdrop and the glow behind, the glyph on
  top, as `Compose` in common/Kit says. The glyph atlas is drawn with the
  browser's monospaced font: SF Mono on a Mac, JetBrains Mono elsewhere.
- The options on the page are set by their keys in `SceneOptions.fields`, the
  ones the settings file has.
- `common/Kit/SettingsFile.swift` and `Raster.swift` are left out: a page keeps
  no settings file and has a shader.
- Without WebGL 2 or WebAssembly, and when anything fails, the page shows a
  still picture and the README's clips instead. With "reduce motion" on,
  nothing moves until Play is pressed.

When the engine comes to use something else of Foundation, the build stops
with "cannot find": it goes into `Foundation.swift`, or stays out of `common/`.

## Publishing

The site is served by GitHub Pages from a repository of its own,
[ascii-reef/ascii-reef.github.io](https://github.com/ascii-reef/ascii-reef.github.io),
which holds what `make` puts in `build/site` and nothing else. Nothing is
edited there: a change is made here, built, and copied over.

## Credits

The fonts in `site/fonts` are Instrument Serif and JetBrains Mono, both under
the SIL Open Font License.
