# Writing an animal

An animal is one file in `common/Creatures/` and one line in `common/Creatures/All.swift`. The options windows, the
settings file, the command lines, `reefctl` and the site take it from what it says about itself: nothing else is
touched. [ADD_YOUR_CREATURE.md](../ADD_YOUR_CREATURE.md) is the prompt to give an AI agent for the whole job; this
page is what that agent, or you, works from.

## What an animal may use

Everything is in `common/Engine/Creature.swift`, `Pen.swift` and `Room.swift`, and the small helpers of
`common/Engine/Core.swift` (`V3`, `RNG`, `norm`, `lerp`, `smooth`, `clamp01`, `rgb`, `ch`, `TAU`, `Camera`). Nothing
of the scene, the place or another animal's class.

### `Creature`

`final class <Name>: Creature`, with:

| Member | What it is |
| --- | --- |
| `static let species: Species` | what it says about itself (below) |
| `init(_ birth: Birth)` | made once for each one of its kind that may be shown; it lives as long as the scene |
| `var pos: V3`, `vel`, `facing` | where it is, how it goes, a unit vector where its front points |
| `var size: Float` | across its body; the options and the spread set it, so it may change at any time |
| `radius`, `reach` | its trunk: a rod `reach` either side of `pos` along `facing`, `radius` thick (defaults 0.5 × size and 0) |
| `alarm`, `mood` | 0 calm … 1 threatening; a word for what it is doing, for others to read (default 0 and "") |
| `func step(dt:world:)` | 1/60 s of its life |
| `func set(_:to:)` | a knob turned: an amount as 1 + the value, a level as it is, a choice as its word |
| `func wake(world:)` | its kind was just switched on |
| `func shove(_ by:)` | moved out of another or back into the room, after every animal's step (default `pos += by`) |
| `func pushOut(_:margin:)` | where a point inside its body goes to be out of it, or nil: arms, grass and kelp give way by it |
| `func draw(_ pen: Pen, world:)` | draws it, as `pen.cam` sees it |
| `func cell(_ patch: Patch) -> (glyph: UInt8, color: V3)` | the character and colour of each of its cells, once all is drawn |

### `Species` and `Knob`

