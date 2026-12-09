// The checks of the light: what casts a shadow, where it falls, how dark and how large it is, and that making it
// changes nothing that anyone does.
import Foundation
#if canImport(simd)
import simd
#endif

/// An animal for the check alone: a ball that stays wherever `Ball.at` says, as high over the floor as `Ball.over`.
final class Ball: Creature {
    static let species = Species(key: "ball", name: "ball", names: "balls", about: "A test animal: a ball that stays where it is put.",
                                 realm: .water, size: 0.3, most: 1, parts: 1)
    static var at = V3(0, 0, 1.1)
    /// how far its lowest point is over the sand under it
    static var over: Float = 0.02

    var pos: V3
    let vel = V3.zero
    let facing = V3(1, 0, 0)
    var size: Float
    private let oid: UInt16
    private let room: Room

    init(_ birth: Birth) {
        size = birth.size
        oid = birth.oid
        room = birth.world.room
        pos = Ball.at
        put()
    }

    private func put() {
        let floor = room.floor(Ball.at.x, Ball.at.z)
        pos = V3(Ball.at.x, floor + radius + Ball.over, Ball.at.z)
    }

    func wake(world: World) { put() }
    func step(dt: Float, world: World) { put() }
    func shove(_ by: V3) {}

    func pushOut(_ p: V3, margin: Float) -> V3? {
        let d = p - pos, l = simd_length(d), r = radius + margin
        return l < r && l > 1e-5 ? pos + d * (r / l) : nil
    }

    func draw(_ buf: CellBuffer, _ cam: Camera, world: World) {
        let NS = 12, NT = 16
        var ball = [Vtx]()
        for i in 0...NS {
            let a = Float.pi * Float(i) / Float(NS)
            for j in 0..<NT {
                let b = TAU * Float(j) / Float(NT)
                let n = V3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
                ball.append(Vtx(s: cam.project(pos + n * radius), lum: 0.3 + 0.6 * max(0, simd_dot(n, world.light)), p: .zero))
            }
        }
        for i in 0..<NS {
            for j in 0..<NT {
                let k = (j + 1) % NT
                buf.tri(ball[i * NT + j], ball[(i + 1) * NT + j], ball[i * NT + k], mat: Mat.creature, oid: oid)
                buf.tri(ball[i * NT + k], ball[(i + 1) * NT + j], ball[(i + 1) * NT + k], mat: Mat.creature, oid: oid)
            }
        }
    }

    func cell(_ buf: CellBuffer, _ c: Int, _ r: Int) -> (glyph: UInt8, color: V3) {
        (ch("o"), V3(0.8, 0.8, 0.8) * (0.4 + 0.6 * clamp01(buf.lum[r * buf.cols + c])))
    }
}

/// The bare sand close up with the ball alone, or nobody, drawn once after a second.
private func ballScene(_ on: Bool) -> ReefScene {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: .stage,
                          density: layout.density)
    scene.showHUD = false
    var o = SceneOptions(fish: false, crab: false, jelly: false)
    var b = SpeciesOptions()
    b.on = on
    o.set(b, for: Ball.species)
    o.apply(to: scene)
    for _ in 0..<60 { scene.advance(1 / 60) }
    scene.render()
    return scene
}

/// How the sand cells of two frames differ: how many are darker and how many lighter in the second. Sand that has
/// gone dark enough to show the water behind it is darker.
private func sandChange(_ before: ReefScene, _ after: ReefScene) -> (darker: Int, lighter: Int, other: Int) {
    func light(_ s: ReefScene, _ i: Int) -> Int {
        let g = s.cells[i * 4 + 3] + 32
        guard g == ch(".") || g == ch(":") else { return 0 }
        // a colon is the brighter grain
        return 2 * (Int(s.cells[i * 4]) + Int(s.cells[i * 4 + 1]) + Int(s.cells[i * 4 + 2])) + (g == ch(":") ? 1 : 0)
    }
    var darker = 0, lighter = 0, other = 0
    for i in 0..<before.buf.count {
        let m = before.buf.mat[i]
        guard after.buf.mat[i] == m, before.cells[i * 4 ..< i * 4 + 4] != after.cells[i * 4 ..< i * 4 + 4] else { continue }
        guard m == Mat.sand else { other += 1; continue }
        if light(after, i) < light(before, i) { darker += 1 } else { lighter += 1 }
    }
    return (darker, lighter, other)
}

