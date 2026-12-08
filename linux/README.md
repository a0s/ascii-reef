# ASCII Reef on a Linux desktop

Two programs: `ascii-reef`, the screen saver, which draws the scenes from
`common/` with SDL2, Cairo and OpenGL ES in a window, full screen, or on every
display; and `ascii-reef-settings`, its settings window in GTK 4.

```sh
cd linux
make
build/ascii-reef                      # a window
build/ascii-reef --screensaver        # every display, until Enter, Escape or SIGTERM
build/ascii-reef-settings             # the settings window
```

It needs a Swift toolchain from https://www.swift.org/install/ (built and tested
with 6.4.3), `pkg-config`, and the development files of SDL2, Cairo, OpenGL ES 3
and GTK 4: `libsdl2-dev libcairo2-dev libgles-dev libgtk-4-dev` on Ubuntu and
Debian, `sdl2 cairo libglvnd gtk4` on Arch. With libmpv's (`libmpv-dev`, `mpv`)
at build time the ambient music plays as well; `make` puts `ambient.m4a` next
to the program, where it looks for it. Set `SWIFTC=/path/to/swiftc` to choose a
toolchain. The Swift runtime and Foundation are linked in; the graphics and
sound libraries are the system's.

## Settings

Both programs, and the terminal version, read
`~/.config/ascii-reef/settings.toml` (or under `$XDG_CONFIG_HOME`; `--settings
FILE` for another): a comment above every setting says what it does and what it
can be, so it can be edited by hand as well. What the command line gives goes
over the file; `ascii-reef --help` lists the options.

The settings window shows the options of the macOS "Options…" window, with the
scene they belong to running beside them, drawn on the processor by `Raster`
from common/Kit. Lines it cannot make out are left at their defaults and listed
at the top of it. Every change is written at once, and when the window closes
the whole file is written anew, comments and all, so a broken file comes out
whole. While it is open it plays the ambient music, so the volume can be set by
ear (`--mute` keeps it quiet), and "Show it now" starts the screen saver itself.

## Installing it

```sh
make install          # for this user, under ~/.local: the settings window in the menu as "ASCII Reef"
make install-gnome    # also starts the reef when a GNOME session is idle
make uninstall
```

GNOME has no place for a screen saver of someone else's. `install-gnome` adds a
user service, `ascii-reef-idle`, which asks GNOME how long the session has been
idle and, after the time set as "Start after" in the settings window (two
minutes unless set, Never to keep it from starting; `ascii-reef-idle SECONDS`
for another), starts the reef on every display; any key, a click or the mouse ends it. It
waits while the screen is locked or something keeps it awake, a video playing
for one. GNOME still blanks and locks the screen on its own timer (Settings ›
Power and Privacy › Screen Lock): set that later than the reef to see it longer.
The settings window says when GNOME blanks the screen, and warns when that comes
before the reef. When the screen goes dark or locks, the reef ends, music and all.

## As a screen saver

```sh
build/ascii-reef --screensaver
```

The process runs in the foreground and does not inhibit the compositor's idle
detection. Enter, Escape or `SIGTERM` closes all windows; with
`--dismiss-on-mouse` the mouse does too. With the scene set to random, each
display chooses one of its own. `--fullscreen` makes a single full-screen
window, which Escape or Q closes. Adding or removing displays updates the
windows; outputs with unique names keep their scenes. The
[Omarchy integration](omarchy/README.md) starts it when the desktop is idle.

## Tests and captures

```sh
make check

# a frame without a graphical session
SDL_VIDEODRIVER=offscreen build/ascii-reef --scene aquarium --size 1920x1080 \
  --seed 7 --fixed-start --time 5 --no-hud --snapshot build/aquarium.png

# the scene as text, without SDL or OpenGL
build/ascii-reef --scene forest --size 1920x1080 --seed 7 --fixed-start --time 5 --no-hud --text
```

`make check` runs the check every platform shares, compares repeatable
captures of every scene, makes sure each changes over time, shows 30 frames of
each and sends `SIGTERM` to a running screen saver. It uses SDL's offscreen EGL
driver; `SDL_VIDEODRIVER=wayland make check` runs it against a compositor.

## How it is drawn

An OpenGL ES shader composes the cells the way `Compose` in common/Kit says
and the Metal shader on macOS does: the water, the backdrop and the glow behind,
the glyph on top. The grid and where it starts come from `Layout`. Cairo draws
the glyph atlas in the desktop's monospaced font, so the characters look a
little different from the Mac's.

## Credits

ASCII Reef and its simulation are by the original project author and
contributors. The SDL and OpenGL ES port and the Omarchy integration were
developed by Cris Dias with OpenAI GPT-6.2 Astra in Codex, with GPT-6.2 Sol
assisting with the Omarchy integration and review.
