# Changelog

## Unreleased

- A fourth scene, **Surface**: you lie on the sea floor and look up.
  Over you is the surface of the water, the sky and the sun seen through its
  waves: every character's ray goes up to the surface, is bent by the wave it
  meets there and shows what it then points at. The humps of the waves gather
  the light into patches with bright edges, and that gathered light comes down
  in rays, which fan out from where the sun stands; manta rays pass overhead,
  seen from below, and shade the rays under them. Several things about it are
  its own to turn, while it runs: the **camera angle**, from straight up to
  55° off it, where the **sun** stands, left or right and back or ahead of
  straight overhead, down to a sunset and past it, and the **waves**, from all
  but flat to three times the usual; the way it is **drawn**, as outlines, crests, half-tones or
  white caps; and two for its colours, the **water's
  hue**, from turquoise to violet, and how strong the **colour** is, down to
  greys as by moonlight (`tilt`, `sunside`, `sunahead`, `waves`, `style`, `hue`, `vivid` and `bright`, its brightness, under
  `[surface]` in the settings file, `--set surface.tilt=20` or
  `--set surface.style=crests` on a command
  line). `make surface`, `--scene surface`.
- A scene now says what it is in one place, as an animal does: its names,
  whether it has a floor, and the knobs of its own, which the options windows,
  the settings file, the flags and the site take from there.
- The manta rays live under the surface now: three of them there by default,
  and none in the reef, the aquarium or the kelp forest until you turn them on
  in the Options. If you had left them as they came, they are gone from the
  reef. Up to five of them, where there were two. Their gill slits and the
  spots on their bellies no longer come and go as they turn.

## 1.8.0

- Manta rays on the reef. Up to two reef manta rays fly over it on slow,
  uneven wingbeats: long straight passes and wide banked turns, a near stop
  where they are cleaned over the anemone or a sea fan, a back-loop now and
  then as they feed, and a quick bolt when something large comes at them.
  Black by default, or the chevron colouring: pale shoulders, white belly. In the
  Options: how many, their pace, how often they somersault, and the colour.
  The first animal added through `ADD_YOUR_CREATURE.md`.
- **OLED drift**, against burn-in on OLED screens: the eye flies slowly over
  the scene, sideways and up and down, on a path that does not come round
  again, so that nothing stays on the same pixels. The slider is how far it
  goes either way, in characters: **Off**, then 0.5 to 10. Nearer things move
  more, farther ones less. Off by default; `--drift N` in the terminal and on
  Linux. Asked for in #12.
- The site speaks German, Brazilian Portuguese and Japanese too, besides
  English, Polish and Chinese, with a language menu in its header.

## 1.7.0

- Add an animal of your own. Give your AI coding agent one line,
  `Follow https://github.com/a0s/ascii-reef/blob/main/ADD_YOUR_CREATURE.md and add seahorses.`,
  with your animal at the end: it looks up the real animal, builds it, puts it
  in the scenes, checks it and opens a pull request. An added animal shows up
  everywhere with nothing else touched: in the Options on the Mac, the Linux
  settings window, the terminal's flags and the site. `docs/CREATURES.md` is
  what an animal is written against, and `docs/CHOOSING_A_MODEL.md` shows what
  four models made of the same prompt. The fish, the crab and the jellyfish
  are now built the same way as any added animal.
- Real light and shadows. The dark patches under the crab, under the anemone
  and round the stones in the tank were painted on; now each place has a
  light, and whoever is low over the floor, the anemone, the sea fans, the
  grass, the clam and the stones cast shadows on the sand and the stones.
- Animals keep out of one another: a fish no longer swims through a
  jellyfish's bell, nor a crab through either. The clam in the aquarium is
  solid: a fish goes over it, a crab walks round it, a jellyfish settles on its
  top. A crab on the reef no longer stands off its floor or shakes at the foot
  of a sea fan, and in the tank a fish's snout and tail stay inside the glass.
- The sea fans give way to everyone: a crab, a jellyfish or a fish coming
  through bends their branches, and they ease back in about a second.
