import Foundation
#if canImport(simd)
import simd
#endif

/// An animal for the check alone, whose numbers go wrong once `Rogue.from` seconds have passed, in the ways named in
/// `faults`: it hands the scene values that are not numbers, or are out of all measure, wherever it can. The scene
/// must go on, and no other animal may be shown any of it.
final class Rogue: Creature {
    static let species = Species(key: "rogue", name: "rogue", names: "rogues", about: "A test animal whose numbers go wrong.",
                                 realm: .water, size: 0.5, most: 2, parts: 1, heft: 1)
    /// what of it can go wrong; each in a few ways, which take turns a second each
    static let all = ["color", "lum", "pos", "posget", "vel", "facing", "radius", "reach", "size", "alarm", "stir", "push",
                      "draw", "room"]
    static var faults: Set<String> = []
    static var from: Float = 1
    /// how many bodies it has been shown with a number in them that is not one, or out of all measure
    static var unsound = 0
    private static let wild: [Float] = [.nan, .infinity, 1e30]

    private var at: V3
    private var speed = V3.zero
    private var time: Float = 0
    private var given: Float
    var size: Float {
        get { wrong("size") != nil ? .nan : given }
        set { given = newValue }
    }
    private let oid: UInt16
    private var dice: RNG
    private var goal: V3

    /// which of its ways this goes wrong in now, if it does
    private func wrong(_ what: String, _ ways: Int = 1) -> Int? {
        guard time >= Rogue.from, Rogue.faults.contains(what) else { return nil }
        return Int(time) % ways
    }

    var pos: V3 {
        get { wrong("posget") != nil ? V3(.nan, 0, .nan) : at }
        set { at = newValue }
    }
    var vel: V3 {
        guard let w = wrong("vel", 3) else { return speed }
        return V3(Rogue.wild[w], -Rogue.wild[w], 0)
    }
    var facing: V3 {
        guard let w = wrong("facing", 3) else { return norm(speed, V3(1, 0, 0)) }
        return [V3(.nan, .nan, .nan), .zero, V3(1e30, 1e30, 0)][w]
    }
    var radius: Float {
        guard let w = wrong("radius", 3) else { return 0.4 * size }
        return [.nan, .infinity, -1e30][w]
    }
    var reach: Float { wrong("reach", 2).map { Rogue.wild[$0] } ?? 0.1 * size }
    var alarm: Float { wrong("alarm") != nil ? .nan : 0 }

    init(_ birth: Birth) {
        dice = birth.dice
        given = birth.size
        oid = birth.oid
        at = birth.world.room.somewhere(radius: 0.4 * birth.size, &dice)
        goal = birth.world.room.somewhere(radius: 0.4 * birth.size, &dice)
    }

    private static func sound(_ b: Body) -> Bool {
        let p = b.pos, v = b.vel, f = b.facing
        let measured = [b.size, b.radius, b.reach].allSatisfy { $0 >= 0 && $0 < 100 }
        return abs(p.x) < 100 && abs(p.y) < 100 && abs(p.z) < 100 && simd_length_squared(v) < 1e4
            && simd_length_squared(f) > 0.25 && simd_length_squared(f) < 4 && measured && b.alarm >= 0 && b.alarm <= 1
    }

    func step(dt: Float, world: World) {
        time = world.time
        for b in world.bodies where !Rogue.sound(b) { Rogue.unsound += 1 }
        let room = world.room
        if simd_length(goal - at) < 0.2 { goal = room.somewhere(radius: 0.4 * size, &dice) }
        speed += (norm(goal - at) * 0.3 - speed) * min(dt * 2, 1)
        at = room.fit(at + speed * dt, radius: 0.4 * size)
        if let w = wrong("pos", 3) { at = V3(Rogue.wild[w], -Rogue.wild[w], Rogue.wild[w]) }
        if let w = wrong("stir", 3) {
            world.stir(at: V3(Rogue.wild[w], 0, -Rogue.wild[w]), force: Rogue.wild[w])
            world.stir(at: at, force: .nan)
        }
        if wrong("room") != nil {
            // what the room makes of places and sizes that are none: it must answer, whatever it answers
            var sum = V3.zero
            for v in [Float.nan, .infinity, -.infinity, 1e30, -1e30] {
                sum += room.fit(V3(v, v, v), radius: v) + room.fit(at, radius: v) + room.stand(V3(v, 0, v), radius: v)
                sum.y += room.floor(v, v) + room.ceiling(v) + room.halfWidth(v)
                _ = world.nearest(to: V3(v, v, v), not: -1)
            }
            if sum.x == 42 { speed = .zero }
        }
    }

    func pushOut(_ p: V3, margin: Float) -> V3? {
        if let w = wrong("push", 2) { return w == 0 ? V3(.nan, .nan, .nan) : p + V3(1e30, -1e30, 1e30) }
        let d = p - at, r = 0.4 * size + margin
        let l = simd_length(d)
        return l < r && l > 1e-5 ? at + d * (r / l) : nil
    }

    func draw(_ buf: CellBuffer, _ cam: Camera, world: World) {
        let r = 0.4 * size
        let NS = 8, NT = 10
        var ball = [Vtx]()
        for i in 0...NS {
            let a = Float.pi * Float(i) / Float(NS)
            for j in 0..<NT {
                let b = TAU * Float(j) / Float(NT)
                let n = V3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
                var v = Vtx(s: cam.project(at + n * r), lum: 0.3 + 0.6 * max(0, simd_dot(n, world.light)), p: .zero)
                if (i + j) % 3 == 0 {
                    if let w = wrong("lum", 4) { v.lum = [.nan, j % 2 == 0 ? -0.5 : -1e30, .infinity, 1e30][w] }
                    if wrong("draw") != nil { v.s = V3(.nan, v.s.y, .infinity) }
                }
                ball.append(v)
            }
        }
        for i in 0..<NS {
            for j in 0..<NT {
                let k = (j + 1) % NT
                buf.tri(ball[i * NT + j], ball[(i + 1) * NT + j], ball[i * NT + k], mat: Mat.creature, oid: oid)
                buf.tri(ball[i * NT + k], ball[(i + 1) * NT + j], ball[(i + 1) * NT + k], mat: Mat.creature, oid: oid)
            }
        }
        if wrong("draw") != nil {
            buf.thread(V3(.nan, 3, 1), V3(5, .infinity, 1), mat: Mat.creature, oid: oid, lumA: .nan, lumB: 1, par: .zero)
            buf.stroke(V3(1e30, 3, 1), V3(-1e30, 3, 1), V3(.nan, 1, 1))
            buf.plot(cam.project(at), ch("x"), V3(.nan, .infinity, 0))
        }
    }

    func cell(_ buf: CellBuffer, _ c: Int, _ r: Int) -> (glyph: UInt8, color: V3) {
        if let w = wrong("color", 2) { return (ch("#"), w == 0 ? V3(.nan, 0.5, 0.5) : V3(.infinity, -.infinity, 1e30)) }
        // its ramp is written as an animal's might be: sure that its light is a number from 0 up
        let l = buf.lum[r * buf.cols + c]
        let ramp = Array(".:-=+#".utf8)
        return (ramp[min(Int(pow(l, 0.85) * Float(ramp.count)), ramp.count - 1)], V3(0.9, 0.5, 0.2) * min(l, 1))
    }
}