/// The shadow on the floor round a point: the middle of its core, where it is at least four fifths as dark as at its
/// darkest, and how much of it there is, as an area under full shadow and as the area at least half dark.
private func shadowOnFloor(_ scene: ReefScene, around c: V3, span: Float, step: Float) -> (core: V3, area: Float, half: Float) {
    var all: [(p: V3, dark: Float)] = []
    let n = Int(span / step)
    for j in -n...n {
        for i in -n...n {
            let x = c.x + Float(i) * step, z = c.z + Float(j) * step
            let p = V3(x, scene.place.seabed.height(x, z), z)
            all.append((p, 1 - scene.shadows.reaches(p)))
        }
    }
    let darkest = all.map(\.dark).max() ?? 0
    var sum: Float = 0, half: Float = 0, core: Float = 0, at = V3.zero
    for a in all {
        sum += a.dark
        if a.dark > 0.5 { half += 1 }
        if a.dark >= 0.8 * darkest && darkest > 0 {
            core += a.dark
            at += a.p * a.dark
        }
    }
    return (core > 0 ? at / core : c, sum * step * step, half * step * step)
}

/// The shadows: a ball low over bare sand darkens the sand under it, on the side away from the light by as much as
/// its height gives, and nothing else; high in the water it changes no cell; a crab's shadow is about as large as
/// the crab seen from the light; a frame drawn twice is the same; and drawing between steps changes no step.
/// Returns how far the middle of the ball's shadow was from where the light puts it.
func checkShadows() -> Float {
    let bare = ballScene(false)
    let light = bare.shadows.light
    expect(abs(simd_length(light.toward) - 1) < 1e-4 && light.toward.y > 0.5, "the light of the reef comes from \(light.toward)")

    // low: the sand under it darker, nothing else changed
    Ball.over = 0.02
    let low = ballScene(true)
    guard let ball = low.troupe(Ball.species.key)?.active.first else {
        expect(false, "the ball is not in the water")
        return .infinity
    }
    let near = sandChange(bare, low)
    expect(near.darker > 20 && near.lighter == 0 && near.other == 0,
           "the ball low over the sand made \(near.darker) sand cells darker, \(near.lighter) lighter and changed \(near.other) others")
    expect(low.shadows.reaches(V3(ball.pos.x, low.place.seabed.height(ball.pos.x, ball.pos.z), ball.pos.z)) < 0.25,
           "the sand right under the ball is lit")

    // a little higher: the middle of its shadow away from the light by as much as its height gives
    Ball.over = 0.2
    let mid = ballScene(true)
    guard let lifted = mid.troupe(Ball.species.key)?.active.first else { return .infinity }
    let floor = mid.place.seabed.height(lifted.pos.x, lifted.pos.z)
    let h = lifted.pos.y - floor
    let expected = V3(lifted.pos.x, floor, lifted.pos.z) - V3(light.toward.x, 0, light.toward.z) * (h / light.toward.y)
    let seen = shadowOnFloor(mid, around: lifted.pos, span: 0.8, step: 0.01)
    let off = simd_length(V3(seen.core.x - expected.x, 0, seen.core.z - expected.z))
    let away = V3(expected.x - lifted.pos.x, 0, expected.z - lifted.pos.z), shift = simd_length(away)
    // the light the water scatters comes from all over above and darkens straight under it: the core lies a little short
    let gone = simd_dot(V3(seen.core.x - lifted.pos.x, 0, seen.core.z - lifted.pos.z), away) / max(shift * shift, 1e-6)
    expect(gone > 0.6 && off < 0.35 * shift,
           "the core of the ball's shadow lies \(off) from where the light puts it, \(shift) from under the ball")
    if arguments.contains("--verbose") { print("ball \(h) over the sand: its shadow's core \(off) from where the light puts it, \(shift) from under it") }

    // high in the water: not a cell changed, nothing drawn for the light
    Ball.over = 1.5
    let high = ballScene(true)
    let far = sandChange(bare, high)
    expect(far.darker + far.lighter + far.other == 0, "the ball high in the water changed \(far.darker + far.lighter) sand cells")
    expect(high.shadows.covered == 0, "the ball high in the water was drawn for the light")

    // a crab's shadow is about as large as the crab seen from the light
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    let stage = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: .stage, density: layout.density)
    stage.showHUD = false
    SceneOptions(fish: false, crab: true, jelly: false).apply(to: stage)
    for _ in 0..<120 { stage.advance(1 / 60) }
    stage.render()
    if let crab = stage.troupe(Crab.species.key)?.active.first {
        let grain = stage.shadows.light.grain
        let body = Float(stage.shadows.covered) * grain * grain
        let shade = shadowOnFloor(stage, around: crab.pos, span: 0.7, step: 0.005)
        let ratio = shade.half * stage.shadows.light.toward.y / max(body, 1e-6)
        expect(ratio > 0.6 && ratio < 1.4, "the crab's half-dark shadow is \(ratio) times the crab seen from the light")
        if arguments.contains("--verbose") { print("crab: body \(body) from the light, shadow half dark \(shade.half), in all \(shade.area)") }
    } else {
        expect(false, "the stage has no crab")
    }

    // twice in a row the same; drawn between steps or not, the same steps
    for kind in [SceneKind.reef, .aquarium] {
        func make() -> ReefScene {
            let s = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 1234, kind: kind,
                              density: layout.density, scattered: true)
            s.showHUD = false
            var o = kind.defaults
            o.fish = true; o.crab = true; o.jelly = true
            o.fishCount = 5; o.crabCount = 5; o.jellyCount = 5
            o.lowest = 0
            var p = SpeciesOptions()
            p.on = true
            p.count = 6
            o.set(p, for: Probe.species)
            o.apply(to: s)
            return s
        }
        let drawn = make(), not = make()
        var shaded = 0
        for _ in 0..<240 {
            drawn.advance(1 / 60)
            not.advance(1 / 60)
            drawn.render()
            if drawn.shadows.covered > 0 { shaded += 1 }
        }
        expect(shaded > 200, "\(kind): only \(shaded) frames of 240 had anyone casting a shadow")
        let once = (drawn.cells, drawn.glow, drawn.backdrop)
        drawn.render()
        expect(once.0 == drawn.cells && once.1 == drawn.glow && once.2 == drawn.backdrop, "\(kind): a frame drawn twice differs")
        for (a, b) in zip(drawn.troupes, not.troupes) {
            for (i, (x, y)) in zip(a.animals, b.animals).enumerated() {
                expect(x.pos == y.pos && x.facing == y.facing && x.vel == y.vel,
                       "\(kind): \(a.species.key) \(i) went elsewhere for being drawn: \(x.pos) and \(y.pos)")
            }
        }
        not.render()
        expect(drawn.cells == not.cells, "\(kind): the frame after 240 steps drawn each time differs from the one drawn once")
    }
    return off
}

