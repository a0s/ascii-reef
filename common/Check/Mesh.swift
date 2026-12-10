// An animal as its pen draws it, before it becomes characters: `make mesh NAME=<key>`.
import Foundation
#if canImport(simd)
import simd
#endif

/// `build/check mesh KEY DIR`: one animal alone where the close-up has it, at seed 7, 4, 8 and 12 s in, seen from
/// five sides at one distance. Each view is drawn a pixel to a cell twice: as the triangles, threads and dots its pen
/// was given (a hue for each part, shaded by their light, the triangles' edges dark), and in its own colours. And the
/// scene in characters as the saver draws it, from where its eye looks, the animal in the middle at one size whatever
/// it is. All of them on one sheet too. Returns the exit status.
func writeMesh(_ key: String, _ dir: String) -> Int32 {
    Creatures.with(key == Probe.species.key ? [Probe.self] : []) {
        guard let s = Creatures.all.map({ $0.species }).first(where: { $0.key == key }), let stand = Stand(key: key) else {
            print("no animal is called \(key): \(Creatures.all.map { $0.species.key }.joined(separator: ", "))")
            return 2
        }
        let width = 1512, height = 982
        guard let layout = Layout(width: width, height: height) else { return 1 }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let moments = [4, 8, 12], n = MeshView.side
        let atlas = Raster.Atlas.fixed(cellW: layout.cellW, cellH: layout.cellH)
        let raster = Raster(width: width, height: height, layout: layout, atlas: atlas, hudAtlas: atlas)

        /// the close-up's scene from its start, the animal and the world at each moment
        func run(_ each: (Int, Creature, Pen.Ids, World, ReefScene) -> Void) -> Bool {
            let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: stand.kind,
                                  density: layout.density, scattered: true, hidden: stand.cast.hidden)
            scene.showHUD = false
            stand.cast.apply(to: scene)
            guard let troupe = scene.troupe(key), let animal = troupe.active.first else { return false }
            var frames = 0
            for t in moments {
                while frames < t * 30 { scene.advance(1 / 30); frames += 1 }
                scene.render()
                each(t, animal, Pen.Ids(troupe.oids[0]), scene.worldNow(), scene)
            }
            return true
        }

        var centres: [V3] = [], radius: Float = 0
        guard run({ _, animal, ids, world, _ in
            let (c, r) = MeshView.bounds(animal, ids, world)
            centres.append(c)
            radius = max(radius, r)
        }) else { return 1 }

        var sheet: [(t: Int, view: String, mesh: [UInt32], colour: [UInt32])] = [], looks: [[UInt32]] = []
        var ok = true
        _ = run { t, animal, ids, world, scene in
            let centre = centres[moments.firstIndex(of: t)!]
            for (name, cam) in MeshView.eyes(animal.facing, at: centre, radius: radius) {
                let (mesh, colour) = MeshView.draw(animal, ids, world, cam)
                for (kind, px) in [("mesh", mesh), ("colour", colour)] {
                    let path = dir + "/" + String(format: "%02ds-", t) + name + "-" + kind + ".png"
                    ok = FileManager.default.createFile(atPath: path, contents: Data(PNG.bytes(width: n, height: n, pixels: px))) && ok
                }
                sheet.append((t, name, MeshView.shrink(mesh, n, MeshView.tile), MeshView.shrink(colour, n, MeshView.tile)))
            }
            let (side, px) = MeshView.look(scene, at: centre, radius: radius, raster)
            let path = dir + "/" + String(format: "%02ds-", t) + "eye-ascii.png"
            ok = FileManager.default.createFile(atPath: path, contents: Data(PNG.bytes(width: side, height: side, pixels: px))) && ok
            looks.append(MeshView.shrink(px, side, MeshView.big))
        }
        let title = "\(s.name) (\(key)): what its pen draws, alone where the close-up has it, seed 7"
        let legend = ["mesh: a hue for each part, shaded by its light; dark lines: the edges of its triangles;",
                      "threads as lines, dots as discs. colour: what its cell() gives each pixel, glyph left out.",
                      String(format: "Each view %.2f across, the eye %.2f away, square cells; its size %.2f.",
                             Double(2 * MeshView.fill * radius), Double(4 * radius), Double(s.size)),
                      String(format: "eye: the scene as the saver draws it, from where its eye looks and as far, %.2f of the height",
                             Double(2 * MeshView.share)),
                      "across the animal, whatever its size."]
        let (w, h, px) = MeshView.sheet(sheet, looks: looks, moments: moments, title: title, legend: legend)
        let path = dir + "/sheet.png"
        ok = FileManager.default.createFile(atPath: path, contents: Data(PNG.bytes(width: w, height: h, pixels: px))) && ok
        print(path)
        return ok ? 0 : 1
    }
}