- Silt a crab raises, once it has thinned, hazes a body behind it, instead of
  not being drawn in front of it at all.
- A jellyfish that touches the sand swims up off it, as moon jellyfish do,
  instead of lying there or dragging its tentacles along the bottom.
- The sand, the stones, the grass, the kelp and the shafts of light stay put
  on the world as the eye sways, instead of sliding over it.
- Up to 9 fish, crabs and jellyfish. Every animal has dice of its own, so
  adding one no longer changes what the others do until it comes near them; a
  jellyfish made smaller while it swims no longer darts off.
- Frame rate: **Unlimited**, next to 30 and 60, draws as fast as the display
  does, about 120 frames a second on a ProMotion screen (and twice the
  processor of 60).
- The saver could go black after a while and stay black until it was
  dismissed: a jellyfish bell seen exactly straight on crashed it. Found and
  fixed by @rwz.
- For whoever works on an animal: `make creature NAME=…` shows it alone on a
  stand, `make -C common shots NAME=…` takes pictures of it in every scene, and
  `make -C common mesh NAME=…` shows its own triangles from five sides.

## 1.6.1

- Linux: the settings window shows **Start after** only on GNOME, where the
  reef's own idle service reads it. On Omarchy it shows when Omarchy starts
  the reef and locks the screen instead, with a link that opens those times
  in Omarchy's settings; on other desktops, where an idle daemon of their own
  starts it, the row is left out.

## 1.6.0

- Linux. The screen saver runs on a Linux desktop: full screen on every
  display, a scene of its own on each, with the ambient music, and the same
  options as on the Mac in a settings window of its own (GTK 4), the scene
  running beside them and the music playing while it is open, so the volume
  can be set by ear. On GNOME, which has no place for a screen saver, a user
  service starts it when nobody has touched anything for the time set as
  **Start after** (1 to 60 minutes, or Never); any key, a click or the mouse
  ends it, and so does GNOME blanking or locking the screen, music and all.
  The window says when GNOME blanks the screen and warns when that comes
  before the reef; **Show it now** starts it at once. On Omarchy it can take
  the place of Omarchy's own screen saver. One command installs it on x86-64
  (Ubuntu 24.04, Debian 13, Fedora, Arch and the like), with the libraries it
  needs from the system's packages:
  `curl -fsSL https://github.com/a0s/ascii-reef/releases/latest/download/install-linux.sh | sh`.
  The Linux port was started by @crisdias.
- A terminal version: the three scenes as 24-bit coloured text in a terminal,
  on Linux (a Raspberry Pi too) or a Mac, with `--saver` for an idle watcher
  to run it as a screen saver. Contributed by @stephenbuildsstuff.
- The anemone's arms no longer bounce back like springs when a fish or a
  jellyfish has gone through them: they drift back slowly and stop, as the
  jellyfish's own tentacles do.
- The status line is off by default and shows only the characters and the
  frames a second.
- A setting at the very end of its range (a size of -95%, say) was read back
  from the settings file as out of range and reset.
- The sources moved into `common/` (the scenes and what every platform shares)
  and `macos/`, ready for other platforms.

## 1.5.0

- Jellyfish. A moon jellyfish, Aurelia aurita, drifts over the anemone: a
  clear bell with the four pink rings of its gonads showing through, canals
  running out to a notched edge, short tentacles round it and four frilled
  arms round the mouth. It swims the way they do: the ring muscle folds the
  outer part of the bell down and in under its stiff middle, from a flat lens
  to a deep bowl two thirds as wide, holds it a moment, and the jelly springs
  back, quickly at first and then for as long as it is left alone, the thin
  edge following late. No two beats are alike: eight organs round the edge
  each count to the next beat on their own and the first one there starts it,
  so they come about three seconds apart but never evenly; a rested muscle
  pulls weakly and the beats after it build up; and now and then, as high as
  it wants to be, it stops and lets itself sink. A smaller one beats faster.
  The beat is worked out, not played back. The walls of the bell push on the
  water they swing through and that is what moves it, about half a bell a
  beat, as moon jellyfish have been measured to go; one side pulling in less
  than the other turns it; a very little heavier than the water, it sinks
  slowly when it eases off. The tentacles and the arms are chains the water takes along:
  drawn in under the bell as it refills, trailing behind when it swims, pushed
  aside by a fish. No two tentacles are of one length or one weight, so they
  do not move as a comb. The arms of the anemone and the sea grass make way for it,
  bells make way for each other, and a fish and a bell for one another.
