import Foundation
#if canImport(simd)
import simd
#endif

/// Open water seen from its floor: the eye lies on the sand and looks straight up. Whoever swims passes over it, and
/// over them is the surface: the sky and the sun seen through its waves, and the sun's light coming down in rays.
final class Surface: Habitat {
    static let place = Place(
        key: "surface", title: "Surface",
        about: "Open water seen from its floor, looking up: the sun through the waves, its light coming down in rays.",
        hasFloor: false,
        knobs: [
            Place.Knob(key: "tilt", title: "Camera angle",
                       about: "How far from straight up the eye looks: at 0° it lies on its back under the surface.",
                       range: 0...55, usual: 35, step: 1, unit: .degrees),
            Place.Knob(key: "sun", title: "Sun from zenith",
                       about: "How far from straight overhead the sun stands in the sky.",
                       range: 0...70, usual: 30, step: 1, unit: .degrees),
            Place.Knob(key: "waves", title: "Waves",
                       about: "How rough the sea is next to the usual: at the least it is all but flat.",
                       range: -1...2, usual: 0, step: 0.05, unit: .percent),
        ])
    let seabed: Seabed
    var cam = Camera()
    var firstEye = Camera()
    var flight = Flight()
    var movers: [Mover] = []
    /// the floor is behind the eye
    let walkable = false
    let water = (top: V3(0.008, 0.044, 0.092), deep: V3(0.005, 0.030, 0.070))
    /// the sun as it is under the water, its rays bent towards straight down
    let light: Light

    /// One train of waves on the surface: how many radians a unit across and a unit of depth, how fast it runs, how
    /// steep it is each way, how much it humps the surface, and where in its run it began.
    private struct Wave {
        var kx: Float, kz: Float
        var speed: Float
        var sx: Float, sz: Float
        var hump: Float
        var phase: Float
    }

    private struct Speck { var p: V3; var ph: Float; var sp: Float }

    private let grid: Grid
    /// the eye at rest, and how far over it the lowest and the highest of the animals swim, and the surface lies
    private let eye: V3
    private static let low: Float = 3.6, high: Float = 6.0, top: Float = 8.4
    /// the height the room is measured at: what is lower may be out of the picture at its edges
    private static let middle: Float = low + 0.25 * (high - low)
    /// how far the picture goes to either side and up or down, a unit over the eye
    private let tanH: Float, tanV: Float
    private let waves: [Wave]
    /// the way to the sun over the water, where its rays have not been bent yet
    private let sunAir: V3
    /// water to air
    private static let eta: Float = 1.333
    private var specks: [Speck] = []
    /// the light that comes through the surface at each cell, worked out once a frame
    private var shine: [Float]
    /// and how the surface is bent there: over 0 a hump, which gathers the light under it, under 0 a hollow
    private var bent: [Float]
    /// how much of the waves' slope the picture of the sky is bent by: in full, a calm sea already pulls the sun into
    /// streaks from one side of the picture to the other
    private static let lens: Float = 0.62
    /// where in the picture the sun stands, in cells, and how far the surface is from the eye
    private var sun = SIMD2<Float>.zero
    private var away: Float = 1
    /// what the rays of this place are told apart from another's by
    private let rayed: Float