enum MeshView {
    /// pixels across a view, each one cell
    static let side = 1000
    /// and in the sheet
    static let tile = 400
    /// the frame's half width at the animal, next to the radius of all of it
    static let fill: Float = 1.12
    /// the radius of all of it in the scene seen from its eye, next to the height of the picture
    static let share: Float = 0.45
    /// a scene seen from its eye in the sheet: as tall as the marks and the colours of a moment together
    static let big = 2 * tile + 6

    /// An eye `4 × radius` from `at`, from `dir`, seeing `fill × radius` either side of it, square cells, no haze.
    static func eye(_ dir: V3, up: V3, at: V3, radius: Float) -> Camera {
        var c = Camera()
        let d = 4 * radius
        c.pos = at + dir * d
        c.fwd = -dir
        c.right = norm(simd_cross(c.fwd, up), V3(1, 0, 0))
        c.up = simd_cross(c.right, c.fwd)
        c.aspect = 1
        c.focal = Float(side) / 2 * d / (fill * radius)
        c.cx = Float(side) / 2
        c.cy = Float(side) / 2
        c.hazeFrom = 1e9
        return c
    }

    /// From the side it faces, from its left, from behind, from above (its front up) and from front left and above.
    static func eyes(_ facing: V3, at: V3, radius: Float) -> [(String, Camera)] {
        let f = norm(V3(facing.x, 0, facing.z), V3(1, 0, 0)), up = V3(0, 1, 0), left = simd_cross(up, f)
        return [("front", eye(f, up: up, at: at, radius: radius)),
                ("left", eye(left, up: up, at: at, radius: radius)),
                ("back", eye(-f, up: up, at: at, radius: radius)),
                ("above", eye(up, up: f, at: at, radius: radius)),
                ("threequarter", eye(norm(f + left + up), up: up, at: at, radius: radius))]
    }

    /// The middle of all it draws and how far its farthest point is from there, drawn once from far off.
    static func bounds(_ animal: Creature, _ ids: Pen.Ids, _ world: World) -> (V3, Float) {
        let guess = 5 * max(animal.size, 0.01)
        let cam = eye(V3(1, 0, 0), up: V3(0, 1, 0), at: animal.pos, radius: guess)
        let log = Pen.Log()
        animal.draw(Pen(CellBuffer(depths: 1, rows: 1), cam, ids: ids, log: log), world: world)
        var points: [V3] = []
        func back(_ s: V3) {
            guard s.x.isFinite, s.y.isFinite, s.z.isFinite, s.z > 0.06 else { return }
            let k = cam.focal / s.z
            points.append(cam.pos + cam.fwd * s.z + cam.right * ((s.x - cam.cx) / k) + cam.up * ((cam.cy - s.y) / k))
        }
        for m in log.marks {
            switch m {
            case let .surface(a, b, c, _): back(a.s); back(b.s); back(c.s)
            case let .thread(a, b, _, _, _, _): back(a); back(b)
            case let .dot(p, _, _, _): back(p)
            }
        }
        guard var lo = points.first else { return (animal.pos, guess) }
        var hi = lo
        for p in points { lo = pointwiseMin(lo, p); hi = pointwiseMax(hi, p) }
        let c = (lo + hi) / 2
        return (c, max(points.map { simd_length($0 - c) }.max() ?? 0, 0.01))
    }

    /// The scene drawn at this moment through an eye that looks where its own does and from as far, nearer only when
    /// that is too near to hold it, `at` in the middle and the radius `share` of the height: the frame cut square.
    static func look(_ scene: ReefScene, at: V3, radius: Float, _ raster: Raster) -> (Int, [UInt32]) {
        var c = scene.cam
        let d = max(simd_dot(at - c.pos, c.fwd), 4 * radius)
        c.pos = at - c.fwd * d
        c.focal = share * Float(scene.rows) * d / radius
        c.cx = Float(scene.cols) / 2
        c.cy = Float(scene.rows) / 2
        scene.render(eye: c)
        raster.draw(scene)
        let l = raster.layout, side = raster.height
        let x0 = min(max(l.originX + scene.cols * l.cellW / 2 - side / 2, 0), raster.width - side)
        var px = [UInt32](repeating: 0, count: side * side)
        for y in 0..<side { for x in 0..<side { px[y * side + x] = raster.pixels[y * raster.width + x0 + x] } }
        return (side, px)
    }