- A third scene, the kelp forest: open water with no floor in sight and
  kelp, in several greens, rising through it from far below and on up out
  of the picture: long thin stems held taut from above, small plump leaves
  all round them, tips up, and an amber float swelling a stem here and
  there. They cannot lean; a slow bend runs up each as along a string, a
  swing every eight seconds or so, one wave crossing the forest, and a stem
  gives a little to whoever pushes through. It is the
  jellyfish's own: three of them by default, and no crab, there being nothing
  to walk on. "Screen saver" now offers Reef, Aquarium, Kelp forest or Random.
  `make forest` opens it; `reefctl set scene=forest`.
- New options, for each scene on its own: **Jellyfish** (on for the reef and
  the kelp forest, off for the aquarium), how many of them (one to five, each
  in a colour of its own), their size, how far they are from one size, how
  long their tentacles are, how large the arms round their mouths and how
  much heavier than the water they are.
  `reefctl set` takes `jelly=`, `jellycount=`, `jellysize=`, `jellyspread=`,
  `tentacles=`, `arms=` and `weight=`, with `tank` or `forest` in front for
  the other scenes.
- More than one crab: **how many**, one to five, beside the crab's box, and
  `reefctl set crabcount=`. Each walks its own rounds, goes round the others
  and gives up a place another has taken; two shells are never in one place.
  With one crab the reef and the aquarium are what they were.
- A spread for everything: under every knob of a creature (the fish's lowest
  level and size, the crab's size, the jellyfish's size, tentacles, mouth
  arms and weight) there is now a **Spread**, set in behind a turned arrow:
  how far those of a kind are from one another in that, up to ±50%. The
  first stays as set, and no two things are spread the same way round.
  `reefctl set` takes `lowestspread=`, `crabspread=`, `tentaclesspread=`,
  `armsspread=` and `weightspread=` beside `fishspread=` and `jellyspread=`;
  `reef-render` takes `--crabs`, `--crab-spread` and `--spread`.
- The options of the scene scroll when the window is not tall enough for
  all of them.
- `make jelly` opens a jellyfish alone in open water, to look at: `1` to `5`
  for how many, `[` and `]` for the tentacles, `,` and `.` for the mouth arms,
  `;` and `'` for the weight, `-` and `=` for the size. `reef-render` takes
  `--no-jelly`, `--jellies`, `--jelly-size`, `--jelly-spread`, `--tentacles`,
  `--arms`, `--weight`, `--jelly-only`
  and `--scene forest`.
- Scenery can be left out, one thing at a time and for each scene on its
  own: on the reef the anemone together with its mound and the red sea fans,
  in the aquarium the stones, the sea grass and the clam, in the kelp forest
  the kelp. Without the anemone the dunes run on where its mound was, and
  the fish and the crab have the open sand to themselves. `reefctl set
  hidden=anemone,fans tankhidden=stones,grass,clam foresthidden=kelp`
  (empty: all of it shown); `reef-render --hide`.
- With the jellyfish turned off the reef and the aquarium are what they were, character for
  character.

## 1.4.0

- New option, "Frame rate": 30 frames a second, as it was, or 60, where
  everything moves more smoothly for twice the work. `reefctl set fps=30|60`.
- The displays no longer take turns on the main thread. They draw on a
  thread of their own, one after another, and when that does not keep up,
  each on its own thread. With three displays and characters a third of the
  default size every one of them now gets its 30 frames a second, where the
  last of them got 15.
- Working a frame out takes about half the time: 1.7 ms for the reef on a
  14-inch MacBook's grid on an M2, where it was 3.1 ms, and the saver as a
  whole takes about a fifth less of the processor. The picture is the same,
  character for character. Small characters keep up further down: to about a
  quarter of the default size at 30 frames a second.

