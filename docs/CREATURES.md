# Writing an animal

An animal is one file in `common/Creatures/` and one line in `common/Creatures/All.swift`. The options windows, the
settings file, the command lines, `reefctl` and the site take it from what it says about itself: nothing else is
touched. [ADD_YOUR_CREATURE.md](../ADD_YOUR_CREATURE.md) is the prompt to give an AI agent for the whole job; this
page is what that agent, or you, works from.

## What an animal may use

Everything is in `common/Engine/Creature.swift`, `Pen.swift` and `Room.swift`, and these small helpers. Nothing of the
scene, the place or another animal's class.

- From `common/Engine/Core.swift`: `V3`, `TAU`, `RNG` (`uni()`, `range(a, b)`, `int(n)`, `normal()`), `norm`, `lerp`,
  `smooth`, `clamp01`, `clampf`, `wrapAngle`, `rgb`, `ch`, `hash01(x, y)` (a number in 0…1 for two whole numbers, the
  same every time), `vnoise(x, y)` (smooth noise in 0…1), `lightDir` and `Camera` (`project`, `fog`).
- From `common/Engine/CellBuffer.swift`, these four and nothing else of it: `Vtx` (a projected point for `pen.surface`),
  `strokeGlyph(dx, dy)` (`-`, `|`, `/` or `\` along a stroke), `rimGlyph(gx, gy, round:)` (the character for an outline,
  from `patch.rim()`), `shellRamp` (characters from light to heavy for a hard surface).
- From `Creature.swift`: `closest(p1, q1, p2, q2)`, the nearest points of two segments.

Light a body with `world.light`: on the reef and in the kelp forest it is `lightDir`, the light the fish, the crab and
the jellyfish are shaded with; in the tank it comes from the lamp over it, as the shadows on the sand do; under the
surface it is the way to the sun, which stands in the picture. It does not change while the scene runs.

### `Creature`

`final class <Name>: Creature`, with:

| Member | What it is |
| --- | --- |
| `static let species: Species` | what it says about itself (below) |
| `init(_ birth: Birth)` | made once for each one of its kind that may be shown; it lives as long as the scene |
| `var pos: V3`, `vel`, `facing` | where it is, how it goes, a unit vector where its front points (and the axis of its trunk) |
| `var size: Float` | across its body; the options and the spread set it, so it may change at any time (below) |
| `radius`, `reach` | its trunk: a rod `reach` either side of `pos` along `facing`, `radius` thick (defaults 0.5 × size and 0) |
| `alarm`, `mood` | 0 calm … 1 threatening; a word for what it is doing, for others to read (default 0 and "") |
| `func step(dt:world:)` | 1/60 s of its life |
| `func set(_:to:)` | a knob turned: an amount as 1 + the value, a level as it is, a choice as its word |
| `func wake(world:)` | its kind was just switched on |
| `func shove(_ by:)` | moved out of another or back into the room, after every animal's step (default `pos += by`) |
| `func pushOut(_:margin:)` | where a point inside its body goes to be out of it, or nil: arms, grass and kelp give way by it. It has no default: one that returns nil always goes through them |
| `func draw(_ pen: Pen, world:)` | draws it, as `pen.cam` sees it; called more than once a frame (below) |
| `func cell(_ patch: Patch) -> (glyph: UInt8, color: V3)` | the character and colour of each of its cells, once all is drawn |

**The trunk and `facing`.** The scene keeps every other animal out of the trunk, and others see it as `Body.spine`:
the fish steers round it, the crab watches its ends. `facing` is used for that rod only where `reach` is more than 0.
A long animal lying along the way it swims, as a fish, makes `reach` half its length. An upright animal, as a seahorse,
whose trunk stands while its head looks ahead, either keeps `reach` 0 and `radius` round all of its body, so that
`facing` is free to point where it looks; or points `facing` along its trunk, up, and draws its head looking its own
way. Either is fine; a rod lying across an upright body is not.

**`size`.** It is set at birth and again whenever the options or the spread change it, in the middle of a run. Keep
what depends on it worked out from it, in `step` and `draw`, or rebuild it in a `didSet`; do not move `pos` or start
over what it is doing. Speeds in sizes a second change with it, smoothly: a jellyfish made larger at once does not
dart for it (`checkJellyfishResize` holds the jellyfish to that).

**`draw` changes nothing.** It is called once for the picture and, while the animal is low over the floor, once more
with `pen.cam` the light's eye, to cast its shadow: of that pass only where it is counts, not its light. Work out all
movement in `step`; in `draw` read and draw, take no dice and set nothing. The same goes for `cell`. `cam.fog(z)` is
1 near the eye and down to 0.3 far off: multiply a share of the light by it, so that what is far sinks into the dark
water as the others do (the fish takes `lum × (0.45 + 0.55 × fog)`).

### `Species` and `Knob`

`key` (3–16 lower-case letters and digits, the stem of its options' keys: `<key>`, `<key>Count`, `<key>Size`,
`<key>Spread`, `<key><Knob>`, `<key><Knob>Spread`), `name`, `names`, `title` (on its box, its name with a capital
unless given), `about` (one sentence, the tooltip and the settings file's comment), `realm` (`.water` or `.floor`),
`home` (which of `.reef`, `.aquarium`, `.forest`, `.surface` it is in until the user says otherwise; it may be empty), `size`
(across its body on the reef, see [How large it is](#how-large-it-is)), `sizes` (its size in a scene where it is not
`size` × that scene's scale), `most` (1…9, 5 unless given), `parts` (1…64, 8 unless given: each part gets an outline
of its own where it lies over another), `heft` (how hard it is to push aside, 1 unless given: a fish 1, a crab 3, a
jellyfish 0.4), `knobs`, `crowds` (how many in a scene by default, and their spread; unless given, one in each scene
of its home, of one size).

A `Species.Knob` has a `key` (3–12 lower-case letters, no digits), a `title`, an `about`, and a kind:

- `.amount(range)`: next to the usual, 0 the usual, shown in percent; the animal is given 1 + the value;
- `.level(range, usual:)`: a value of its own, shown as it is;
- `.choice(words)`: one of the words, the first the default; a popup in the windows.

`step` sets how far one arrow press moves a slider, 0.01 unless given: give one where that is too fine for the range,
as 0.5 for a level of 0…20, or 1 for whole numbers. `tool: true` makes a knob the tools' alone: `make creature` and
`reef-render` reach it, but no option, window or flag has it. Every species gets, without writing anything, its box,
a count (1…`most`), a size and a spread, and a spread under every amount and level.

### `Birth` and `World`

`Birth`: `index` (which one of its kind), `id` (its `Body.id`), `dice` (its own `RNG`: use it for everything random,
so one seed always gives one scene), `size`, `world` (the scene as it is when it is made), `kin` (those of its kind
made before it), `scattered` (whether the scene begins with everyone anywhere). Begin anywhere the dice say, clear of
`kin`, whatever `scattered` is: when it is false, as with `--dump` and `--fixed-start`, the scene itself then moves
the first one to the `.start` landmark of its realm. Read it only to begin otherwise when scattered.

`World`, on each step: `time`, `clock` (the hour and day outside; `night` is 0 by day and 1 at night, easing over
6–7 and 19–20), `scene` (which scene it is in: it may act on it), `room`, `current` (where the water as a whole goes),
`bodies` (every animal in the water as a `Body`), `light` (a unit vector towards the light), and
`stir(at:force:dig:)` to raise silt from the sand, `sound(_:at:force:)` for a sound (any word of up to 16 characters
for what it is: nothing plays them yet, the crab's are `dig`, `pull`, `step` and `snap`, and `reef-render --cues`
writes them out), `others(than:)`, `nearest(to:not:where:)`.

A `Body` is how one animal sees another: `species` (a key), `id`, `pos`, `vel`, `facing`, `size`, `radius`,
`reach`, `heft`, `onFloor`, `alarm`, `mood`, and `spine`, `gap(to:)`, `clear(_:margin:)`. An animal tells others
apart by these, never by their species. Its own kind it may know by `body.species == <Name>.species.key`, as the
jellyfish does; another species' key or class it never names.

### `Room`

Where it may be:

- what it is: `hasFloor` (a floor in the picture to stand on: not in the kelp forest, nor in the close-up in open
  water, nor under the surface), `enclosed` and `tank` (a tank, with glass and a surface: how far to either side the
  glass is, and its depths), `fromBelow` (the eye lies on the floor and looks up from under the animals: see below), `depth` (the
  depths, z, a swimmer has; the eye looks towards lower z), `floorDepth` (those a walker has), `eye`, `landmarks`
  (below);
- heights and widths: `floor(x, z)` (the sand, or where it is out of sight the lowest height in the picture),
  `sand(x, z)` (the sand, seen or not), `bottom(z)` (the lowest height in the picture where the floor is out of sight,
  else nil), `over(x, z)` (the top of the sand or of the clam), `ceiling(z)` (the top of the picture, or the water's
  surface in a tank), `halfWidth(z)` (the picture, or the glass, to either side), `walkWidth(z)` (the floor a walker
  has to either side);
- keeping in: `fit(_:radius:)` (the nearest point where a ball of that radius is in the room: see below),
  `leash(_:radius:drop:)` and `keep(_:_:)` (how far inside each edge it is, and the nearest point no nearer to them:
  for one that goes up to an edge of its own will), `contain(_:radius:solids:)` (only what nothing may pass: the
  sand, the clam, the glass; in open water it may go `Room.leeway` past the picture), `clear(_:radius:)` and
  `clear(_:_:radius:walks:)` (out of the clam), `depth(_:_:radius:)` (how deep a trunk is in it), `stand` and
  `onFloor` (for walkers);
- a place from its dice: `somewhere(radius:_:)` in the water, `somewhereOnFloor(_:)` on the sand a walker has, inside
  the glass (a swimmer passes it through `fit`: the floor's depths are not the water's).

The scene itself keeps every animal within the room's hard limits, out of the clam and out of every other animal.

`fit` keeps a ball round `pos`. A body that reaches further from `pos` than the radius it is given, as an upright
one's head, can still leave the picture: give it the distance to the farthest point of the body, or fit the head and
the tail too. In the `.water` close-up the sand, `room.floor`, lies 0.2 to 0.3 under the bottom of the picture and
`bottom(z)` is nil: there a swimmer that settles on the floor is out of sight, so where `world.scene` is `.water` keep
its lowest point that much higher.

Under the surface `room.fromBelow` is true: the eye is under the animals and looks up at them, so the picture shows
their undersides, and what is higher is further from the eye and smaller. The room is a box of water over the eye
there: `halfWidth(z)` is the same at every depth, `floor` and `bottom(z)` are the lowest height animals have (3.0
over the floor) and `ceiling(z)` the highest (5.2); the water's surface is 7.6 over the floor. The user can tilt the
eye while the scene runs, from straight up to 55° off it: it then lies elsewhere on the floor and still looks at
the middle of the room, which does not move, so `room.eye` is only where it lies at the usual tilt. `fit`, `keep`
and `contain` work as everywhere. An animal that works out the picture itself from `room.eye` is wrong there: ask
the room. Nothing is "nearer the glass": no depth is nearer the eye than another. `world.light` can change while
the scene runs too: the user moves the sun.

### Landmarks

`room.landmarks(kind)` gives what a scene has to go to, hide in or keep away from. Each has `at`, `across` (half its
width and depth), `high` (how high it stands over the floor) and `liking`, and `spread(x, z)` (under 1 inside it).

| Scene | Landmarks |
| --- | --- |
| reef | `.shelter`: the anemone, `at` the middle of its mound on the sand, `across` about 1.0 by 0.7, `high` the top of the mound (0.31); its arms grow 0.7–1.2 over it. `.post`: two or three, the foot of a sea fan, a point on the sand with no `across` or `high`; the fan stands 0.42–0.66 over it |
| aquarium | `.nook`: two points in the water by the grass at the back, 0.55 and 0.65 high. `.haunt`: up to five spots on the sand a walker likes, `liking` how much. `.block`: the larger stones and the clam, kept `across` from |
| kelp forest | none |
| surface | none |
| `.stage` (a walker close up) | `.stage`: a small patch of sand |
| `.water` (a swimmer close up) | none of use: its `.stage` and `.start(.floor)` are on sand below the picture |

Every scene has `.start(.water)` and `.start(.floor)` (where the first of a realm begins when not scattered); in the
kelp forest and under the surface only `.start(.water)`. A landmark of a scenery the user hides is not there.

Nothing gives a blade of grass, a branch of a sea fan or a stem of kelp: an animal cannot hold on to one. It can stay
by a `.nook` or a `.post`, as if it held on, while the grass and the kelp bend round it (`pushOut`). An animal built
on landmarks must also live without any: `checkAdded` puts every swimmer in all six scenes, whatever its `home`.

### `Pen` and `cell`

An animal draws with three things, each in one of its parts, and writes no character itself:

- `pen.surface(a, b, c, part:)`: a triangle of `Vtx` (a point projected with `pen.cam.project`, its light `lum`,
  and three numbers `p` of its own that `cell` reads back): bodies, made of real 3D surfaces;
- `pen.thread(a, b, lumA:lumB:par:part:)`: a line thinner than a character, for a fin ray or a whisker;
- `pen.dot(at, lum:par:part:)`: one cell, for something smaller than a character, such as an eye.

Once everything is drawn, `cell(_ patch:)` chooses each of its cells: `patch.lum` (the light there), `patch.par`
(what the vertices carried), `patch.part`, `patch.rim()` (whether the cell is on its part's outline, and which way
it runs) and `patch.near(dc, dr)`.

## How large it is

Everything is measured in world units, and `size` is across the body on the reef: a fish's length, a crab's shell, a
jellyfish's bell. Take the real animal's size next to the clownfish's, 1.2 for about 10 cm, unless that makes it too
small to draw.

On the screen, at the default character size, a unit at the middle depth of each scene is about this many rows high
(a picture of 1512×982, 62 rows; a column is half as wide as a row is high, so twice as many columns):

| Scene | Rows a unit | The first three there | The scenery |
| --- | --- | --- | --- |
| reef | 26 | fish 1.2, crab 0.28, jellyfish 0.7 | the picture 2.35 high; anemone mound 0.31, its arms 0.7–1.2; sea fans 0.42–0.66 |
| aquarium | 42 | fish 0.52, crab 0.28, jellyfish 0.36 | the picture 1.5 high, the water 1.0 deep; grass up to 1.0; clam 0.33 across |
| kelp forest | 18 | fish 1.2, jellyfish 0.7 | the picture 3.4 high, the kelp taller than it |
| surface | 16 | manta ray 1.6 | seen from below, at the usual tilt of 35°: 16 rows a unit in the middle of the room; nearer the top of the picture, where the animals are overhead, up to 22, at the far end of the room about 10 |
| `.stage` close up | 53 | crab 0.28 | the picture 1.2 high |
| `.water` close up | 33 | jellyfish 0.7 | the picture 1.9 high, its bottom 0.2–0.3 over the sand |

At the front of the room it is up to a third more, at the back up to a third less. A screen has at least 60 rows at
the default character size, more when it is tall; half the character size doubles them. A fish of 1.2 on the reef is
thus about 60 columns long, a crab about 15 columns across.

In the tank everyone is 0.52/1.2 of their reef size, a fish 0.52, unless the species' `sizes` gives another: the crab
keeps 0.28 there, the jellyfish takes 0.36. Give `sizes: [.aquarium: …]` when your animal would come out too small.

"At least 2 to 3 characters thick" means at the size `size` and `sizes` give it, at the default character size, in
the scene it is in. A row is twice as high as a column is wide: on the reef a part that runs level must be about
2/26 = 0.08 units thick to cover two rows, one that stands upright 2/52 = 0.04 to cover two columns.

## What the others do about it

They see it only through its `Body`, and do this:

- The fish turns aside from any swimmer lighter than itself (`heft` under 1) that is within about 1.2 of its size
  ahead of it, and does not go where one of them is. A swimmer of `heft` 1 or more it does not avoid.
- The crab watches the nearest swimmer larger than itself (`size` over its width, 0.28). When the middle or an end of
  that one's trunk comes within 0.75 × (that one's size / 1.2) of it, the crab rears, claws up, for 2.5 to 4 s, then
  stays calm for 12 to 20 s more: a large animal that keeps low near the crabs keeps them rearing.
- The jellyfish is carried by the water anyone else drags along, within about half a unit of them.
- When two run into each other, the scene pushes them apart, the lighter one the further, by `heft`: a fish 1, a crab
  3, a jellyfish 0.4.
- The anemone's arms, the grass and the kelp bend out of its way through its `pushOut`.

So `size` and `heft` are behaviour too: a newcomer much larger than a crab sets the crabs off, and one lighter than a
fish has the fish go round it. `checkNewcomersChangeNobody` holds it to doing nothing to the fish and the crabs
before it is within these distances.

## The rules it is held to

`make -C common check` builds the animal with all the others and holds it to these; `make -C common lint` runs first.
The lint reads the code alone: a word in a comment breaks no rule, one in a string does. The check's last lines are
one for each animal added: whether it passes, and if not, the checks whose failures name it and the first of them;
then how many failures name none (the first three or the engine, failing with it there).

| Rule | Where |
| --- | --- |
| It names no picture, scene, place, seabed, troupe or way round the language: `CellBuffer`, `ReefScene`, `Habitat`, `Seabed`, `Troupe`, `.mover`, `Mirror(`, `Unmanaged`, `unsafeBitCast`, `withUnsafe`, `.plot(`, `.stroke(`, `Creatures.with`, `Veteran`, `Commons`, `SwimBounds`, `CrabGround`, anywhere in a word too (`Habitats`) | lint |
| It keeps nothing all of its kind share: no `static var`, no `var` outside its class | lint |
| It names no other species' class, as a whole word: `Fish`, `Crab`, `Jellyfish` (`fish` and `jellyfish` are fine) | lint |
| What it says of itself is whole: key, names, about, `most` 1…9, `parts` 1…64, a size and a heft, knob keys and ranges | `checkSpecies` |
| Its options read back from the settings file, and their keys are new | `checkSpeciesOptions`, `checkSpecies` |
| It gets a block in the options windows, a slider or a popup for every knob | `checkPanel` |
| `--<key> N`, `--no-<key>` and `--set <key>…=…` reach it on every command line | `checkFlags` |
| It changes nothing that was there: the settings, the property list's keys, the site's keys | `checkGolden` |
| In all six scenes, its home or not (a walker only where there is a floor), three of it, spread 0.5: it draws, its colours are numbers, all of it is in the room, one seed gives one run | `checkAdded` |
| No two animals are in one another by more than 0.02, and none is in the clam by more than 0.01 | `checkKeepingApart` |
| Fish and crabs do nothing otherwise before it comes near them | `checkNewcomersChangeNobody` |
| Each of three of it costs at most twice what a jellyfish does | `checkCost` |
| On the reef or in the tank of its home, drawn once more for its shadow, nobody does anything otherwise | `checkShadows` |
| Its object ids are its own, above every place's | `checkIds` |
| Not scattered, its first one begins at the `.start` landmark of its realm | `checkStarts` |
| A number out of all measure it hands the scene stops nothing and reaches nobody (the scene guards every animal) | `checkRogue` |
| It writes only its own cells, nearer than what is there | `checkPen` |

## Looking at it

`make -C common creature NAME=<key>` shows it alone, close up: on sand if it walks, in open water if it swims; a
window on macOS, the terminal elsewhere. Its keys are on its status line: `1`–`9` how many, `-` `=` its size, then a
pair of keys for each of its sliders (`[` `]`, `,` `.`, `;` `'`, `<` `>`, `{` `}`) and one for each of its choices
(`o`, `p`, `k`, `l`, `u`); `r` starts over, `q` quits. It needs a screen or a terminal someone looks at: an agent
that cannot see one takes pictures instead.

`make -C common shots NAME=<key>` writes pictures into `shots/<key>/` (not kept by git): one for each scene of its
`home` with three of it there, and `closeup.png` of it alone, at seed 7, 12 s in, at noon, 1512×982. They are drawn on
the processor with a font of the project's own, so they work on Linux with no window server. `AT=8` takes them 8 s
in, `AT=8,8.5,9` at several moments of one run (to see it move), `HOUR=6` with the scene's clock at 6 in the morning
going on from there (`HOUR=2` for the night), `SEED=3` from another seed, and `ALONE=1` with nobody else in the
scenes of its home; each picture is named for what was given, as `reef-at8-hour6.png`. Together:
`make -C common shots NAME=<key> AT=8 HOUR=6 SEED=3 ALONE=1`.

`make -C common mesh NAME=<key>` shows it before it becomes characters, into `shots/<key>/mesh/`: alone where the
close-up has it, at seed 7, 4, 8 and 12 s in, from the front, its left, behind, above and front left above, at one
distance that holds all of it. Each view is drawn a pixel to a cell, 1000 across, from what its pen was given:
`*-mesh.png` with a hue for each part shaded by `lum`, the triangles' edges dark, threads as lines and dots as discs,
and `*-colour.png` in the colours its `cell` gives, glyphs left out. `*-eye-ascii.png` is the close-up in characters
as the saver draws it, looking where its eye looks and from as far, but the animal in the middle and the ball that holds
all of it 0.9 of the picture's height across, whatever its size: one animal next to another comes out the same size.
`sheet.png` has them all side by side.

## A worked example

A comb jelly: an oval body that drifts from place to place and turns away from anything larger. It passes `make -C
common check` as it is, once `CombJelly.self` is added to `listed` in `All.swift`.

```swift
import Foundation
#if canImport(simd)
import simd
#endif

/// A comb jelly: an oval body that drifts from place to place and keeps away from anything larger that comes near.
final class CombJelly: Creature {
    static let species = Species(
        key: "combjelly", name: "comb jelly", names: "comb jellies",
        about: "The comb jelly: an oval body that drifts about and keeps away from anything larger.",
        realm: .water, home: [.reef, .forest], size: 0.4, most: 9, parts: 1, heft: 0.5,
        knobs: [Species.Knob(key: "speed", title: "Speed", about: "How fast it drifts next to the usual: -0.5 slow, 1 fast.",
                             kind: .amount(-0.5...1))])

    var pos: V3
    private(set) var vel = V3.zero
    private(set) var facing = V3(1, 0, 0)
    var size: Float
    var radius: Float { 0.35 * size }
    var reach: Float { 0.15 * size }
    private let id: Int
    private var dice: RNG
    private var goal: V3
    private var speed: Float = 1

    init(_ birth: Birth) {
        var dice = birth.dice
        let room = birth.world.room
        id = birth.id
        size = birth.size
        pos = room.somewhere(radius: 0.5 * birth.size, &dice)
        goal = room.somewhere(radius: 0.5 * birth.size, &dice)
        self.dice = dice
    }

    func set(_ knob: String, to value: Float) { if knob == "speed" { speed = value } }

    func step(dt: Float, world: World) {
        let room = world.room
        if simd_length(goal - pos) < size { goal = room.somewhere(radius: radius, &dice) }
        var want = norm(goal - pos, facing)
        // anything larger and near: it turns away
        if let o = world.nearest(to: pos, not: id), o.size > size, simd_length(o.pos - pos) < 2 * o.size {
            want = norm(want + norm(pos - o.pos, V3(0, 1, 0)) * 2, want)
        }
        vel += (want * (0.15 * size / 0.4 * speed) - vel) * min(dt * 1.5, 1)
        // all of its length in view, not only the ball round its middle
        pos = room.fit(pos + (vel + world.current) * dt, radius: radius + reach)
        if simd_length_squared(vel) > 1e-6 { facing = norm(lerp(facing, norm(vel), min(dt * 2, 1)), facing) }
    }

    func pushOut(_ p: V3, margin: Float) -> V3? {
        let d = p - pos, l = simd_length(d), r = 0.5 * size + margin
        guard l < r, l > 1e-5 else { return nil }
        return pos + d * (r / l)
    }

    func draw(_ pen: Pen, world: World) {
        let cam = pen.cam, rings = 8, around = 12
        let up = norm(V3(0, 1, 0) - facing * facing.y, V3(0, 1, 0)), side = simd_cross(facing, up)
        func point(_ i: Int, _ j: Int) -> Vtx {
            let a = Float.pi * Float(i) / Float(rings), b = TAU * Float(j) / Float(around)
            let n = facing * cos(a) + (up * cos(b) + side * sin(b)) * sin(a)
            let s = cam.project(pos + facing * (0.5 * size * cos(a)) + (n - facing * cos(a)) * (0.35 * size))
            let lit = 0.25 + 0.75 * max(0, simd_dot(n, world.light))
            return Vtx(s: s, lum: lit * (0.45 + 0.55 * cam.fog(s.z)), p: V3(Float(j % 3 == 0 ? 1 : 0), 0, 0))
        }
        for i in 0..<rings {
            for j in 0..<around {
                let a = point(i, j), b = point(i + 1, j), c = point(i, j + 1), d = point(i + 1, j + 1)
                pen.surface(a, b, c)
                pen.surface(c, b, d)
            }
        }
    }

    func cell(_ patch: Patch) -> (glyph: UInt8, color: V3) {
        let ramp = Array(".:-=+*#%".utf8), l = patch.lum.isFinite ? clamp01(patch.lum) : 0
        // its eight rows of combs catch the light as a brighter line
        let comb = patch.par.x > 0.5
        return (comb ? ch("|") : ramp[min(Int(l * Float(ramp.count)), ramp.count - 1)],
                (comb ? rgb(150, 230, 255) : rgb(190, 210, 235)) * (0.3 + 0.7 * l))
    }
}
```

It is a start, not a finished animal: a real one moves its parts, splits them into `parts` where one lies over
another, reacts to the others through `World.bodies` and to the day through `World.clock`, and is compared with
photographs of the real animal until it would sit next to the crab and the jellyfish.
