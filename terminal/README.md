# ASCII Reef in a terminal

The reef, the aquarium, the kelp forest and the surface in a terminal with 24-bit colour, on
Linux (a Raspberry Pi too) or a Mac. It is the screen saver's own engine and kit,
compiled from `../common` as they are: this folder only takes the place of the
Metal view.

```sh
cd terminal
make
build/asciireef
```

It needs a Swift toolchain: on Linux one from https://www.swift.org/install/
(built and tested with 6.4.3), on a Mac Xcode's. `make install` copies the program to `/usr/local/bin`. It
carries the Swift runtime and Foundation on Linux (`-static-stdlib`, about
58 MB stripped), so it runs where Swift is not installed; `make LINK=` links them
dynamically instead (about 600 kB, needs the toolchain's libraries).
`make check` draws a frame of each scene without a terminal.

Use a terminal with 24-bit colour, such as alacritty, kitty, foot, WezTerm,
Konsole or GNOME Terminal; `--256` makes do with 256 colours. The terminal's
font size is the character size: a smaller font gives a finer grid, as the
screen saver's slider does.

## Keys

| Key | |
| --- | --- |
| Left, Right | the scene before or after: reef, aquarium, kelp forest, surface |
| Up, Down | the same scene, laid out anew |
| Space, `n` | the next scene |
| `r` | start over |
| `h` | the status line |
| `f`, `c`, `j` | the fish, the crab, the jellyfish, on or off |
| `o` | the crab's legs as strokes or outlined |
| `1`–`9` | the first, second, … animal of the list, on or off (any added one too) |
| `q`, Esc | quit |

With `--saver` the arrow keys still change the scene, and any other key, a
click or the mouse moving ends it, for running it as a screen saver from an
idle watcher. A terminal also reports the mouse as moving by itself when its
window opens, changes size or comes out from under another window around a
pointer at rest (alacritty does), so those reports only say where the pointer
is: the ones in the first second and in the half second after a resize, or else
the first one. The mouse counts once it takes the pointer two cells from there.
`--dpad-note FILE` writes the time of each arrow-key press to FILE, so such a
watcher can tell a scene change from someone waking the screen.

## Settings

The options are the screen saver's, kept in
`~/.config/ascii-reef/settings.toml` (or under `$XDG_CONFIG_HOME`): a text file
with a comment above every setting saying what it does and what it can be.
`asciireef --check-settings` says what in it cannot be read; when nothing is
wrong it writes the file out whole, so a missing one gets every setting with
its default. `--settings FILE` reads another file. What the command line says
goes over the file.

## Options

`asciireef --help` lists them: `--scene reef|aquarium|forest|surface|random` (random is
the default, as in the screen saver), `--fps 30|60|0` (0: as fast as the
terminal takes the frames, at most 120), `--no-hud`, `--drift N` (the OLED
drift: the eye flies slowly about N characters either way, 0 off, 0.5 to 10), `--fish`, `--crabs` and
`--jellies` (0 to 9), `--lowest`, `--outlined`,
`--hide anemone,fans,stones,grass,clam,kelp`, `--seed`, and `--aspect` for the
height of a cell over its width when the terminal does not report its pixel
size. `--dump` prints frames as text, or in colour with `--ansi`, without a
terminal; `--bench SECONDS` times the scene and the drawing. Any setting can be
given as the settings file names it, `--set fishCount=3` for every scene or
`--set aquarium.hidden=clam` for one (the surface's own `--set surface.tilt=20`,
`surface.sunside`, `surface.sunahead`, `surface.waves`, `surface.style=crests`, `surface.hue` and
`surface.vivid` too), and any animal by its key, `--crab 2` or
`--no-jelly`; `--print-options` shows what all of that makes of each scene.

## How it works

- The grid is the terminal's size. `density` is what `Layout` in common/Kit
  gives a screen with cells of that shape, min(columns / 110, rows × aspect / 120),
  so a coarse grid draws the scene as a large character size does.
- Each frame does what the screen saver does: `advance` by the time since the
  last frame, then `render`, with the scene's options applied by
  `SceneOptions.apply`.
- Every cell is drawn as `Compose` in common/Kit says, the way the shader
  composes it: the background is the water's gradient and vignette plus the
  cell's backdrop and glow, and the glyph comes on top in its colour. The glow is flat across a cell
  here, where the shader samples it smoothly between cells.
- The terminal's own background, which shows in its padding and in the pixels
  left over around the grid, takes the colour of the scene's edges (OSC 11, put
  back with OSC 111 on leaving), so the scene reaches the edge of the window
  with no frame round it. In alacritty,
  `-o window.padding.x=0 -o window.padding.y=0 -o window.dynamic_padding=true`
  also centres the grid.
- Only cells that changed are sent, in one synchronized update where the
  terminal has it. A cell is sent again only when a channel of its colour moved
  by more than 3 of 255 from what is on screen (`--tolerance`): that cuts the
  output to between a fifth and a third, with no visible change.

## Speed

The scene and the drawing, per frame, for the three scenes:

| | 110 × 30 | 160 × 45 | 213 × 60 |
| --- | --- | --- | --- |
| x86-64 cloud machine | 1.3 to 2.8 ms | 2.1 to 3.3 ms | 3.2 to 3.7 ms |
| Raspberry Pi CM4 (ClockworkPi uConsole) | 6.7 to 11.7 ms | 10.3 to 13.4 ms | 14.6 to 16.1 ms |

At 30 frames a second a CM4 spends about half of one core on it. The CM4
figures are from a fully static build of the same code made with Swift's
Static Linux SDK (below).

## A static build for a Raspberry Pi 4 or CM4

Swift's Static Linux SDK builds a program with no dependencies at all, also for
aarch64. With the SDK of Swift 6.4.3, and others that carry the same mimalloc
build, such a program stops at once with "Illegal instruction" on the ARMv8.0
cores of a Raspberry Pi 4, CM4 or Pi 3: the SDK's musl carries mimalloc built
for ARMv8.1
([swiftlang/swift#93987](https://github.com/swiftlang/swift/issues/93987),
fixed for later SDKs by
[swiftlang/swift-docker#611](https://github.com/swiftlang/swift-docker/pull/611)).
With an affected SDK, build on aarch64 Linux with `make` instead, against a
glibc as old as the Pi's (Ubuntu 22.04's 2.35 does for Raspberry Pi OS
bookworm). Check a build with `qemu-aarch64 -cpu cortex-a72`: qemu's default
CPU has every feature and hides the problem.

## Credits

The reef and everything in it is a0s's ASCII Reef: this folder adds only the
terminal front-end. The terminal version was written
with Claude (Anthropic), as ASCII Reef itself was built with Claude Code.