    init(grid: Grid, seed: UInt64, rng: inout RNG) {
        self.grid = grid
        let aspect = grid.aspect
        var across: Float = aspect >= 1 ? 0.46 * aspect : 0.46
        // on a very wide screen the sides would be pulled out of shape
        across = min(across, 1.05)
        tanH = across
        tanV = across / aspect
        // not under the middle of the world: an animal that measures by the eye's depth is given one
        eye = V3(0, 0, 3)
        seabed = Seabed(x: -24...24, z: -21...27, cell: 1) { _, _ in (-0.25, 0) }
        shine = [Float](repeating: 0, count: grid.cols * grid.rows)
        bent = shine

        cam.pos = eye
        cam.right = V3(1, 0, 0)
        cam.up = V3(0, 0, 1)
        cam.fwd = V3(0, 1, 0)
        cam.aspect = grid.cellAspect
        cam.focal = Float(grid.rows) / (2 * tanV)
        cam.cx = Float(grid.cols) / 2
        cam.cy = Float(grid.rows) / 2
        cam.hazeFrom = 4.8

        // the sun stands in the upper half of the picture, to one side of its middle or the other
        let sx = clampf(rng.range(0.12, 0.42) * tanH, 0, 0.36) * (rng.uni() < 0.5 ? -1 : 1)
        let sz = clampf(rng.range(0.2, 0.55) * tanV, 0, 0.3)
        let under = norm(V3(sx, 1, sz))
        light = Light(sun: under)
        let flat = norm(V3(sx, 0, sz), V3(1, 0, 0))
        let sinAir = min(Surface.eta * (1 - under.y * under.y).squareRoot(), 0.98)
        sunAir = flat * sinAir + V3(0, (1 - sinAir * sinAir).squareRoot(), 0)

        // a swell that runs with the wind, and the chop on it, which runs every way
        let wind = rng.range(0, TAU)
        let lengths: [Float] = [5.6, 3.8, 2.6, 1.8, 1.25, 0.9, 0.62]
        let steep: [Float] = [0.07, 0.085, 0.09, 0.085, 0.075, 0.06, 0.05]
        // the humps are those of the longer waves: the short ones would break their edges into crumbs
        let humps: [Float] = [0.5, 0.8, 1, 0.9, 0.45, 0.12, 0]
        var sum: Float = 0
        for k in lengths.indices { sum += pow(steep[k] * TAU / lengths[k] * humps[k], 2) / 2 }
        var all: [Wave] = []
        for (k, length) in lengths.enumerated() {
            let a = k < 2 ? wind + rng.range(-0.8, 0.8) : rng.range(0, TAU), n = TAU / length
            all.append(Wave(kx: n * cos(a), kz: n * sin(a), speed: (0.3 * n).squareRoot(), sx: steep[k] * cos(a),
                            sz: steep[k] * sin(a), hump: steep[k] * n * humps[k] / sum.squareRoot(), phase: rng.range(0, TAU)))
        }
        waves = all
        rayed = rng.range(0, 64)

        let wide = tanH * Surface.top + 1, deep = tanV * Surface.top + 1
        for _ in 0..<Int(clampf(9 * wide * deep, 60, 420)) {
            specks.append(Speck(p: V3(rng.range(-wide, wide), rng.range(1.1, Surface.top - 0.4), eye.z + rng.range(-deep, deep)),
                                ph: rng.range(0, TAU), sp: rng.range(0.4, 1.6)))
        }
        look(0)
    }

    func current(_ t: Float) -> V3 { V3(0.01 + 0.006 * sin(t * 0.17), 0, 0.004 * sin(t * 0.11)) }

    private(set) lazy var room: Room = {
        let wide = tanH * Surface.middle, deep = tanV * Surface.middle
        let depth = (eye.z - deep)...(eye.z + deep)
        return Room(hasFloor: false, depth: depth, floorDepth: depth, eye: eye, seabed: seabed, top: eye.y + Surface.high,
                    halfWidth: wide, below: (eye.y + Surface.low, eye.y + Surface.top), walkHalfWidth: wide, walkEye: eye,
                    landmarks: [Landmark(.start(.water), at: V3(0.3 * wide, eye.y + Surface.middle, eye.z))])
    }()

    func step(dt: Float, t: Float, rng: inout RNG) {
        let wide = tanH * Surface.top + 1, deep = tanV * Surface.top + 1
        let drift = current(t)
        for i in specks.indices {
            var p = specks[i].p
            p.x += (drift.x + 0.008 * sin(t * 0.2 + specks[i].ph)) * dt
            p.z += drift.z * dt
            // what is in the water sinks, slowly
            p.y -= (0.012 + 0.006 * sin(t * 0.31 + specks[i].ph * 2)) * dt
            if p.x > wide { p.x -= 2 * wide }
            if p.y < 1.1 { p.y = Surface.top - 0.4 }
            if p.z > eye.z + deep { p.z -= 2 * deep } else if p.z < eye.z - deep { p.z += 2 * deep }
            specks[i].p = p
        }
    }

    /// The eye sways a little on the floor, and flies over it as far as it is asked to.
    func look(_ t: Float) {
        let by = flight.offset(t, perUnit: cam.focal * cam.aspect / Surface.middle, down: .infinity, up: .infinity)
        cam.pos = eye + cam.right * (0.22 * sin(t * 0.045) + by.x) + cam.up * (0.16 * sin(t * 0.037) + by.y)
    }