    /// One view: the marks, and the animal's own colours.
    static func draw(_ animal: Creature, _ ids: Pen.Ids, _ world: World, _ cam: Camera) -> (mesh: [UInt32], colour: [UInt32]) {
        let n = side, buf = CellBuffer(cols: n, rows: n), log = Pen.Log()
        animal.draw(Pen(buf, cam, ids: ids, log: log), world: world)
        // the same marks once more, each under its own number and its kind: 1 surface, 2 thread, 3 dot
        let marks = CellBuffer(cols: n, rows: n)
        var dots: [(V3, UInt16)] = []
        for (k, m) in log.marks.enumerated() {
            let id = UInt16(k % 65535 + 1)
            switch m {
            case let .surface(a, b, c, _): marks.tri(a, b, c, mat: 1, oid: id)
            case let .thread(a, b, la, lb, p, _): marks.thread(a, b, mat: 2, oid: id, lumA: la, lumB: lb, par: p)
            case let .dot(s, l, p, _): marks.dot(s, mat: 3, oid: id, lum: l, par: p); dots.append((s, id))
            }
        }
        let paper = rgb(236, 234, 228), ink = rgb(24, 26, 32), water = rgb(10, 24, 40)
        var mesh = [UInt32](repeating: pack(paper), count: n * n), colour = [UInt32](repeating: pack(water), count: n * n)
        func shade(_ i: Int) -> V3 {
            let l = buf.lum[i].isFinite ? clamp01(buf.lum[i]) : 0
            return hue(ids.part(buf.oid[i])) * (0.3 + 0.7 * l)
        }
        func edge(_ c: Int, _ r: Int, _ i: Int) -> Bool {
            if c == 0 || r == 0 || c == n - 1 || r == n - 1 { return true }
            let id = marks.oid[i]
            return [i + 1, i + n].contains { marks.mat[$0] != 1 || marks.oid[$0] != id }
                || [i - 1, i - n].contains { marks.mat[$0] == Mat.empty }
        }
        for r in 0..<n {
            for c in 0..<n {
                let i = r * n + c
                guard marks.mat[i] != Mat.empty else { continue }
                mesh[i] = pack(marks.mat[i] == 1 && edge(c, r, i) ? ink : shade(i))
                colour[i] = pack(animal.cell(Patch(buf, c, r, ids: ids)).color)
            }
        }
        // a dot is one cell: here a disc, where it is seen
        let rad = max(n / 250, 2)
        for (s, id) in dots where s.x >= 0 && s.y >= 0 && s.x < Float(n) && s.y < Float(n) {
            let c0 = Int(s.x), r0 = Int(s.y), i0 = r0 * n + c0
            guard marks.oid[i0] == id, marks.mat[i0] == 3 else { continue }
            let fill = shade(i0), own = colour[i0]
            for dr in -rad...rad {
                for dc in -rad...rad {
                    let d2 = dr * dr + dc * dc, c = c0 + dc, r = r0 + dr
                    guard d2 <= rad * rad, c >= 0, r >= 0, c < n, r < n else { continue }
                    mesh[r * n + c] = pack(d2 > (rad - 1) * (rad - 1) ? ink : fill)
                    colour[r * n + c] = own
                }
            }
        }
        return (mesh, colour)
    }

    /// far apart for parts next to one another: the golden angle round the wheel
    static func hue(_ part: Int) -> V3 {
        let h = (0.04 + Float(part) * 0.381966).truncatingRemainder(dividingBy: 1) * 6, s: Float = 0.62
        let k = V3(5, 3, 1) + V3(repeating: h)
        let m = V3(k.x.truncatingRemainder(dividingBy: 6), k.y.truncatingRemainder(dividingBy: 6), k.z.truncatingRemainder(dividingBy: 6))
        let t = pointwiseMin(m, V3(repeating: 4) - m)
        return V3(repeating: 1) - s * simd_clamp(t, V3(repeating: 0), V3(repeating: 1))
    }

