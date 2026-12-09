import Foundation
#if canImport(simd)
import simd
#endif

/// Where the light of a place comes from, and how far the shadows it throws carry through the water.
struct Light {
    /// a unit vector towards it from the floor it lights
    let toward: V3
    /// where it is, and how far that is from the floor
    let at: V3
    let away: Float
    /// the side of a cell of the shadow map on the floor, in world units
    var grain: Float = 0.025
    /// how far under something its shadow is still firm, and where that firm shadow has gone
    var firm: Float = 0.2
    var gone: Float = 0.45
    /// how far under something the faint, wide shadow of the light scattered in the water still falls
    var reach: Float = 0.45

    /// further above the floor than this, nothing casts a shadow
    var farthest: Float { max(gone, reach) }

    /// The sun, so far away that its rays are parallel.
    init(sun toward: V3) {
        self.toward = norm(toward)
        away = 100
        at = self.toward * away
    }

    /// A lamp at `at`, aimed at `aim` on the floor: its rays spread from where it is.
    init(lamp at: V3, aim: V3) {
        toward = norm(at - aim)
        self.at = at
        away = simd_length(at - aim)
    }
}

/// What the light reaches: whoever can cast a shadow is drawn once more, with a camera at the light, into a small
/// buffer that keeps for each of its cells how far along the light the underside of what is there lies. A point of the
/// floor is in shadow where something is between it and the light: firmly when that is close above it, not at all when
/// it is high above. The light the water scatters comes from all over above: what is close over the floor also darkens
/// it faintly, over a wider patch, straight under it.
final class ShadowMap {
    let light: Light
    /// how dark the firm shadow is, and the faint wide one right under what casts it
    static let firmly: Float = 0.72
    static let hazy: Float = 0.4
    /// the most cells it has across and down
    static let most = 640
    /// the wide shadow has a cell for this many of the map's along each side
    static let block = 4

    private(set) var cam: Camera
    private(set) var buf: CellBuffer
    /// the part of `buf` drawn into for this frame, from its top left corner
    private(set) var wide = 0
    private(set) var high = 0
    /// cells of the map something was drawn into
    private(set) var covered = 0
    private var empty = true
    /// the wide shadow on the floor, a cell for each block of the map, blurred
    private var haze: [Float] = []
    private var hazeTmp: [Float] = []
    /// for each block, whether it or one next to it has anything drawn in it, so that the firm shadow can be there
    private var firmHere: [Bool] = []
    /// where on the floor a shadow can fall in this frame, across and along: nowhere else is the map asked
    private var box = (x0: Float(0), x1: Float(0), z0: Float(0), z1: Float(0))

    init(_ light: Light) {
        self.light = light
        let fwd = -light.toward
        let right = norm(V3(1, 0, 0) - fwd * fwd.x, V3(0, 0, 1))
        cam = Camera(pos: light.at, right: right, up: simd_cross(right, fwd), fwd: fwd, focal: light.away / light.grain,
                     aspect: 1, cx: 0, cy: 0)
        buf = CellBuffer(cols: 64, rows: 64)
        buf.undersides = true
    }

    /// Nothing casts a shadow in this frame.
    func clear() {
        empty = true
        covered = 0
    }

    /// Draws what casts a shadow in this frame: `casters` are where each is and how far from there it reaches;
    /// `floor` is the height of the floor at a place.
    func make(_ casters: [(at: V3, extent: Float)], floor: (Float, Float) -> Float, draw: (CellBuffer, Camera) -> Void) {
        clear()
        guard !casters.isEmpty else { return }
        var at = cam
        at.cx = 0
        at.cy = 0
        var lo = V3(repeating: .greatestFiniteMagnitude), hi = -lo
        box = (.greatestFiniteMagnitude, -.greatestFiniteMagnitude, .greatestFiniteMagnitude, -.greatestFiniteMagnitude)
        for c in casters {
            let s = at.project(c.at), e = c.extent * cam.focal / s.z
            lo = pointwiseMin(lo, s - V3(e, e, 0))
            hi = pointwiseMax(hi, s + V3(e, e, 0))
            // under it along the light, wider by as far as the shadow of its top can be thrown sideways
            let up = norm(light.at - c.at, light.toward), slant = max(up.y, 0.2)
            let foot = c.at - up * (max(c.at.y - floor(c.at.x, c.at.z), 0) / slant)
            let r = c.extent * (1 + simd_length(V3(up.x, 0, up.z)) / slant) + 12 * light.grain
            box = (min(box.x0, min(c.at.x, foot.x) - r), max(box.x1, max(c.at.x, foot.x) + r),
                   min(box.z0, min(c.at.z, foot.z) - r), max(box.z1, max(c.at.z, foot.z) + r))
        }
        guard lo.x.isFinite, lo.y.isFinite, hi.x.isFinite, hi.y.isFinite,
              hi.x - lo.x < 1e5, hi.y - lo.y < 1e5, abs(lo.x) < 1e6, abs(lo.y) < 1e6 else { return }
        // on the map's own grid, in whole blocks, so that a thing is drawn into the same cells wherever the window is
        let b = ShadowMap.block, pad = 2 * b
        let x0 = floorDiv(Int(lo.x.rounded(.down)) - pad, b) * b, y0 = floorDiv(Int(lo.y.rounded(.down)) - pad, b) * b
        wide = min((Int(hi.x.rounded(.up)) + pad - x0 + b - 1) / b * b, ShadowMap.most)
        high = min((Int(hi.y.rounded(.up)) + pad - y0 + b - 1) / b * b, ShadowMap.most)
        if buf.cols < wide || buf.rows < high {
            buf = CellBuffer(cols: max(buf.cols, (wide + 63) / 64 * 64), rows: max(buf.rows, (high + 63) / 64 * 64))
            buf.undersides = true
        }
        cam.cx = -Float(x0)
        cam.cy = -Float(y0)
        let cols = buf.cols, w = wide, h = high
        buf.depth.withUnsafeMutableBufferPointer { d in
            for r in 0..<h {
                for c in 0..<w { d[r * cols + c] = .greatestFiniteMagnitude }
            }
        }
        draw(buf, cam)
        spread(floor)
        empty = false
    }