    func draw(_ buf: CellBuffer, t: Float, cast: (CellBuffer, Camera) -> Void, silt: (Camera) -> Void) {
        away = eye.y + Surface.top - cam.pos.y
        let s = cam.project(cam.pos + light.toward * 1000)
        sun = SIMD2(s.x, s.y)
        lightUp(t)
        cast(buf, cam)
        let pale = rgb(150, 214, 236)
        for s in specks {
            let p = cam.project(s.p)
            if p.z < 0.9 { continue }
            let w = 0.5 + 0.5 * sin(t * s.sp + s.ph)
            let b = (0.25 + 0.75 * w * w) * (0.35 + 0.65 * cam.fog(p.z))
            buf.plot(p, b < 0.6 ? ch(".") : (b < 0.86 ? ch(":") : ch("+")), pale * (0.6 * b))
        }
    }

    // MARK: the surface

    /// The light that comes down through the surface to the eye, for every cell: the ray of each cell goes up to the
    /// surface, is bent by the wave it meets there, and what it then points at is what the cell shows: the sky, the
    /// glare round the sun, or the sun itself. Where the wave is too steep for it to leave the water, the deep.
    private func lightUp(_ t: Float) {
        let cols = grid.cols, rows = grid.rows, n = waves.count
        let du = 1 / (cam.focal * cam.aspect), dv = 1 / cam.focal
        // a wave's run goes on by the same angle from each column to the next: it is turned, not worked out again
        var stepCos = [Float](repeating: 1, count: n), stepSin = [Float](repeating: 0, count: n)
        for (k, w) in waves.enumerated() {
            let a = w.kx * away * du
            stepCos[k] = cos(a)
            stepSin[k] = sin(a)
        }
        var co = [Float](repeating: 0, count: n), si = co
        let x0 = cam.pos.x + away * (0.5 - cam.cx) * du
        for r in 0..<rows {
            let v = (cam.cy - Float(r) - 0.5) * dv
            let z = cam.pos.z + away * v
            for (k, w) in waves.enumerated() {
                let a = w.kx * x0 + w.kz * z - w.speed * t + w.phase
                co[k] = cos(a)
                si[k] = sin(a)
            }
            let row = r * cols
            for c in 0..<cols {
                var hx: Float = 0, hz: Float = 0, hump: Float = 0
                for k in 0..<n {
                    let w = waves[k]
                    hx += w.sx * co[k]
                    hz += w.sz * co[k]
                    hump += w.hump * si[k]
                    let turned = si[k] * stepCos[k] + co[k] * stepSin[k]
                    co[k] = co[k] * stepCos[k] - si[k] * stepSin[k]
                    si[k] = turned
                }
                shine[row + c] = through((Float(c) + 0.5 - cam.cx) * du, v, hx * Surface.lens, hz * Surface.lens)
                bent[row + c] = hump
            }
        }
    }

    /// The light along one ray from the eye, `u` across and `v` up the picture for each unit over it, where the surface
    /// slopes by `hx` and `hz`.
    @inline(__always) private func through(_ u: Float, _ v: Float, _ hx: Float, _ hz: Float) -> Float {
        let long = (1 + u * u + v * v).squareRoot()
        let ray = V3(u, 1, v) / long
        let face = V3(-hx, 1, -hz) / (1 + hx * hx + hz * hz).squareRoot()
        let ci = simd_dot(ray, face)
        let k = 1 - Surface.eta * Surface.eta * (1 - ci * ci)
        // it does not leave the water: the surface is a mirror there, and shows the deep
        guard k > 0 else { return 0.035 }
        let out = ray * Surface.eta + face * (k.squareRoot() - Surface.eta * ci)
        let near = simd_dot(out, sunAir) - 1
        var l = 0.15 + 0.2 * max(out.y, 0) + 0.95 * exp(near / 0.16) + 3.4 * exp(near / 0.0048)
        // less of it comes through where it all but stays in the water, and the longer way down dims it
        l *= min(1, 2.6 * k.squareRoot())
        return l * exp(-0.55 * (long - 1))
    }

    func resolve(_ buf: CellBuffer, _ c: Int, _ r: Int, t: Float, lit: ShadowMap) -> Bool {
        let i = r * grid.cols + c
        (buf.glyph[i], buf.color[i]) = buf.mat[i] == Mat.empty ? sky(c, r, i, t) : (0, .zero)
        return false
    }

