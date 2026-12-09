import Foundation
#if canImport(simd)
import simd
#endif

/// An animal for the check alone: an egg with a tail fin that wanders about, keeps away from others and from those
/// it has met sooner, rests at night and raises silt where it passes low over the sand. It uses every part of what
/// a creature is written against, and is in no scene and no build but the check's.
final class Probe: Creature {
    static let species = Species(
        key: "probe", name: "probe", names: "probes",
        about: "A test animal: an egg with a tail fin that wanders about and keeps out of the way.",
        realm: .water, home: [], size: 0.5, most: 6, parts: 2, heft: 1,
        knobs: [
            Species.Knob(key: "tail", title: "Tail", about: "How long its tail fin is next to the usual: 0 the usual, -0.5 short, 1 long.",
                 kind: .amount(-0.5...1)),
            Species.Knob(key: "gait", title: "Gait", about: "How it goes about: drifting slowly, or in quick darts.",
                 kind: .choice(["drift", "dart"])),
            Species.Knob(key: "shade", title: "Shade", about: "How dark its skin is: 0 pale, 0.5 the usual, 1 dark.",
                 kind: .level(0...1, usual: 0.5)),
        ])
    static let ramp: [UInt8] = Array(".:-=+*#%@".utf8)
    static let skin = rgb(250, 214, 110)
    static let fin = rgb(110, 214, 236)

    var pos: V3
    private(set) var vel = V3.zero
    private(set) var facing = V3(1, 0, 0)
    var size: Float
    private(set) var mood = "drift"
    private let id: Int
    private let oid: UInt16
    private var dice: RNG
    private var tail: Float = 1
    private var gait = "drift"
    private var goal: V3
    private var goalLeft: Float
    /// whom it has come too close to before: it keeps further from them
    private var met: Set<Int> = []
    private var fleeing: Float = 0
    private var beat: Float
    private var shade: Float = 0.5
    /// for the check: how often it has been woken, what it was told when it was made, how far any other's body it
    /// was shown has been from where that animal was, and how many such bodies it has been shown
    private(set) var wakes = 0
    let kin: [Creature]
    let bornScattered: Bool
    private(set) var lag: Float = 0
    private(set) var othersSeen = 0

    var radius: Float { 0.3 * size }
    var reach: Float { 0.2 * size }

    init(_ birth: Birth) {
        var dice = birth.dice
        let r = 0.3 * birth.size
        id = birth.id
        oid = birth.oid
        size = birth.size
        pos = birth.world.room.somewhere(radius: r, &dice)
        goal = birth.world.room.somewhere(radius: r, &dice)
        goalLeft = dice.range(4, 10)
        beat = dice.range(0, TAU)
        self.dice = dice
        kin = birth.kin
        bornScattered = birth.scattered
    }

    func set(_ knob: String, to value: Float) {
        if knob == "tail" { tail = value }
        if knob == "shade" { shade = value }
    }

    func wake(world: World) { wakes += 1 }

    func set(_ knob: String, to word: String) { if knob == "gait" { gait = word } }

    func step(dt: Float, world: World) {
        for b in world.bodies where b.species != Probe.species.key {
            lag = max(lag, simd_length(b.pos - b.mover.pos))
            othersSeen += 1
        }
        let room = world.room
        let night = world.clock.night
        let darting = gait == "dart"
        beat += dt * (darting ? 9 : 5) * (1 - 0.6 * night)
        goalLeft -= dt
        fleeing = max(fleeing - dt, 0)
        if goalLeft <= 0 || simd_length(goal - pos) < radius {
            goal = room.somewhere(radius: radius, &dice)
            goalLeft = dice.range(4, 10)
        }
        var want = norm(goal - pos, facing)
        if let o = world.nearest(to: pos, not: id) {
            let gap = simd_length(o.pos - pos) - o.radius - o.reach - radius - reach
            let known = met.contains(o.id)
            let wary = ((known ? 4 : 2.5) + 2 * o.alarm) * radius
            if gap < wary {
                met.insert(o.id)
                fleeing = known ? 1.2 : 0.7
                let away = norm(pos - o.pos, V3(0, 1, 0))
                want = norm(want * 0.3 + away, away)
            }
        }
        var speed: Float = darting ? 0.5 : 0.22
        if fleeing > 0 { speed *= 1.8 }
        speed *= size / 0.5 * (1 - 0.7 * night)
        let ease = min(dt * (fleeing > 0 ? 4 : 1.5), 1)
        vel += (want * speed - vel) * ease
        pos = room.fit(pos + (vel + world.current) * dt, radius: radius)
        if simd_length_squared(vel) > 1e-6 {
            facing = norm(lerp(facing, norm(vel), min(dt * 3, 1)), facing)
        }
        mood = fleeing > 0 ? "dart" : (night > 0.5 ? "rest" : gait)
        // low over the sand, it raises a little of it now and then
        let low = pos.y - room.floor(pos.x, pos.z) < 2 * radius
        if room.hasFloor && low && dice.uni() < dt * 3 {
            world.stir(at: pos, force: 0.3 * min(simd_length(vel) / max(speed, 1e-3), 1))
        }
    }