## 1.3.0

- New option, "Character size", for both scenes: from characters 2 by 4
  pixels up to 200% of the default. Smaller characters draw the scene on a
  finer grid, with more columns and rows: at 50% a 14-inch MacBook gets about
  380 by 120 characters instead of 190 by 62. Larger ones draw it coarser.
  The slider stops at each whole number of pixels a character can be wide.
  The glow and the shafts of light are measured in characters, so they are
  scaled to match and look the same at every size. At 100% the picture is
  unchanged, and the status line keeps its size whatever the characters'.
  Thanks to Pavel Pravosud (@rwz), who wrote it.
- `reefctl set charsize=0.05..2`, and `reef-render --char-size`.
- The fish and the crab no longer begin at the same place every time: the
  crab is set down at one of the places it goes to, each fish anywhere in its
  water, facing any way. `reef-render` keeps the fixed start, for pictures
  that can be made again; `--scatter` gives it what the saver does.
- "Fish's lowest" is an option of the aquarium too: its fish keeps to the
  top of the tank the same way. `reefctl set tanklowest=0..1`.
- The status line ends with the frames drawn a second: 30 as long as the
  picture keeps up.

## 1.2.0

- "Options…" opens a window with a scene running in it and the options beside
  it, in place of the small sheet. What is changed shows in the scene at once
  and is saved as it is changed; the window can be resized and zoomed, and the
  music plays in it so the volume can be set by ear.
- New options, for each scene on its own: how many fish (one to five), the
  size of the fish and of the crab, and how far the fish of a school are from
  one size. `reefctl set` takes them as `fishcount=`, `fishsize=`,
  `fishspread=` and `crabsize=`, with `tank` in front for the aquarium.

- A second scene, the aquarium: a small sea-water tank seen through its front
  glass, drawn the way the reef is: characters on dark water and nothing
  behind them, with the crab large in it. Sand banked up to the
  back, smooth stones, sea grass that sways and gives way when the crab walks
  through it, a column of air bubbles that break the surface. The lamp's light
  comes down through the water in slanted lanes of dashes, and its net on the
  sand is made of grains. Outside the glass it is dark.
- The crab goes between the places it likes: the sand by the front glass, a
  flat stone it climbs onto, a corner at the back. With nobody else in the
  tank it still puts its claws up and snaps them now and then.
- A giant clam sits open with its mantle showing. It shuts when the crab or
  the fish comes close, lets out a few bubbles and opens again slowly.
- The fish can share the tank, at about half its size on the reef. It swims
  the length of it, rests by the grass, looks at the crab and at you.
- New options: "Scene" chooses Reef, Aquarium or Random (the
  default: one of the two each time the screen saver starts, for each
  display on its own).
  Who lives where is set per scene: "Fish" and "Crab" for the reef as before,
  "Crab" and "Fish" for the aquarium (the fish is off there by default).
- The eye sways a little in front of the tank, and what is behind the glass
  slides the way things do behind a window.
- `make reef` and `make aquarium` open a scene by name in a window;
  `reef-render` has `--scene`, `reef-host` has `--scene`, and `reefctl set`
  takes `scene=`, `tankfish=` and `tankcrab=`.

## 1.1.0

- A crab lives on the reef now, a Sally Lightfoot. It keeps to the
  background: it sits for a minute or so behind or beside the anemone and
  picks at the sand with its claws, then runs sideways to another spot in
  short bursts. Sometimes it comes out in front or climbs in among the arms
  of the anemone. When the fish swims up to look at it, it rears, puts its
  claws up and snaps them, and may dart away; the fish backs off.
- It moves like a crab under water. The legs on the side it is going to reach
  out and pull, those behind push; they do not keep to a fixed order, and no
  two steps are alike. At a run it shoves off the sand and glides. Its eyes
  look about on their own, on stalks that bend; it wipes an eye with a claw,
  tries a claw, stands up tall to look around, stretches a leg. It gets
  restless in fits: for a few seconds it shifts its weight and lifts a foot
  or two, then it is still again.
