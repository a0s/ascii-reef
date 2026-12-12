<p align="center">
  <img src="docs/demo.gif" width="820"
       alt="A clownfish drawn in text characters comes out of its anemone and swims up to the screen over a crab on the sand, which raises its claws; a moon jellyfish drifts behind">
</p>

# ASCII Reef

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Linux x86-64](https://img.shields.io/badge/Linux-x86--64-blue)

A screen saver for macOS and Linux with four scenes, all drawn in text
characters. On the reef a clownfish lives in a sea anemone, a crab keeps to the
sand around it and a moon jellyfish drifts overhead.
In the aquarium the crab has a small sea-water tank to itself: sea grass, a
giant clam, a stone to climb on, air bubbling up. In the kelp forest jellyfish
drift in open water between tall, taut stems of kelp. Under the surface you lie
on the sea floor and look up: the sun through the waves, its light
coming down in rays, and manta rays passing overhead.

**[See it running in your browser](https://ascii-reef.github.io/)**: the
same scenes, live, on the project's site.

It comes ready to install, with a slow underwater ambient loop playing along.
On macOS:

For the Linux port and optional Omarchy integration, see [ASCII Reef on Linux](linux/README.md).

```sh
brew install --cask a0s/ascii-reef/ascii-reef
```

On a Linux desktop (x86-64: Ubuntu 24.04, Debian 13, Fedora, Arch and the like):

```sh
curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh
```

In a terminal with 24-bit colour, a Raspberry Pi too, it is built from source.

[Install](#install) has the rest for both, and [Where it runs](#where-it-runs)
says what there is on each today.

There is no video inside. The fish, the crab and the anemone are simulated on
every frame and drawn into a grid of character cells, which Metal puts on
screen on the Mac, OpenGL on Linux and a terminal as coloured text, so the fish never
swims the same way twice. Sometimes it comes right up to the glass, looks at
you for a few seconds and goes back. The crab sits and picks at the sand, runs
sideways to another spot, and puts its claws up when the fish comes too close.
With several displays, each one gets its own fish and crab.

It was built with Claude Code. How that went:
[the post on r/ClaudeCode](https://www.reddit.com/r/ClaudeCode/comments/1yc1qs6/built_a_macos_screen_saver_in_ascii_with_claude/).

<p align="center">
  <img src="docs/screenshot.png" width="820" alt="The fish close to the screen, side on, with the crab below it raising its claws and the jellyfish over the anemone behind">
</p>

<p align="center">
  <img src="docs/crab.gif" width="820"
       alt="The crab close up: it picks at the sand, rears up with its claws raised and snapping, and settles again">
</p>

<p align="center">
  <img src="docs/jelly.gif" width="820"
       alt="A moon jellyfish close up: its bell pulls in and springs back, it glides towards the eye and tips over, its tentacles and mouth arms trailing">
</p>

<p align="center">
  <img src="docs/manta.gif" width="820"
       alt="Under the surface: manta rays glide overhead, seen from below, while the waves gather the sunlight into bright patches around the sun">
</p>

On this page: [Where it runs](#where-it-runs) · [Install](#install) ·
[Turn it on](#turn-it-on) · [Options](#options) · [Remove it](#remove-it) ·
[Questions](#questions) · [Working on the code](#working-on-the-code)

## Where it runs

The scenes are written once, in plain Swift and Foundation, and are the same
on every platform. This is what there is around them today:

| | macOS | Linux |
| --- | --- | --- |
| The full-screen screen saver | Yes, on macOS 13 or later. | Yes. On GNOME it starts by itself when the session is idle; elsewhere an idle daemon starts it ([Omarchy](linux/omarchy/README.md)). |
| The scenes in a terminal | Yes. | Yes, on a Raspberry Pi too. `--saver` lets an idle watcher run it as a screen saver. |
| The options | The **Options…** window. | The settings window (GTK 4) and a text file. |
| The music | Yes. | Yes, in the screen saver and the settings window; the terminal version is silent. |
| Ready-made builds | A Homebrew cask and a disk image. | One command installs it on x86-64; other machines build it from source. |

## Install

### macOS

It needs macOS 13 or later and runs on Apple silicon and Intel.

**Homebrew**

```sh
brew install --cask a0s/ascii-reef/ascii-reef
```

A later version comes with `brew upgrade --cask ascii-reef`.

**Disk image.** Download `AsciiReef.dmg` from the
[latest release](https://github.com/a0s/ascii-reef/releases/latest) and open it.
Double-click **AsciiReef** in the window that appears: macOS installs it and
opens the Screen Saver settings with it selected. You can also drag it onto the
**Screen Savers** folder next to it, which installs it for every user on the Mac
and asks for your password.

The saver and the disk image are signed with a Developer ID and notarized by
Apple, so macOS opens them without warnings.

**From source.** You need the Xcode Command Line Tools
(`xcode-select --install`). Full Xcode is not required.

```sh
git clone https://github.com/a0s/ascii-reef.git
cd ascii-reef
make install
```

`make run` opens the saver in a window if you want a look before installing;
`make reef`, `make aquarium`, `make forest` and `make surface` open one scene
by name.

The terminal version builds on a Mac as well, the same way as on Linux.

### Linux

**One command**, for this user, on x86-64 with glibc 2.38 or later (Ubuntu
24.04, Debian 13, Fedora 39, Arch, Omarchy and the like):

```sh
curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh
```

It downloads the latest release, checks it against its checksum and puts the
screen saver, the settings window and the music under `~/.local`. Libraries it
needs and does not find (SDL2, Cairo, OpenGL ES, GTK 4, libmpv) it installs
with apt, pacman or dnf, which asks for your password. On GNOME it also adds a
user service that starts the saver when the session is idle. Run the same
command again for a later version.

**From source**, on other machines or to work on it: a Swift toolchain from
https://www.swift.org/install/ (built and tested with 6.4.3).

```sh
git clone https://github.com/a0s/ascii-reef.git
cd ascii-reef
```

**In a terminal.** The four scenes, in a terminal with 24-bit colour such as
alacritty, kitty, foot, WezTerm, Konsole or GNOME Terminal (`--256` makes do
with 256 colours). It has run on x86-64 Linux and on a Raspberry Pi CM4.

```sh
cd terminal
make
build/asciireef
```

`make install` copies it to `/usr/local/bin`. The program carries the Swift
runtime, so it runs where Swift is not installed.
[terminal/README.md](terminal/README.md) has the keys, the command line and
the build for a Raspberry Pi.

**The screen saver and the settings window** for the desktop. They need the
development files of SDL2, Cairo, OpenGL ES, GTK 4 and, for the music, libmpv:
`libsdl2-dev libcairo2-dev libgles-dev libgtk-4-dev libmpv-dev` on Ubuntu and
Debian, `sdl2 cairo libglvnd gtk4 mpv` on Arch.

```sh
cd linux
make
make install-gnome    # or make install where it is not GNOME
```

See [linux/README.md](linux/README.md).

## Turn it on

### macOS

On macOS 14 and later the screen saver lives inside the wallpaper settings.

1. Open **System Settings → Wallpaper** and click **Screen Saver…** under the
   wallpaper preview.

   <img src="docs/settings-wallpaper.png" width="400"
        alt="Wallpaper settings with the Screen Saver button under the preview">

2. Next to **Use Screen Saver** choose **Custom**.
3. Scroll the list all the way down to **Other**. **ASCII Reef** is usually the
   last one there. Click it, then **Done**.

   <img src="docs/settings-screensaver.png" width="480"
        alt="Screen saver settings: Custom selected and ASCII Reef picked in the Other row">

On macOS 13 it is **System Settings → Screen Saver**, then **Other** at the
bottom of the list.

To see it right away without waiting: `open -a ScreenSaverEngine`.

### Linux

**On GNOME** there is no place for a screen saver in Settings: GNOME itself only
blanks and locks the screen (**Settings → Power → Screen Blank**, **Settings →
Privacy → Screen Lock**). The installer adds a user service instead, which
starts the reef on every display when nobody has touched anything for the time
set as **Start after** in the settings window, two minutes unless set (or
Never); any
key, a click or the mouse ends it. Set Screen Blank later than that, or the
screen goes dark first: the settings window says when GNOME blanks it and warns
when that comes before the reef. When the screen goes dark or locks, the reef
ends, music and all. **Show it now** in the settings window starts it at once.
The settings window is in the menu as **ASCII Reef**.

**Elsewhere** an idle daemon starts `ascii-reef --screensaver`; Enter, Escape or
`SIGTERM` ends it, and `--wake-on-input` makes any key or the mouse end it too.
[linux/omarchy](linux/omarchy/README.md) sets that up on Omarchy.

**In a terminal** `build/asciireef` runs the scenes in the terminal it is started in. Left and
Right change the scene, Up and Down lay the same scene out anew, and `q` or Esc
quits. The font size of the terminal is the size of the characters: a smaller
font gives a finer grid.

As a screen saver: `asciireef --saver` keeps the arrow keys for the scenes and
ends on any other key, a click or a move of the mouse, so an idle watcher can
start it and anything you do puts it away. Nothing here sets such a watcher up
for you.

## Options

The options are the same on macOS and on Linux. Where they are set differs.

**macOS.** The **Options…** button in System Settings opens a window with a
scene running in it and the options beside it. What you change shows in the
scene at once and is saved as you change it. The window can be resized and
zoomed.

**Linux.** The settings window, **ASCII Reef** in the menu or
`ascii-reef-settings`, is that window for the Linux desktop: the same options,
with the scene they belong to running beside them, and the music playing while
it is open. It keeps them in `~/.config/ascii-reef/settings.toml` (or under
`$XDG_CONFIG_HOME`), and the screen saver and the terminal version read that
file when they start. It is a text file with a
comment above every setting that says what it does and what it can be, so it
can be edited by hand as well. `asciireef --check-settings` says what in it
cannot be read, and when nothing is wrong writes it out whole, every setting
with its default. What `asciireef` is given on its command line goes over the
file.

For the saver as a whole:

- **Play ambient music.** On by default. On the Mac it plays while the options
  are open, so the volume can be set by ear; the small preview in System
  Settings stays silent either way. On Linux the settings window plays it the
  same way; the terminal version is silent.
- **Volume.**
- **Show the status line.** That is the `chars 3995   30 fps` readout in the
  top left corner. Off by default.
- **Character size.** For every scene, down to 2 by 4 pixels and up to 200%
  of the default. Smaller characters draw the same scene on a finer grid: at
  50% a 14-inch MacBook gets about 380 by 120 characters instead of 190 by 62,
  and the fish and the anemone come out in finer detail. Larger ones draw it
  coarser. A character is a whole number of pixels wide, so the slider stops
  at each width there is and nowhere between: every stop is another grid, and
  100% is one of them. The range is wide on purpose, to play with: at 2 by 4
  pixels the characters are dots and the picture is all but a plain 3D one.
  Smaller characters cost more CPU, about in step with the number of cells:
  on an M2 the picture keeps up down to about a quarter of the default size
  at 30 frames a second, and down to about a third at 60. In a terminal the
  font size of the terminal does this, and the option is not used.
- **OLED drift.** Against burn-in on OLED screens: the eye flies slowly over
  the scene, sideways and up and down, on a path that does not come round
  again, so that nothing stays on the same pixels. The slider is how far it
  goes either way, in characters, as the middle of the scene sees it (the
  anemone, the middle of the tank, the middle of the kelp): **Off**, then 0.5
  to 10 in steps of 0.1. Nearer things move more, farther ones less, as they
  would. It is the eye that moves, never the picture, so nothing of the scene
  comes into view that is not there: where a place has less room, its eye goes
  less far that way (the reef's eye goes down about half as far as asked at
  the default character size, less where a dune is close in front of it; the
  kelp forest's about three quarters; under the surface it goes all the way).
  The default
  is Off. In the settings file it is `oledDrift`; `--drift N` on the command
  line.
- **Frame rate.** 30 or 60 frames a second, or **Unlimited**: as many as the
  display shows, 120 on a ProMotion screen, with the animals stepping as
  often. At 60 everything moves more smoothly, for twice the work; the
  default is 30. In the settings file Unlimited is `fps = 0`.
- **Screen saver.** The scene the screen saver shows: **Reef**, **Aquarium**,
  **Kelp forest**, **Surface** or **Random**, one of the four picked each time
  the screen saver starts and for each display on its own. The default is Random.
- **Start after.** GNOME only: how long nobody touches anything before the
  screen saver starts, from 1 to 60 minutes, or **Never** to keep it from
  starting by itself. The default is 2. On the Mac System Settings sets this.
  On Omarchy, Omarchy's own idle times do, and the window shows them with a
  link that opens them; elsewhere the desktop's idle daemon does, and the row
  is not shown.

For each scene on its own:

- **Shown here.** The scene in the window, **Reef**, **Aquarium**, **Kelp** or
  **Surface**. The options under it belong to that scene: each scene keeps its
  own.
- **Fish.** Whether the fish lives in the scene. On for the reef, off for the
  other scenes by default: turn it on in the aquarium and a small clownfish
  shares the tank.
- **How many.** One to nine fish. The default is one.
- **Fish's lowest.** How far down the fish swims. At 0.00 it goes all the way
  down: on the reef in among the arms of the anemone and low over the sand, in
  the aquarium down to the grass and the stones. At 1.00 it stays near the top
  of its range. The default is 0.00.
- **Fish size** and **Crab size.** Larger or smaller than the scene makes them,
  from -95% to +200%.
- **Spread.** Under every knob of a creature there is one, set in behind a
  turned arrow: with more than one of them, how far they are from one another
  in what the knob above sets, either way, up to ±50%. The first stays as set,
  and no two things are spread the same way round, so the largest is not also
  the heaviest.
- **Jellyfish.** Whether moon jellyfish drift through the scene, and **how
  many**: one to nine, each in a colour of its own. On for the reef, off for
  the aquarium and under the surface, and three of them in the kelp forest by
  default.
- **Jellyfish size.** As for the fish.
- **Tentacles.** How long the tentacles round the edge of the bell are, from
  -90% to +300%. At 0% they are a moon jellyfish's own: short.
- **Mouth arms.** How large the four frilled arms that hang from the middle of
  a jellyfish are, from -90% to +200%.
- **Weight.** How much heavier than the water a jellyfish is, from -80% to
  +100%. A lighter one hangs in the water between beats and swims gently; a
  heavier one sinks sooner and has to beat harder and more often.
- **Crab.** Whether a crab lives in the scene, and **how many**: one to
  nine. They go round each other and give up a place another has taken. On by
  default on the reef and in the aquarium; the kelp forest has no floor, and
  under the surface the floor is behind the eye, so no crab in either.
- **Manta ray.** Whether manta rays fly through the scene, and **how many**:
  one to five. Three of them pass overhead under the surface by default; in
  the other scenes they are off until you turn them on. **Pace** is how fast
  they fly, **Somersaults** how often a feeding one turns back-loops, and
  **Colour** is black, or the pale shoulders and white belly of most reef
  mantas.
- **Crab's legs.** How the crab's legs are drawn: **Strokes**, as lines that
  run along them, or **Outlined**, with an outline and a filling like its
  claws. The default is Strokes.
- **Camera angle**, **Sun side**, **Sun ahead** and **Waves.** The
  surface's own, in a block over the animals', turned while the scene runs.
  The camera angle is how far from straight up the eye looks, from 0° to 55°:
  at 0° it lies on its back under the surface; the default is 25°. The sun
  has two angles, each from -95° to +95°: how far from straight overhead it
  stands to the right of where the eye looks (below 0° to the left), and how
  far ahead (below 0° behind); the defaults are 44.4° and 15.7°. Past 90° it has
  set: the rays go, the sky dims, and on its way down its light turns
  orange. Waves is how rough the sea is next to the usual, from -100%, all but
  flat, to +200%; the default is -45%. In the settings file they are `tilt`, `sunside`, `sunahead`
  and `waves` under `[surface]`.
- **Drawn as.** How the surface is drawn: **Outlines**, the humps of the
  waves outlined and dotted with the light they gather; **Crests**, only the
  rims that face the sun, so nothing is closed; **Half-tones**, no lines, the
  light in heavier and lighter characters; **White caps**, pale strokes along
  the tops of the waves. The default is Half-tones. In the settings file it is
  `style`: `"outlines"`, `"crests"`, `"halftones"` or `"whitecaps"`.
- **Water hue** and **Colour.** The surface's too. The hue turns the water's
  blues, from -70°, turquoise, to +50°, violet, and leaves the sun its own
  colour; the default is -2°. Colour is how strong the colours of the water
  and the sun are next to the usual, from -100%, all greys as by moonlight,
  to +50%; the default is +40%. In the settings file they are `hue` and `vivid`.
- **Brightness.** How bright the water, its glints and the sun are next to
  the usual, from -80% to +30%; the animals keep theirs. The default is
  -15%. `bright` in the
  settings file.
- **Scenery.** What stands or grows in the scene, each of it shown or left
  out: on the reef the **anemone and its mound** and the **red sea fans**, in
  the aquarium the **stones**, the **sea grass** and the **clam**, in the kelp
  forest the **kelp**. All of it is shown by default. Without the anemone the
  sand runs on in dunes where its mound was. The scene starts over, in the
  same place, when one of these changes.
- **Sizes to 0%** puts the sizes of the scene back, the tentacles, mouth arms
  and weight with them, and every spread; **Start over** begins the scene
  again. On the Mac **Zoom** fills the screen with the window or puts it back.

## Remove it

### macOS

With Homebrew: `brew uninstall --cask ascii-reef`. Add `--zap` to remove the
saved options as well.

Otherwise delete `~/Library/Screen Savers/AsciiReef.saver`, or
`/Library/Screen Savers/AsciiReef.saver` if you dragged it onto the folder in
the disk image. In a checkout `make uninstall` deletes the first of the two.

The options are kept apart from the saver, in
`~/Library/Containers/com.apple.ScreenSaver.Engine.legacyScreenSaver/Data/Library/Application Support/com.a0s.AsciiReef`.
Delete that folder to forget them.

### Linux

Installed with the one command:

```sh
curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh -s -- --uninstall
```

Built from source: `make uninstall` in `linux/`, and if you ran `make install`
in `terminal/`, delete `/usr/local/bin/asciireef`. Either way the settings stay
in `~/.config/ascii-reef`; delete that folder to forget them.

## Questions

**How do I turn the music off?**
On the Mac open **Options…** and untick **Play ambient music**; **Volume** is
right under it. If the music plays although the box is unticked, the copy is
1.0.2 or older: on macOS 26 those lost the setting, and 1.0.3 put that right.
Get the current one with `brew upgrade --cask ascii-reef` or from the
[latest release](https://github.com/a0s/ascii-reef/releases/latest). On Linux
the settings window has the same box, and the music plays while it is open. The
terminal version has no music.

**How much CPU, memory and battery does it take?**
On the Mac, working one frame out takes about 2 ms on an M2, for any of the
four scenes on the grid of a 14-inch MacBook, and the saver draws 30 frames a
second unless you choose 60. For the saver as a whole there is one
measurement, of 1.4.0, before the jellyfish came: an M2 with three displays
showing the reef took about 31% of one core at 30 frames a second and 64% at
60, at the default character size
([the table](https://github.com/a0s/ascii-reef/issues/2#issuecomment-7448358581)).
Two options move that: **Frame rate** at 60 is twice the work, and smaller
characters cost about in step with the number of cells.

In a terminal, a frame of 213 by 60 characters takes 3.2 to 3.7 ms on an
x86-64 cloud machine and 14.6 to 16.1 ms on a Raspberry Pi CM4, which spends
about half of one core on it at 30 frames a second. The table is in
[terminal/README.md](terminal/README.md#speed).

Memory and battery have not been measured, so there is no figure for them
here. On the Mac, since 1.0.5, a saver that has been dismissed does not go on
drawing out of sight: a minute after you are back it stops, and the process
that hosts it quits. In Activity Monitor that process is `legacyScreenSaver`.

**Does it run on my Linux desktop? On Omarchy?**
Yes. On x86-64 with glibc 2.38 or later one command installs it, see
[Install](#linux). On GNOME it starts by itself when the session is idle; on
Omarchy [linux/omarchy](linux/omarchy/README.md) puts it in place of Omarchy's
own screen saver; anywhere else an idle daemon can run `ascii-reef
--screensaver`. On other machines, ARM ones too, it is built from source, and
the terminal version runs wherever there is a terminal with 24-bit colour.

**Is there a Windows version?**
No. There is none here and none is planned for now.

**Can I make a scene of my own?**
Yes. A scene is a habitat in `common/Engine`, as `Reef.swift`,
`Aquarium.swift`, `Forest.swift` and `Surface.swift` are, entered in the list of scenes in
`common/Kit/Scenes.swift`; from there it reaches every platform.
[docs/PLATFORMS.md](docs/PLATFORMS.md) lists every place a new scene, creature
or option has to reach. On a Mac `make stage` shows the scene running with its
options beside it while you work on it, and `build/reef-render` draws a frame
of it to a PNG or as plain text; on Linux `asciireef --dump` prints frames as
text. See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md). A step-by-step guide is
not written yet ([#13](https://github.com/a0s/ascii-reef/issues/13)).

**What is the music, and how was it made?**
It is not a recording, and no samples are in it. A program in this repository,
`macos/Tools/music/main.swift`, works it out: slow pads in D minor over a low
drone, filtered noise for the water, a few glassy notes, bubbles, and a distant
call now and then, all in a large reverb. The loop is 192 seconds long and
periodic, so it repeats without a seam. `make music` renders it again; change
the seed or the chords in the source to get a different piece.

## Animals from others

Anyone can add an animal: give your AI coding agent the line in
[ADD_YOUR_CREATURE.md](ADD_YOUR_CREATURE.md), with your animal at the end, and
it opens a pull request. [docs/CREATURES.md](docs/CREATURES.md) is what an
animal is written against. [docs/CHOOSING_A_MODEL.md](docs/CHOOSING_A_MODEL.md)
shows what four models made of the same prompt. Those that came in so far:

<!-- One line each, newest last:
- **The seahorse** (`seahorse`, the reef and the aquarium): it swims upright and snaps up food. By @login.
-->

- **The manta ray** (`manta`, the surface): it flies on slow wingbeats, hangs almost still where it is cleaned and turns back-loops as it feeds. By @a0s.

## Working on the code

- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): how a frame is made, what is in
  which file, how to build and check each platform, the make targets, the
  tools for looking at a scene, `reefctl` for driving the macOS screen saver
  from a terminal, and how the music is generated.
- [docs/PLATFORMS.md](docs/PLATFORMS.md): which folder owns what, what to touch
  on every platform when a scene or an option is added, and what to run before
  a pull request.
- [docs/CREATURES.md](docs/CREATURES.md): writing an animal, what it may use,
  the rules it is held to, how to look at it, and a worked example.
- [web/README.md](web/README.md): the site, where the scenes run in a browser
  as WebAssembly.
- [CHANGELOG.md](CHANGELOG.md): what each version brought.

The character size option and the terminal version came in as pull requests
from other people.

## Credits

The look follows the ASCII aquarium clips posted by @ascii.lab. The code and the
music here are written from scratch.

## License

[MIT](LICENSE)