/// What stands in a place keeps the light from the floor: worked out the first time it is drawn and the same however
/// often, or however late, that is; on the reef the sand under the anemone's arms darker than sand far from everything,
/// in the tank the sand just past a stone on the side away from the lamp darker than just before it on the lamp's side;
/// and nothing that steps sees any of it. Returns how much of the light the sand round the anemone gets, and how much
/// more the lit side of a stone gets than its far side.
func checkFloorShade() -> (pool: Float, lee: Float) {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    func make(_ kind: SceneKind, seed: UInt64 = 7) -> ReefScene {
        let s = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                          density: layout.density, scattered: true)
        s.showHUD = false
        kind.defaults.apply(to: s)
        return s
    }

    // the reef: a dark pool round the anemone, open sand far off as lit as it was
    let reef = make(.reef)
    guard let place = reef.place as? Reef else { fatalError("the reef is not a Reef") }
    let ring = (0..<64).map { k -> Float in
        let a = Float(k) / 64 * TAU
        return place.shade.at(place.anemone.rx * 1.15 * cos(a), place.anemone.rz * 1.15 * sin(a))
    }
    let pool = ring.reduce(0, +) / Float(ring.count)
    expect(pool < 0.6 && place.shade.at(3.8, 2.4) == 1 && place.shade.at(-3.8, -2.4) == 1,
           "the sand round the anemone keeps \(pool) of the light, open sand \(place.shade.at(3.8, 2.4))")
    expect(place.bake().lit == place.shade.lit, "the reef's shade worked out twice differs")
    for kind in [SceneKind.stage, .water] {
        guard let bare = make(kind).place as? Reef else { continue }
        expect(bare.shade.lit.isEmpty, "\(kind): nothing stands there, yet its floor has a shade")
    }

    // the tank: past a stone on the side away from the lamp darker than before it, for the largest stone off to a side
    let tank = make(.aquarium)
    guard let box = tank.place as? Aquarium else { fatalError("the tank is not an Aquarium") }
    let bed = tank.place.seabed, lamp = tank.place.light.at
    var cells: [UInt8: [V3]] = [:]
    for j in 0..<240 {
        for i in 0..<400 {
            let x = -2 + Float(i) * 0.01, z = -1.2 + Float(j) * 0.01
            let k = bed.stone(x, z)
            if k != 0 { cells[k, default: []].append(V3(x, 0, z)) }
        }
    }
    var lee: Float = -1
    for (k, pts) in cells.sorted(by: { $0.value.count > $1.value.count }) {
        let c = pts.reduce(V3.zero, +) / Float(pts.count)
        guard simd_length(V3(c.x - lamp.x, 0, c.z - lamp.z)) > 0.6 else { continue }
        let away = norm(V3(c.x - lamp.x, 0, c.z - lamp.z), V3(1, 0, 0))
        var t: Float = 0, u: Float = 0
        while bed.stone(c.x + away.x * t, c.z + away.z * t) == k && t < 2 { t += 0.005 }
        while bed.stone(c.x - away.x * u, c.z - away.z * u) == k && u < 2 { u += 0.005 }
        let beyond = c + away * (t + 0.02), before = c - away * (u + 0.02)
        guard bed.stone(beyond.x, beyond.z) == 0, bed.stone(before.x, before.z) == 0,
              box.shade.covers(beyond.x, beyond.z), box.shade.covers(before.x, before.z) else { continue }
        lee = box.shade.at(before.x, before.z) - box.shade.at(beyond.x, beyond.z)
        break
    }
    expect(lee > 0.3, "past a stone, away from the lamp, the sand keeps only \(lee) less of the light than before it")
    expect(box.bake().lit == box.shade.lit, "the tank's shade worked out twice differs")

    // drawn every frame from the first, or first drawn late: the same shade, the same picture, the same arms
    for kind in [SceneKind.reef, .aquarium] {
        let early = make(kind, seed: 1234), late = make(kind, seed: 1234)
        for _ in 0..<150 {
            early.advance(1 / 30)
            late.advance(1 / 30)
            early.render()
        }
        late.render()
        expect(early.cells == late.cells && early.glow == late.glow, "\(kind): a frame differs for the frames drawn before it")
        if let a = early.place as? Reef, let b = late.place as? Reef {
            expect(a.shade.lit == b.shade.lit, "reef: the shade differs for when it was worked out")
            expect(zip(a.anemone.arms, b.anemone.arms).allSatisfy { $0.pos == $1.pos && $0.bend == $1.bend },
                   "reef: the anemone's arms moved otherwise for being drawn for the light")
        }
        if let a = early.place as? Aquarium, let b = late.place as? Aquarium {
            expect(a.shade.lit == b.shade.lit, "aquarium: the shade differs for when it was worked out")
        }
    }
    if arguments.contains("--verbose") { print("floor shade: round the anemone \(pool), a stone's two sides \(lee) apart") }
    return (pool, lee)
}