- The sea floor is no longer flat: low dunes, and a rise the anemone sits on.
  A claw digging into the sand leaves a hollow that slowly fills in, and
  raises a small cloud of silt; so do its feet at a run.
- New options: "Fish" and "Crab" choose who lives on the reef; "Legs"
  chooses how the crab's legs are drawn, with an outline and a filling or as
  strokes that run along them.
- `make crab` opens the crab alone, close up. `reef-render` has
  `--crab-only`, `--no-fish`, `--no-crab`, `--strokes`, `--still`, and
  `--cues` to list when a claw snapped, a foot came down or the sand was dug,
  for putting sound to a recording.

## 1.0.6

- "Options…" works every time. On macOS 26 it worked only the first time
  the Screen Saver sheet of System Settings was opened: after closing that
  sheet and opening it again, the button did nothing until System Settings
  was restarted. The options sheet was made, but System Settings never put
  it on screen, and while it was pending the button stayed dead. The saver
  now notices that its sheet has not been shown, takes it back and shows the
  same options in a panel over the Screen Saver sheet.

## 1.0.5

- A saver that has been dismissed no longer goes on drawing out of sight.
  macOS can keep the host process after the screen saver ends, and sometimes
  nothing ever stops it: one was seen at 17% CPU twenty hours later. A minute
  after the user is back, the saver stops drawing and the host quits. Behind
  the lock screen and in System Settings it keeps going.
- The saver logs its starts, stops and dismissals (subsystem
  `com.a0s.AsciiReef`).
- `Tools/reefctl` picks the saver, sets its options, starts it and cleans up
  after it from a terminal.
- `make install` restarts WallpaperAgent as well, so the new copy is the one
  that runs.

## 1.0.4

- The fish swims up and down now. On a landscape display it used to keep to
  one height: every place it picked to swim to started about as high as the
  view has room for, so nearly all of them were cut down to that same top
  level. That level is now the top of a range, and the fish goes down among
  the arms of the anemone and over the sand and comes back up.
- New option, "Fish's lowest level": how far down the fish goes, from 0.0
  (all the way down, its belly all but on the sand) to 1.0 (it stays near
  the top, about as before). The default is 0.0: the fish uses every height.
- The arms of the anemone no longer spring back like wire once the fish has
  pushed through them. They stay bent aside for a moment and then ease back
  over a few seconds, the way soft arms do in water, without swinging past.
- No crash when the window of `make run` is resized to a width that is not a
  multiple of four pixels: each row of the frame now starts where Metal
  wants it to.
- The sea fans lean after the fish when it passes low over them, the way
  the arms of the anemone already did.

## 1.0.3

- Turning off "Play ambient music" works now. The setting was ignored, so the
  music always played: the sandboxed process that runs screen savers on
  macOS 26 never got back what the Options sheet had saved, and the saver
  fell back to the default. The same went for the volume and the status
  line. The options are now kept in a file of the saver's own, which both
  the Options sheet and the screen saver can read.

## 1.0.2

- No more blank displays. macOS 26 can hand the saver a window that belongs
  to no screen (seen with a DisplayLink monitor placed above the main one),
  and nothing a Metal layer draws in such a window ever shows. The frame is
  now drawn off screen and given to an ordinary layer, which does.
- The music plays again when the screen saver comes up on its own. Since
  macOS 26 that happens without ScreenSaverEngine running, which 1.0.1 was
  waiting for; the System Settings preview still stays silent.

## 1.0.1

- The music no longer plays from the preview in System Settings. It starts
  only when the screen saver itself is running.
- README: how to turn the screen saver on in macOS 14 and later, with pictures.

## 1.0.0

First release.

- A clownfish and a sea anemone, simulated every frame and drawn in text
  characters with Metal.
- The fish cruises around the anemone, rests among the arms, and now and then
  swims up to the screen to look out.
- Layouts for landscape and portrait displays; each display has its own fish.
- A generated ambient loop, 192 seconds, seamless.
- Options: music on or off, volume, status line.
- Signed with a Developer ID and notarized. Ships as a Homebrew cask, a disk
  image and a zip.