    private func frame() -> (f: V3, u: V3, s: V3) {
        let f = facing
        let u = norm(V3(0, 1, 0) - f * f.y, V3(1, 0, 0))
        return (f, u, simd_cross(f, u))
    }

    func pushOut(_ p: V3, margin: Float) -> V3? {
        let (f, u, s) = frame()
        let d = p - pos
        let lx = simd_dot(d, f), ly = simd_dot(d, u), lz = simd_dot(d, s)
        let a = 0.5 * size + margin, b = 0.3 * size + margin
        let q = (lx * lx) / (a * a) + (ly * ly + lz * lz) / (b * b)
        if q >= 1 || q < 1e-6 { return nil }
        let k = 1 / q.squareRoot()
        return pos + f * (lx * k) + u * (ly * k) + s * (lz * k)
    }

    private func vertex(_ p: V3, _ n: V3, _ cam: Camera, _ world: World) -> Vtx {
        let sp = cam.project(p)
        let toCam = norm(cam.pos - p)
        let lit = 0.25 + 0.6 * max(0, simd_dot(n, world.light)) + 0.15 * max(0, simd_dot(n, toCam))
        return Vtx(s: sp, lum: min(lit, 1) * (0.45 + 0.55 * cam.fog(sp.z)), p: .zero)
    }

    func draw(_ buf: CellBuffer, _ cam: Camera, world: World) {
        let (f, u, s) = frame()
        let a = 0.5 * size, b = 0.3 * size
        let NS = 10, NT = 12
        var body = [Vtx]()
        for i in 0...NS {
            let along = -1 + 2 * Float(i) / Float(NS)
            let ring = max(1 - along * along, 0).squareRoot()
            for j in 0..<NT {
                let th = TAU * Float(j) / Float(NT)
                let out = u * cos(th) + s * sin(th)
                let p = pos + f * (a * along) + out * (b * ring)
                let n = norm(f * (along / a) + out * (ring / b), f)
                body.append(vertex(p, n, cam, world))
            }
        }
        for i in 0..<NS {
            for j in 0..<NT {
                let jb = (j + 1) % NT
                let v0 = body[i * NT + j], v1 = body[(i + 1) * NT + j]
                let v2 = body[i * NT + jb], v3 = body[(i + 1) * NT + jb]
                buf.tri(v0, v1, v2, mat: Mat.creature, oid: oid)
                buf.tri(v2, v1, v3, mat: Mat.creature, oid: oid)
            }
        }

        // the fin: a flat sheet behind it that sways from side to side
        let sway = 0.35 * sin(beat)
        let back = norm(f * -cos(sway) + s * sin(sway), -f)
        let root = pos - f * (0.85 * a)
        let length = 0.45 * size * tail
        let n = simd_cross(back, u)
        let lit = vertex(root, n, cam, world).lum
        let lit2 = vertex(root, -n, cam, world).lum
        let NL = 4, NH = 3
        var sheet = [Vtx]()
        for i in 0...NL {
            let along = Float(i) / Float(NL)
            let height = 0.08 * size + 0.25 * size * tail * along
            for j in 0...NH {
                let across = -1 + 2 * Float(j) / Float(NH)
                let p = root + back * (length * along) + u * (height * across)
                var v = vertex(p, n, cam, world)
                v.lum = max(lit, lit2) * (0.8 + 0.2 * along)
                sheet.append(v)
            }
        }
        for i in 0..<NL {
            for j in 0..<NH {
                let w = NH + 1
                let v0 = sheet[i * w + j], v1 = sheet[(i + 1) * w + j]
                let v2 = sheet[i * w + j + 1], v3 = sheet[(i + 1) * w + j + 1]
                buf.tri(v0, v1, v2, mat: Mat.creature, oid: oid + 1)
                buf.tri(v2, v1, v3, mat: Mat.creature, oid: oid + 1)
            }
        }
    }

    func cell(_ buf: CellBuffer, _ c: Int, _ r: Int) -> (glyph: UInt8, color: V3) {
        let i = r * buf.cols + c
        let l = buf.lum[i].isFinite ? clamp01(buf.lum[i]) : 0
        let isFin = buf.oid[i] != oid
        let base = (isFin ? Probe.fin : Probe.skin) * (1.5 - shade)
        let e = buf.rim(c, r)
        if e.edge { return (rimGlyph(e.gx, e.gy, round: !isFin), base * (0.35 + 0.55 * l)) }
        let k = min(Int(l * Float(Probe.ramp.count)), Probe.ramp.count - 1)
        return (Probe.ramp[k], base * (0.4 + 0.6 * l))
    }
}