    static func pack(_ c: V3) -> UInt32 {
        func byte(_ f: Float) -> UInt32 { f.isFinite ? UInt32(min(max(f, 0), 1) * 255 + 0.5) : 0 }
        return 0xFF00_0000 | byte(c.x) << 16 | byte(c.y) << 8 | byte(c.z)
    }

    /// `from` × `from` to `to` × `to`, each pixel the mean of those it covers.
    static func shrink(_ px: [UInt32], _ from: Int, _ to: Int) -> [UInt32] {
        var out = [UInt32](repeating: 0, count: to * to)
        for y in 0..<to {
            let y0 = y * from / to, y1 = max((y + 1) * from / to, y0 + 1)
            for x in 0..<to {
                let x0 = x * from / to, x1 = max((x + 1) * from / to, x0 + 1)
                var r: UInt32 = 0, g: UInt32 = 0, b: UInt32 = 0
                for yy in y0..<y1 {
                    for xx in x0..<x1 {
                        let p = px[yy * from + xx]
                        r += p >> 16 & 255; g += p >> 8 & 255; b += p & 255
                    }
                }
                let k = UInt32((y1 - y0) * (x1 - x0))
                out[y * to + x] = 0xFF00_0000 | (r / k) << 16 | (g / k) << 8 | b / k
            }
        }
        return out
    }

    /// Every view in a grid: a column for each side it is seen from, a row of marks and one of colours for each moment,
    /// and last the scene from its eye at each moment, as tall as both rows.
    static func sheet(_ views: [(t: Int, view: String, mesh: [UInt32], colour: [UInt32])], looks: [[UInt32]], moments: [Int],
                      title: String, legend: [String]) -> (Int, Int, [UInt32]) {
        let names = views.prefix { $0.t == moments[0] }.map(\.view)
        let gap = 6, left = 130, head = 40 + 30 * legend.count + 40, pitch = tile + gap
        let w = left + names.count * pitch + big + gap, h = head + 2 * moments.count * pitch
        var px = [UInt32](repeating: pack(rgb(250, 249, 246)), count: w * h)
        let dark = pack(rgb(30, 32, 38))
        func text(_ s: String, _ x: Int, _ y: Int, _ scale: Int) {
            for (k, u) in s.utf8.enumerated() where u >= 32 && u < 127 {
                for fy in 0..<FixedFont.height {
                    let bits = FixedFont.rows[(Int(u) - 32) * FixedFont.height + fy]
                    for fx in 0..<FixedFont.width where bits >> (7 - fx) & 1 != 0 {
                        for yy in 0..<scale {
                            for xx in 0..<scale {
                                let X = x + (k * FixedFont.width + fx) * scale + xx, Y = y + fy * scale + yy
                                if X >= 0 && Y >= 0 && X < w && Y < h { px[Y * w + X] = dark }
                            }
                        }
                    }
                }
            }
        }
        text(title, 12, 10, 2)
        for (k, l) in legend.enumerated() { text(l, 12, 46 + 30 * k, 2) }
        let label = ["front": "front", "left": "left, 90 deg round", "back": "back", "above": "above, front up",
                     "threequarter": "front left, above"]
        for (k, v) in names.enumerated() { text(label[v] ?? v, left + k * pitch, head - 32, 2) }
        text("eye, characters", left + names.count * pitch, head - 32, 2)
        for (row, t) in moments.enumerated() {
            for (j, kind) in ["mesh", "colour"].enumerated() {
                let y = head + (2 * row + j) * pitch
                text("\(t) s", 12, y + 8, 3)
                text(kind, 12, y + 56, 2)
                for (k, v) in views.filter({ $0.t == t }).enumerated() {
                    let tilePx = j == 0 ? v.mesh : v.colour, x = left + k * pitch
                    for r in 0..<tile { for c in 0..<tile { px[(y + r) * w + x + c] = tilePx[r * tile + c] } }
                }
            }
            let y = head + 2 * row * pitch, x = left + names.count * pitch, look = looks[row]
            for r in 0..<big { for c in 0..<big { px[(y + r) * w + x + c] = look[r * big + c] } }
        }
        return (w, h, px)
    }
}