`key` (3–16 lower-case letters and digits, the stem of its options' keys: `<key>`, `<key>Count`, `<key>Size`,
`<key>Spread`, `<key><Knob>`, `<key><Knob>Spread`), `name`, `names`, `title` (on its box, its name with a capital
unless given), `about` (one sentence, the tooltip and the settings file's comment), `realm` (`.water` or `.floor`),
`home` (which of `.reef`, `.aquarium`, `.forest` it is in until the user says otherwise; it may be empty), `size`
(across its body on the reef), `sizes` (another size in a scene), `most` (1…9), `parts` (1…64: each part gets an
outline of its own where it lies over another), `heft` (how hard it is to push aside: a fish 1, a crab 3, a
jellyfish 0.4), `knobs`, `crowds` (how many in a scene by default, and their spread).

A `Species.Knob` has a `key` (3–12 lower-case letters), a `title`, an `about`, and a kind:

- `.amount(range)`: next to the usual, 0 the usual, shown in percent; the animal is given 1 + the value;
- `.level(range, usual:)`: a value of its own, shown as it is;
- `.choice(words)`: one of the words, the first the default; a popup in the windows.

`step` sets how far one arrow press moves a slider (0.01 unless given). `tool: true` makes a knob the tools' alone:
`make creature` and `reef-render` reach it, but no option, window or flag has it. Every species gets, without
writing anything, its box, a count (1…`most`), a size and a spread, and a spread under every amount and level.

### `Birth` and `World`

`Birth`: `index` (which one of its kind), `id` (its `Body.id`), `dice` (its own `RNG`: use it for everything random,
so one seed always gives one scene), `size`, `world` (the scene as it is when it is made), `kin` (those of its kind
made before it), `scattered` (whether the scene begins with everyone anywhere).

`World`, on each step: `time`, `clock` (the hour and day outside; `night` is 0 by day and 1 at night), `scene`,
`room`, `current` (where the water as a whole goes), `bodies` (every animal in the water as a `Body`), `light` (a
unit vector towards the light), and `stir(at:force:dig:)` to raise silt from the sand, `sound(_:at:force:)` for a
sound, `others(than:)`, `nearest(to:not:where:)`.

A `Body` is how one animal sees another: `species` (a key), `id`, `pos`, `vel`, `facing`, `size`, `radius`,
`reach`, `heft`, `onFloor`, `alarm`, `mood`, and `spine`, `gap(to:)`, `clear(_:margin:)`. An animal tells others
apart by these, never by their species' names.

### `Room`

Where it may be: `hasFloor`, `enclosed` (a tank with glass and a surface), `depth`, `floorDepth`, `eye`,
`floor(x, z)`, `sand(x, z)`, `over(x, z)` (the top of the sand or of the clam), `ceiling(z)`, `halfWidth(z)`,
`walkWidth(z)`, `fit(_:radius:)` (the nearest point where all of it is in view), `stand` and `onFloor` (for walkers),
`somewhere(radius:_:)` and `somewhereOnFloor(_:)` (a place from its dice), and `landmarks(_ kind:)`: `.shelter`
(the anemone), `.nook` (a quiet place to hang in), `.haunt` (a place a walker goes to, `liking` how much), `.post`
(the foot of a sea fan), `.block` (too big to climb: keep `across` from its middle), `.stage`, `.start(realm)`. The
scene itself keeps every animal within the room's hard limits, out of the clam and out of every other animal.

### `Pen` and `cell`

An animal draws with three things, each in one of its parts, and writes no character itself:

- `pen.surface(a, b, c, part:)`: a triangle of `Vtx` (a point projected with `pen.cam.project`, its light `lum`,
  and three numbers `p` of its own that `cell` reads back): bodies, made of real 3D surfaces;
- `pen.thread(a, b, lumA:lumB:par:part:)`: a line thinner than a character, for a fin ray or a whisker;
- `pen.dot(at, lum:par:part:)`: one cell, for something smaller than a character, such as an eye.

Once everything is drawn, `cell(_ patch:)` chooses each of its cells: `patch.lum` (the light there), `patch.par`
(what the vertices carried), `patch.part`, `patch.rim()` (whether the cell is on its part's outline, and which way
it runs) and `patch.near(dc, dr)`.

## The rules it is held to

`make -C common check` builds the animal with all the others and holds it to these; `make -C common lint` runs first.

| Rule | Where |
| --- | --- |
| It names no picture, scene, place, seabed, troupe or way round the language: `CellBuffer`, `ReefScene`, `Habitat`, `Seabed`, `Troupe`, `.mover`, `Mirror(`, `Unmanaged`, `unsafeBitCast`, `withUnsafe`, `.plot(`, `.stroke(`, `Creatures.with` | lint |
| It keeps nothing all of its kind share: no `static var`, no `var` outside its class | lint |
| It names no other species' class | lint |
| What it says of itself is whole: key, names, about, `most` 1…9, `parts` 1…64, a size and a heft, knob keys and ranges | `checkSpecies` |
| Its options read back from the settings file, and their keys are new | `checkSpeciesOptions`, `checkSpecies` |
| It gets a block in the options windows, a slider or a popup for every knob | `checkPanel` |
| `--<key> N`, `--no-<key>` and `--set <key>…=…` reach it on every command line | `checkFlags` |
| It changes nothing that was there: the settings, the property list's keys, the site's keys | `checkGolden` |
| In every scene it can be in, six of it: it draws, its colours are numbers, all of it is in the room, one seed gives one run | `checkAdded` |
| No two animals are in one another by more than 0.02, and none is in the clam by more than 0.01 | `checkKeepingApart` |
| Fish and crabs do nothing otherwise before it comes near them | `checkNewcomersChangeNobody` |
| Each of nine of it costs at most twice what a jellyfish does | `checkCost` |
| Its object ids are its own, above every place's | `checkIds` |
| A number out of all measure it hands the scene stops nothing and reaches nobody (the scene guards every animal) | `checkRogue` |
| It writes only its own cells, nearer than what is there | `checkPen` |

## Looking at it

`make -C common creature NAME=<key>` shows it alone, close up: on sand if it walks, in open water if it swims; a
window on macOS, the terminal elsewhere. Its keys are on its status line: `1`–`9` how many, `-` `=` its size, then a
pair of keys for each of its sliders (`[` `]`, `,` `.`, `;` `'`, `<` `>`, `{` `}`) and one for each of its choices
(`o`, `p`, `k`, `l`, `u`); `r` starts over, `q` quits.

`make -C common shots NAME=<key>` writes pictures into `shots/<key>/` (not kept by git): one for each scene of its
`home` with three of it there, and `closeup.png` of it alone, at seed 7, 1512×982. They are drawn on the processor
with a font of the project's own, so they work on Linux with no window server.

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
        pos = room.fit(pos + (vel + world.current) * dt, radius: radius)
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