    private static let deepTint = V3(0.09, 0.32, 0.60), skyTint = V3(0.34, 0.76, 0.97), sunTint = V3(1.0, 0.98, 0.90)

    /// The character of a cell of open water: the sun; the edges of the humps of the surface, each of which gathers
    /// the light under it into a patch, bright by as much light as comes through there; a scatter of that light
    /// within the patch; and in the hollows between them the rays that come down from the sun.
    private func sky(_ c: Int, _ r: Int, _ i: Int, _ t: Float) -> (UInt8, V3) {
        let cols = grid.cols, rows = grid.rows
        let l = shine[i], h = bent[i]
        let right = c + 1 < cols ? i + 1 : i, under = r + 1 < rows ? i + cols : i
        let left = c > 0 ? i - 1 : i, above = r > 0 ? i - cols : i
        let at = cam.laid(c, r, depth: away, by: firstEye)
        if l > 1.25 {
            // ragged at its edge, whole in its middle, and brightest under a hump
            let much = l * (0.85 + 0.3 * smooth(-0.5, 1, h))
            if hash01(at.c, at.r) < 0.12 + 0.76 * smooth(1.25, 3.0, much) {
                let g: UInt8 = much > 3.1 ? ch("@") : (much > 2.5 ? ch("#") : (much > 1.9 ? ch("*") : ch("+")))
                return (g, lerp(Surface.skyTint, Surface.sunTint, smooth(1.4, 2.6, much)) * min(0.5 + 0.2 * much, 1))
            }
        }
        let tint = lerp(Surface.deepTint, Surface.skyTint, smooth(0.1, 0.8, l))
        let lit = smooth(0.12, 0.95, l)
        if (h > 0) != (bent[right] > 0) || (h > 0) != (bent[under] > 0) {
            var g = strokeGlyph(bent[above] - bent[under], bent[right] - bent[left])
            // an edge that runs level lies through the middle of its cell or along the foot of it
            if g == ch("-"), (h > 0) != (bent[under] > 0), h / (h - bent[under]) > 0.3 { g = ch("_") }
            return (g, lerp(tint, Surface.sunTint, 0.8 * smooth(0.55, 1.5, l)) * (0.52 + 0.48 * lit))
        }
        if h > 0 {
            let grain = hash01(at.c * 5 + 2, at.r * 3 + 7)
            let dense = (0.14 + 0.62 * lit) * smooth(0, 1.1, h)
            if grain < dense {
                return (grain < 0.3 * dense ? ch(":") : ch("."), lerp(tint, Surface.sunTint, 0.5 * smooth(0.6, 1.4, l)) * (0.45 + 0.55 * lit))
            }
            return (0, .zero)
        }
        return rays(c, r, t)
    }

    /// The sun's light in the water: it comes down in straight lanes that all point away from where the sun stands.
    private func rays(_ c: Int, _ r: Int, _ t: Float) -> (UInt8, V3) {
        let density = grid.density
        let dx = Float(c) + 0.5 - sun.x, dy = Float(r) + 0.5 - sun.y
        // in columns either way
        let ay = dy * cam.aspect
        let far = (dx * dx + ay * ay).squareRoot() / density
        guard far > 5 else { return (0, .zero) }
        let lanes: Float = 120
        let turn = atan2(ay, dx) / TAU * lanes
        let lane = turn.rounded()
        // a lane is one character wide however it runs
        let off = abs(turn - lane) * TAU / lanes * far
        guard off < 0.5 * (abs(ay) + 2 * abs(dx)) / max(far * density, 1e-3) else { return (0, .zero) }
        let band = vnoise(lane * 0.47 + rayed, t * 0.035 + 2.7)
        let reach = 0.45 * Float(grid.cols) / density + 22
        // a lane that runs level is a row of dashes, which reads as a rule under a line of text: those are left out
        let steepness = smooth(0.2, 0.45, abs(ay) / max(far * density, 1e-3))
        let inten = max(0, band - 0.5) / 0.5 * exp(-far / reach) * steepness
        guard inten > 0.03, hash01(Int(lane), floorDiv(Int(far - t * 2.2), 5)) < 0.6 else { return (0, .zero) }
        return (strokeGlyph(dx, dy), V3(0.22, 0.54, 0.68) * min(0.32 + 1.5 * inten, 1.2))
    }
}
