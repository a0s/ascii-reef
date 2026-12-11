# Working on ASCII Reef

How a frame is made, where things are, and the tools for building, looking at
and checking a scene. [PLATFORMS.md](PLATFORMS.md) is the companion to this
page: which layer owns what, and every place a new creature, scene or option
has to reach.

## How it works

Everything is drawn into a small depth-buffered rasterizer whose pixels are text
cells. A 14-inch MacBook gets a grid of about 190 by 62 characters.

Characters are chosen the way you would choose them by hand. A filled surface
takes a glyph from a ramp that goes from light to heavy: `-=+#@&%8BQ$` on the
fish, `.:;io08` on the anemone. Anything thin, such as a fin ray or the outline
of an arm, takes the stroke that runs in its direction: `|`, `/`, `\` or `-`.

The eye of every scene sways slowly, so what is laid on the world a cell at a
time is keyed to the world, not to the screen: the grain of the sand and the
stones, of the grass, the kelp and the clam, and the lanes of the light shafts
are chosen by the cell that the eye of the first frame (`firstEye` of a place)
saw that point of the world in. They stay where they lie as the eye moves, and
the first frame is the same as if they were keyed to the screen. The floor is
drawn in steps of depth, so its grain takes where the cell's ray meets the
ground from the plane through the step (`Camera.depth`); the shafts lie at one
depth far off. On the reef the sand has a grain in every other column of the
first frame; where the sand, seen from elsewhere, stretches and two grains would
come side by side, the second is left out.

Working a frame out takes about 2 ms on an M2 on that grid, for each of the
three scenes; `build/reef-render` says how long it took when it is done. The
saver draws 30 or 60 frames a second. Several displays take turns on one thread
while that keeps up, and each goes to a thread of its own when it does not.

## Where things are

The scenes in `common/Engine` are plain Swift and Foundation, the same on every
platform. The animals are in `common/Creatures`, one file each, and reach the
scene only through the `Creature` interface. `common/Kit` holds what each
front-end needs around them: the options and their defaults, the settings
file, how a picture is cut into cells and how a frame is composed. What is only
the Mac's is in `macos/`; the terminal version is in `terminal/`, the Linux
desktop in `linux/` and the site, with the scenes running in a browser, in
`web/`.

| File | What is in it |
| --- | --- |
| `common/Engine/CellBuffer.swift` | The rasterizer: triangles, threads, dots, strokes, and the pass that finds the rim of each shape. In the picture a dot is kept a small share of its depth nearer than it is, so that it shows on the surface it sits on. |
| `common/Engine/Scene.swift` | Whoever is in the water and the place they are in: it steps them, then keeps every two out of one another (their trunks, the lighter pushed the further) and each in the room and out of the clam, raises the silt the crab stirs up (thick, it hides what is behind it; thinned out, it is a small pale cloud that leaves a body its characters and takes their colour towards the dust), and runs the pass that turns shaded cells into characters. |
| `common/Engine/Habitat.swift` | What a place has to give the scene: its floor, its room, its eye and light, how large animals are there, and the lists of scenes and of scenery. A place says nothing to an animal but through its room. |
| `common/Engine/Light.swift` | Where the light of a place comes from, and the map of what it reaches: whoever is low over the floor is drawn once more as the light sees them, and the floor is darker where something is between it and the light, firmly close under it, faintly and wider a little higher. What stands in a place, and the floor's own rises, shade it too: worked out once, the first time the place is drawn, for a spread of rays over the sun or the lamp and the sky the water lights. |
| `common/Engine/Creature.swift` | What an animal is to the scene: how its species is described to the options, what it is told about the water, the others and the day on each step, and what it has to do. A new animal is written against this file and `Pen.swift` alone, and so are the three that came with the project. |
| `common/Engine/Room.swift` | Where an animal may be, whatever the place is: its depths, its floor and the floor a walker has, the edges of the picture or the glass and the water's surface, `fit` and `stand`, `contain` for what nothing may pass (the sand, the glass, the clam; in open water, a leeway past the picture), `over` for the top of the sand or the clam, a trunk's way out of the clam, a leash that lets nobody be pushed further past an edge of the picture than it already was, and the landmarks the place has for its animals: the anemone, nooks, haunts, the feet of the sea fans, what is too big to climb, the stage and where each realm begins. |
| `common/Engine/Pen.swift` | What an animal draws with and what it is given back. `Pen` has the eye and three things to draw, each in one of the animal's parts: a surface of triangles, a thread thinner than a cell, and a dot smaller than one; the engine sets the material and the object ids. `Patch` is one of its cells once everything is drawn: the light, what its vertices carried, which part, whether it is on a rim, and the same of the cells next to it of that part; `cell` picks the character and colour from that. Neither reaches the rest of the picture. |
| `common/Engine/Troupe.swift` | The animals of one species in a scene: how many there are, their sizes, and what the options set for them. The scene gives each animal its `Body.id` and a run of object ids of its own, one for each of its parts, from 2048 up, above those of every place. |
| `common/Engine/Reef.swift` | The open reef: light shafts, the sand with its lit crests and ripple marks, drifting specks, bubbles and sea fans, whose branches are threads and whose tips are dots of their own material; a fan goes along with the water anyone drags past and bends aside where a body comes through it, and eases back. |
| `common/Engine/Aquarium.swift` | The aquarium: a small sea-water tank seen through its front glass, with sand banked up to the back, a few stones and a lamp over the water. |
| `common/Engine/Forest.swift` | The kelp forest: open water, and stands of kelp rising through it from below the picture. |
| `common/Engine/Surface.swift` | The surface: open water seen from its floor, the eye looking up, by default 35° off straight up. Each cell's ray goes up to the surface, is bent by the waves there and shows what it then points at, the sky or the sun; the humps of the waves are outlined and lit. The sun's rays are the light those humps gathered, summed along each cell's ray through the water in one step for each train of waves, and the animals shade them: they are drawn once more as the sun sees them, into a map of the place's own. |
| `common/Engine/Seabed.swift` | The floor: low dunes and the rise the anemone sits on, as a height map that everything stands on. A claw leaves a hollow in it that slowly fills in again. |
| `common/Creatures/All.swift` | The list of species, which nothing can change; the checks add their test species for as long as a check runs. A new one is a file in this folder and a line here: [CREATURES.md](CREATURES.md) says how, and [ADD_YOUR_CREATURE.md](../ADD_YOUR_CREATURE.md) is the prompt to give an AI agent for it. |
| `common/Creatures/Fish.swift` | The clownfish: where it wants to go in the room, how it turns aside from what is lighter than it, how the tail beat pushes it, the bending body, the face, and fins made of single rays, each a run of threads of a part of their own. |
| `common/Creatures/Crab.swift` | The crab, a Sally Lightfoot that keeps to the background: it runs sideways in short bursts behind and beside the anemone on eight legs that each find their own footing, stops dead, picks at the sand with its claws, wipes an eye, climbs in among the arms, and puts its claws up and darts away when one larger than it swims close. Its eyes look about on their own, on stalks that bend. |
| `common/Creatures/Jellyfish.swift` | The moon jellyfish: a bell whose wall is pulled in by its ring muscle and springs back, the push of that wall on the water, which is all that moves and turns it, and the tentacles and mouth arms, chains that the water around the bell takes along. |
| `common/Engine/Anemone.swift` | The anemone: a low body and the arms that grow from it. Each arm is a chain of points that sways in the surge, springs back and moves out of the way of whoever comes through it. |
| `common/Engine/Kelp.swift` | The kelp: a long thin stem from the floor to the surface, held taut between the two, small plump leaves all round it with their tips up, and an amber float swelling it here and there. It cannot lean: a slow bend runs up it as along a string, and it gives a little to whoever pushes through. |
| `common/Engine/Weed.swift` | The sea grass of the aquarium: flat blades that sway with the water, give way to whoever pushes through them and ease back. |
| `common/Engine/Clam.swift` | The giant clam: two fluted valves and the bright mantle between them. It shuts when something comes close, and opens again slowly. |
| `common/Engine/Core.swift` | Small things everything uses: vectors, the random number generator, the camera. |
| `common/Kit/Options.swift` | The options and their defaults, each with its key, a sentence saying what it does, and its range. |
| `common/Kit/Panel.swift` | How the options windows lay out every species, from what each says of itself: a block each with its box and how many, a slider for every level and amount with a spread under it, a popup for every choice. |
| `common/Kit/Scenes.swift` | The list of scenes every menu, tab, settings file and property list is built from. |
| `common/Kit/Clock.swift` | The time of day, read from the system for whoever shows a scene. The engine itself never reads the clock. |
| `common/Kit/SettingsFile.swift` | The settings as a text file, `settings.toml`: read without ever failing, written out whole. |
| `common/Kit/Layout.swift` | How a picture of a given size is cut into cells. |
| `common/Kit/Compose.swift` | How a frame is put together from what the scene gives: the water, the backdrop and the glow behind, the glyph on top. |
| `common/Kit/Raster.swift` | A frame drawn on the processor, pixel by pixel, the way the Metal shader draws it, with the glyphs of a platform's font or of `FixedFont`. |
| `common/Kit/FixedFont.swift`, `common/Kit/PNG.swift` | The printable characters of the public-domain X11 misc-fixed 8x13 font, and a PNG writer in plain Swift: pictures with no font or library of the system's. |
| `common/Kit/Flags.swift` | What every command line takes besides its own flags: `--set [scene.]key=value` for any setting, a knob of a scene's own place among them (`--set surface.tilt=20`), `--<animal> N` and `--no-<animal>` for every animal. |
| `common/Kit/Stand.swift` | One animal alone, close up, with a key for each thing that can be turned about it: what `make creature` shows. |
| `macos/Sources/Renderer.swift` | One full-screen Metal pass that looks each pixel up in a glyph atlas and adds a soft glow. |
| `macos/Sources/Canvas.swift` | The view the frame is shown in: drawn off screen with Metal and handed to a plain layer. |
| `macos/Sources/AsciiReefView.swift` | The `ScreenSaverView`. |
| `macos/Sources/Stage.swift` | What **Options…** opens: the window with a scene and its options. |
| `macos/Sources/Settings.swift` | Where the Mac keeps the options: a property list of the saver's own. |
| `macos/Sources/Music.swift` | The player of the ambient loop. |
| `terminal/main.swift` | The terminal version: the same scenes as coloured text. |
| `linux/main.swift`, `linux/Viewer.c` | The Linux screen saver: SDL2 windows on every display, the frame drawn with OpenGL ES, the music through libmpv. |
| `linux/settings/` | The settings window of the Linux desktop, in GTK 4, with the music while it is open. |
| `linux/gnome/` | The user service that starts the saver when a GNOME session is idle, and the menu entry. |
| `linux/install.sh` | The one-command install from a release (`install-linux.sh` among its files). |
| `web/main.swift`, `web/site/` | The site: the same scenes compiled to WebAssembly and drawn on the page with WebGL. |

## Building

On a Mac you need the Xcode Command Line Tools (`xcode-select --install`); full
Xcode is not required. On Linux you need a Swift toolchain from
https://www.swift.org/install/ (built and tested with 6.4.3), and GTK 4's
development files for the settings window.

### macOS: make targets

Run in the root of the repository.

| Target | Result |
| --- | --- |
| `make` | `build/AsciiReef.saver`, universal (arm64 and x86_64) |
| `make install` | builds it, copies it to `~/Library/Screen Savers` and restarts the processes that host it |
| `make uninstall` | deletes `~/Library/Screen Savers/AsciiReef.saver` |
| `make run` | opens the saver in a window, with sound |
| `make reef`, `make aquarium`, `make forest`, `make surface` | the same, with that scene whatever the options say |
| `make stage` | opens what **Options…** opens: a scene with its options beside it |
| `make creature NAME=<key>` | opens one animal alone, close up, on sand if it walks and in open water if it swims: `1` to `9` how many, `-` `=` its size, a pair of keys for each of its sliders and one for each of its choices, as its status line says; `make crab` and `make jelly` are the two of ours (the crab: `o` its legs, `p` its restless fits; the jellyfish: `[` `]` its tentacles, `,` `.` its mouth arms, `;` `'` its weight). `make -C common creature NAME=<key>` does the same, and in the terminal on Linux |
| `make -C common shots NAME=<key>` | pictures of one animal into `shots/<key>/` (git-ignored): one for each scene of its home with a few of it there, and one of it alone close up, drawn on the processor with a public-domain font, so on Linux with no window server too; `AT=`, `HOUR=`, `SEED=` and `ALONE=1` take them otherwise ([CREATURES.md](CREATURES.md#looking-at-it)) |
| `make check` | runs the checks of `common/`, then loads the bundle and draws 30 frames of the preview and of each scene without showing anything |
| `make frame` | renders one frame to `build/frame.png` |
| `make promo` | renders 16:9 and 9:16 preview clips with sound into `promo/` (needs ffmpeg) |
| `make music` | regenerates the ambient loop |
| `make thumbnail` | regenerates the thumbnail shown in System Settings |
| `make zip` | `build/AsciiReef.saver.zip` |
| `make notarize SIGN_ID=…` | signs with a Developer ID, notarizes and staples |
| `make dmg` | `build/AsciiReef.dmg`, signed and notarized as well when `SIGN_ID` is set |
| `make clean` | deletes `build/` |

### The terminal version: make targets

Run in `terminal/`, on Linux or on a Mac. [terminal/README.md](../terminal/README.md)
has the keys, the command line and the build for a Raspberry Pi.

| Target | Result |
| --- | --- |
| `make` | `build/asciireef` |
| `make run` | runs it in this terminal |
| `make check` | runs the checks of `common/`, then draws a frame of each scene without a terminal |
| `make install` | copies it to `$(PREFIX)/bin`; `PREFIX` is `/usr/local` unless given |
| `make static` | `build/asciireef-<arch>-static`, with no dependencies at all; needs Swift's Static Linux SDK |
| `make clean` | deletes `build/` |

`build/asciireef --dump` prints frames as text, or in colour with `--ansi`,
without a terminal, and `--bench SECONDS` times the scene and the drawing.

### The Linux desktop: make targets

Run in `linux/`. See [linux/README.md](../linux/README.md).

| Target | Result |
| --- | --- |
| `make` | `build/ascii-reef`, the screen saver, and `build/ascii-reef-settings`, the settings window |
| `make check` | the shared check, then every scene drawn, captured and timed |
| `make ui-check` | both programs used as a person uses them, in a Wayland session with no screen; needs sway, grim, wtype, jq and python3-pyatspi |
| `make install` | both, for this user, under `~/.local`, the settings window in the menu |
| `make install-gnome` | also the user service that starts the saver when a GNOME session is idle |
| `make dist` | `build/ascii-reef-linux-<arch>.tar.gz` and its `.sha256`, what `install.sh` installs |
| `make uninstall` | takes all of that away again |
| `make clean` | deletes `build/` |

### The site: make targets

Run in `web/`. See [web/README.md](../web/README.md).

| Target | Result |
| --- | --- |
| `make` | `build/site`, the whole site |
| `make wasm` | only `build/site/reef.wasm`; needs Swift's SDK for WebAssembly |
| `make pages` | only the page around it |
| `make serve` | serves it on http://localhost:8731 |
| `make clean` | deletes `build/` |

### The checks every platform shares

`make -C common check` builds and runs `common/Check`: that the scenes, their
options and the settings file agree with one another, and that every scene
draws. It also adds a test species of its own and checks that an added animal
is drawn, saved in the settings and kept out of the others. Before that it
reads the files in `common/Creatures`: none may name the picture (`CellBuffer`,
`.plot(`, `.stroke(`), the scene (`ReefScene`) or a way round the language's
rules (`Mirror(`, `Unmanaged`, `unsafeBitCast`, `withUnsafe`), nor add a
species of its own (`Creatures.with`); no species keeps anything all of its
kind share (`static var`, or a `var` outside the class); and none names the
place (`Habitat`, `Seabed`), the troupes (`Troupe`, `.mover`) or another
species: an animal knows the others by their `Body`. Every animal draws from
dice of its own, from the seed, its species and which one it is, and the
check holds to that: with the sea fans hidden, the fish and the jellyfish go
the same way to the bit, and a jellyfish or a probe added to fish and crabs
changes nothing they do until it comes near them. No check puts more than
three animals of one kind in a scene, nor do `frames` and `metrics` below. The
Mac's `make check` and the terminal's run it too.
[PLATFORMS.md](PLATFORMS.md#before-a-pull-request) says what to run before a
pull request.

`make -C common frames` prints a line of hashes for each of 195 frames: every
scene, two seeds, three sets of options, three moments. Run it before and after
a change that is not meant to alter the picture and compare the two outputs:
they must be the same. Compare on one machine only, as frames differ between
platforms.

A change that is meant to alter what the animals do is held to numbers instead.
`build/check metrics SEEDS MINUTES` runs the reef, the aquarium and the kelp
forest without drawing them, each with three sets of options (as the scene
begins; three of each of the three animals; and those with three probes besides),
for that many seeds of that many minutes, and prints one line a measure: how
deep any two trunks are in one another, how far anyone goes below the sand,
into the clam, past the glass or out of its room, who stops on its way, how
fast and how jerkily each goes, how much of the time it is in the picture, and
what each of the three does that is its own, from the fish's bolt when the crab
puts its claws up to the jellyfish's beat. The lines named `timing.` depend on
the machine. `build/check metrics-diff BASE NEW` puts two such reports side by
side and says of each measure whether the new one is within the tolerances at
the top of `common/Check/MetricsDiff.swift`; a file of tolerances given after
the two comes before them. Eight seeds of ten minutes take about three minutes on
an M2 Max and six on an M2. Seeds go two apart from the first (`FIRST`, 1 unless given):
the dice of a place begin alike for an odd seed and the one after it.

## Looking at a scene on a Mac

`build/reef-render` (built by `make frame`, or `make build/reef-render`) draws
frames off screen. It keeps a fixed start, so a picture can be made again.

```sh
build/reef-render --scene forest --times 5,12,30 --out build/forest.png
build/reef-render --scene aquarium --times 20 --text
```

| Option | What it does |
| --- | --- |
| `--scene reef\|aquarium\|forest\|surface` | which scene; `--crab-only` is the crab close up on bare sand, `--jelly-only` a jellyfish in open water |
| `--defaults` | everyone as the scene has them by default, whatever the flags for the animals say: the manta rays under the surface |
| `--size 1512x982`, `--scale 2` | the size of the picture in points, and pixels to a point |
| `--times 5,12,30` | the moments to draw, in seconds; with more than one the files are numbered |
| `--seed 7` | another seed, another run of the scene |
| `--out frame.png` | where the PNG goes |
| `--text` | prints the frame as plain text instead |
| `--cpu` | draws the frame with `Raster` from `common/Kit` instead of Metal |
| `--no-hud` | without the status line |
| `--char-size 1` | the size of the characters, as the option sets it |
| `--drift 0` | the OLED drift, in characters, as the option sets it |
| `--no-fish`, `--no-crab`, `--no-jelly` | without them |
| `--lowest 0` | the fish's lowest level |
| `--crabs 1..9`, `--crab-spread 0` | how many crabs, and how far they are from one size |
| `--jellies 1..9`, `--jelly-size 0`, `--jelly-spread 0`, `--tentacles 0`, `--arms 0`, `--weight 0` | the jellyfish, as the options set them |
| `--spread 0` | every other spread at once |
| `--outlined`, `--strokes` | how the crab's legs are drawn |
| `--still` | the crab without its restless fits |
| `--scatter` | the fish and the crab begin anywhere, as they do in the saver |
| `--hide anemone,fans,stones,grass,clam,kelp` | leaves these out of the scene |
| `--video start,length,fps` | raw BGRA frames on standard output, for ffmpeg |
| `--cues FILE` | with `--video`: when a claw snapped, a foot came down or the sand was dug, for putting sound to a recording |

`build/reef-host` (built by `make run`) runs the built saver the way the system
does, but in a window. `make run`, `make stage` and `make check` use it.

| Option | What it does |
| --- | --- |
| `--frames 60` | no window: draws 60 frames, reports and exits |
| `--preview` | as the small preview in System Settings |
| `--mute` | a wide, low window: the full grid, no music |
| `--options` | what **Options…** in System Settings opens |
| `--scene reef\|aquarium\|forest\|surface\|random` | that scene, whatever the options say |

## reefctl: the macOS screen saver from the command line

`macos/Tools/reefctl` does what System Settings does, without the clicking:

| Command | Result |
| --- | --- |
| `reefctl status` | what is chosen, the idle time, the options, the host processes |
| `reefctl use [path.saver]` | makes ASCII Reef the screen saver on every display |
| `reefctl idle 60` | starts the saver after 60 idle seconds (`0`: never) |
| `reefctl get` | the options, as the saver reads them |
| `reefctl set music=off volume=0.4 hud=on lowest=0.5 outline=off charsize=0.6 fps=60` | changes them; a running saver picks them up on the next frame |
| `reefctl start` / `reefctl stop` | starts the saver now / dismisses it with a press of shift (the lock screen comes up if a password is required) |
| `reefctl hosts` | the `legacyScreenSaver` processes, how long they have run, their CPU, what they loaded |
| `reefctl reset` | ends the hosts and restarts WallpaperAgent: the next run loads the bundle fresh |
| `reefctl settings` | opens System Settings at the screen saver |
| `reefctl log [minutes]` | what the saver logged (it notes each start, stop and dismissal); without a number it follows the log live |
| `reefctl help` | all of this, with every option `set` takes |

`reefctl set` takes every option of the options window. Those of the reef have
plain names (`fish=`, `crabcount=`, `jellysize=`, `hidden=anemone,fans`); those
of the aquarium have `tank` in front, those of the kelp forest `forest` and
those of the surface `surface` (`tankfish=on`, `foresthidden=kelp`,
`surfacemantacount=5`). `scene=reef|aquarium|forest|surface|random`
chooses what the screen saver shows.

After a new copy is installed, the hosts and WallpaperAgent keep the old code
until they are restarted. `make install` and the Homebrew cask restart them.

## Where the options are kept

On the Mac the saver runs sandboxed inside `legacyScreenSaver` and keeps its
options in a property list in that container:
`~/Library/Containers/com.apple.ScreenSaver.Engine.legacyScreenSaver/Data/Library/Application Support/com.a0s.AsciiReef/settings.plist`.
The options window and the saver both read it, and a running saver takes a
change on its next frame. The saver logs under the subsystem
`com.a0s.AsciiReef`.

The terminal version and the Linux settings window keep the same options in
`~/.config/ascii-reef/settings.toml` (or under `$XDG_CONFIG_HOME`).

Both are built from one table of options in `common/Kit/Options.swift`.

## The music

`macos/Resources/ambient.m4a` is not a recording. `macos/Tools/music/main.swift` generates
it: slow pads in D minor over a low drone, filtered noise for the water, a few
glassy notes, bubbles, and a distant call now and then, all in a large reverb.
The loop is 192 seconds long and periodic, so it repeats without a seam.

`make music` renders it again. Change the seed or the chords in the source to
get a different piece.

## Signing a build for other people

`make` signs the bundle ad hoc, which is enough for a copy you build yourself.
For a copy other people download, pass a Developer ID:

```sh
make notarize SIGN_ID="Developer ID Application: Your Name (TEAMID)"
make dmg SIGN_ID="Developer ID Application: Your Name (TEAMID)"
```

Notarization uses an App Store Connect API key when `NOTARY_KEY` is set (with
`NOTARY_KEY_ID` and `NOTARY_ISSUER`), otherwise a profile saved with
`xcrun notarytool store-credentials ascii-reef`. `SIGN_KEYCHAIN` picks the
keychain that holds the identity. Run `make dmg` after `make notarize`, so the
saver inside the image already carries its ticket.