    /// How faint the wide shadow is this far under what casts it.
    @inline(__always) private func faint(_ gap: Float) -> Float { gap > -0.05 ? ShadowMap.hazy * smooth(light.reach, 0, gap) : 0 }

    /// The wide shadow, of the light the water scatters, which comes from all over above: each block of the map as one
    /// cell, as dark as what is in it is near the floor, moved from where the light's ray meets the floor to straight
    /// under it, then spread a little further.
    private func spread(_ floor: (Float, Float) -> Float) {
        let b = ShadowMap.block, bw = wide / b, bh = high / b, cols = buf.cols
        let n = bw * bh
        if haze.count < n {
            haze = [Float](repeating: 0, count: n)
            hazeTmp = haze
            firmHere = [Bool](repeating: false, count: n)
        }
        for k in 0..<n {
            firmHere[k] = false
            haze[k] = 0
        }
        var covered = 0
        let depth = buf.depth
        let fb = Float(b)
        for by in 0..<bh {
            for bx in 0..<bw {
                // the depths are kept as their negatives
                var lowest = Float.greatestFiniteMagnitude
                for r in (by * b)..<(by * b + b) {
                    for c in (bx * b)..<(bx * b + b) { lowest = min(lowest, depth[r * cols + c]) }
                }
                guard lowest < 1e30 else { continue }
                for y in max(by - 1, 0)...min(by + 1, bh - 1) {
                    for x in max(bx - 1, 0)...min(bx + 1, bw - 1) { firmHere[y * bw + x] = true }
                }
                let (under, along) = floorDepth((Float(bx) + 0.5) * fb, (Float(by) + 0.5) * fb, from: -lowest, floor)
                var sum: Float = 0, gap: Float = 0
                for r in (by * b)..<(by * b + b) {
                    for c in (bx * b)..<(bx * b + b) {
                        let z = depth[r * cols + c]
                        guard z < 1e30 else { continue }
                        covered += 1
                        let f = faint(under + z)
                        sum += f
                        gap += f * (under + z)
                    }
                }
                guard sum > 0 else { continue }
                // from where the ray meets the floor to straight under what casts the shadow
                let aside = V3(-along.x, 0, -along.z) * (gap / sum), k = cam.focal / max(under, 1e-3)
                let fx = Float(bx) + simd_dot(aside, cam.right) * k * cam.aspect / fb
                let fy = Float(by) - simd_dot(aside, cam.up) * k / fb
                guard abs(fx) < 1e6, abs(fy) < 1e6 else { continue }
                let ix = Int(fx.rounded(.down)), iy = Int(fy.rounded(.down))
                let u = fx - Float(ix), v = fy - Float(iy), m = sum / Float(b * b)
                for (x, y, w) in [(ix, iy, (1 - u) * (1 - v)), (ix + 1, iy, u * (1 - v)), (ix, iy + 1, (1 - u) * v), (ix + 1, iy + 1, u * v)]
                    where x >= 0 && y >= 0 && x < bw && y < bh {
                    haze[y * bw + x] += m * w
                }
            }
        }
        self.covered = covered
        // twice [1 2 1] each way
        for _ in 0..<2 {
            for y in 0..<bh {
                for x in 0..<bw {
                    let l = x > 0 ? haze[y * bw + x - 1] : 0, r = x < bw - 1 ? haze[y * bw + x + 1] : 0
                    hazeTmp[y * bw + x] = 0.25 * (l + r) + 0.5 * haze[y * bw + x]
                }
            }
            for y in 0..<bh {
                for x in 0..<bw {
                    let u = y > 0 ? hazeTmp[(y - 1) * bw + x] : 0, d = y < bh - 1 ? hazeTmp[(y + 1) * bw + x] : 0
                    haze[y * bw + x] = 0.25 * (u + d) + 0.5 * hazeTmp[y * bw + x]
                }
            }
        }
    }

