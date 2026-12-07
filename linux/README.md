# ASCII Reef on a Linux desktop

So far: the settings window. The window that shows the scenes as a screen
saver comes next (see #5).

```sh
cd linux
make
build/ascii-reef-settings
```

It needs a Swift toolchain from https://www.swift.org/install/ (built and tested
with 6.4.3) and GTK 4's development files (`libgtk-4-dev` on Ubuntu and Debian,
`gtk4` on Arch).

## The settings window

The options of the macOS "Options…" window, with the scene they belong to
running beside them, drawn on the processor by `Raster` from common/Kit.

It reads and writes `~/.config/ascii-reef/settings.toml` (or under
`$XDG_CONFIG_HOME`; `--settings FILE` for another), the file the terminal
version reads too: a comment above every setting says what it does and what it
can be, so it can be edited by hand as well. Lines the window cannot make out
are left at their defaults and listed at the top of it. Every change is written
at once, and when the window closes the whole file is written anew, comments
and all, so a broken file comes out whole.