    /// The depth at which the ray of the light through this point of the map meets the floor, looked for from `z` on,
    /// and the way the ray runs, a step of it for each of depth.
    private func floorDepth(_ x: Float, _ y: Float, from z: Float, _ floor: (Float, Float) -> Float) -> (Float, V3) {
        let along: V3 = cam.fwd + cam.right * ((x - cam.cx) / (cam.focal * cam.aspect)) + cam.up * ((cam.cy - y) / cam.focal)
        guard along.y < -0.05 else { return (z, along) }
        var z = z
        for _ in 0..<3 {
            let p = cam.pos + along * z
            z += (p.y - floor(p.x, p.z)) / -along.y
        }
        return (z, along)
    }

    /// Whether a shadow can fall near this point in this frame.
    func mayFall(_ p: V3) -> Bool { !empty && p.x > box.x0 && p.x < box.x1 && p.z > box.z0 && p.z < box.z1 }

    /// Whether a shadow falls within a block of the map of this point in this frame.
    func near(_ p: V3) -> Bool {
        guard mayFall(p) else { return false }
        let s = cam.project(p)
        guard s.x >= 0, s.y >= 0, s.x < Float(wide), s.y < Float(high) else { return false }
        let b = ShadowMap.block
        let k = Int(s.y) / b * (wide / b) + Int(s.x) / b
        return firmHere[k] || haze[k] > 0
    }

    /// How much of the light reaches this point of the world: 1 all of it, 0 none.
    func reaches(_ p: V3) -> Float {
        guard mayFall(p) else { return 1 }
        let s = cam.project(p)
        guard s.x >= 0, s.y >= 0, s.x < Float(wide), s.y < Float(high) else { return 1 }
        let b = ShadowMap.block
        let k = Int(s.y) / b * (wide / b) + Int(s.x) / b
        return 1 - clamp01((firmHere[k] ? ShadowMap.firmly * firm(s) : 0) + hazy(s))
    }

    /// The firm shadow at a point of the map: the depths of the four by four cells round it, weighted by how near
    /// their middles are, so that it changes smoothly from cell to cell.
    private func firm(_ s: V3) -> Float {
        let fx = s.x - 0.5, fy = s.y - 0.5
        let ix = Int(fx.rounded(.down)), iy = Int(fy.rounded(.down))
        let u = fx - Float(ix), v = fy - Float(iy)
        let wx = SIMD4<Float>(1 - u, 2 - u, 1 + u, u) / 2, wy = SIMD4<Float>(1 - v, 2 - v, 1 + v, v) / 2
        let cols = buf.cols, w = wide, h = high
        let near = light.firm, far = light.gone, bias = 0.25 * light.grain
        var sum: Float = 0
        buf.depth.withUnsafeBufferPointer { d in
            for j in 0..<4 {
                let r = iy - 1 + j
                guard r >= 0, r < h else { continue }
                for i in 0..<4 {
                    let c = ix - 1 + i
                    guard c >= 0, c < w else { continue }
                    let z = d[r * cols + c]
                    guard z < 1e30, s.z + z > -bias else { continue }
                    let gap = s.z + z
                    sum += wx[i] * wy[j] * smooth(far, near, gap)
                }
            }
        }
        return sum / 4
    }

    /// The faint wide shadow at a point of the map, from the blocks round it.
    private func hazy(_ s: V3) -> Float {
        let b = Float(ShadowMap.block), bw = wide / ShadowMap.block, bh = high / ShadowMap.block
        let fx = s.x / b - 0.5, fy = s.y / b - 0.5
        let ix = Int(fx.rounded(.down)), iy = Int(fy.rounded(.down))
        let u = fx - Float(ix), v = fy - Float(iy)
        @inline(__always) func at(_ x: Int, _ y: Int) -> Float {
            x >= 0 && y >= 0 && x < bw && y < bh ? haze[y * bw + x] : 0
        }
        return lerp(lerp(at(ix, iy), at(ix + 1, iy), u), lerp(at(ix, iy + 1), at(ix + 1, iy + 1), u), v)
    }
}
