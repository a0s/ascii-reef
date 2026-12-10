// The silt the crabs raise, once it has thinned out: a haze over a body behind it, never a hole in the picture.
import Foundation
#if canImport(simd)
import simd
#endif

/// The reef with five crabs at a moment when they have raised plenty of silt, drawn with the thin silt's haze and
/// without it: how many body cells it hazed, and how many cells had thin silt only behind them.
func checkSiltHaze() -> (hazed: Int, behind: Int) {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 1234, kind: .reef,
                          density: layout.density, first: withoutAdded)
    scene.showHUD = false
    var o = SceneKind.reef.defaults
    o.leaveOutAdded()
    o.crab = true
    o.crabCount = 5
    o.apply(to: scene)
    for _ in 0..<128 { scene.advance(1 / 30) }
    let silt = scene.siltCount
    scene.render()
    let buf = scene.buf
    let mat = buf.mat, oid = buf.oid, glyph = buf.glyph, hazed = buf.color
    scene.hazes = false
    scene.render()
    let plain = buf.color
    scene.hazes = true
    expect(buf.mat == mat && buf.oid == oid && buf.glyph == glyph,
           "the thin silt's haze changes what a cell is or its character")
    expect(scene.siltCount == silt, "drawing the silt changes how much of it there is")

    func body(_ m: UInt8) -> Bool { m != Mat.empty && m != Mat.sand && m != Mat.direct }
    var front = Set<Int>(), behind = Set<Int>()
    for q in scene.thinSilt {
        let p = scene.cam.project(q)
        guard p.z >= 0.6, p.x >= 0, p.y >= 0, p.x < Float(scene.cols), p.y < Float(scene.rows) else { continue }
        let c = Int(p.x), r = Int(p.y)
        // a thin speck is a small cloud, two columns to a row on either side and a row above and below
        for dr in -1...1 {
            for dc in -2...2 where c + dc >= 0 && c + dc < scene.cols && r + dr >= 0 && r + dr < scene.rows {
                let j = (r + dr) * scene.cols + c + dc
                guard body(mat[j]) else { continue }
                if p.z < buf.depth[j] { front.insert(j) } else if dc == 0 && dr == 0 { behind.insert(j) }
            }
        }
    }
    behind.subtract(front)

    // nearer to the dust in hue: the share each of red, green and blue has of the colour
    let dust = rgb(226, 204, 164)
    func hue(_ c: V3) -> V3 { c / max(c.x + c.y + c.z, 1e-6) }
    func off(_ c: V3) -> Float { simd_length(hue(c) - hue(dust)) }
    var changed = 0
    for i in 0..<buf.count where hazed[i] != plain[i] {
        changed += 1
        expect(front.contains(i), "cell \(i % scene.cols),\(i / scene.cols) changed with no thin silt in front of it")
        expect(off(hazed[i]) < off(plain[i]),
               "cell \(i % scene.cols),\(i / scene.cols) is not nearer to the dust with the silt in front of it: \(plain[i]) to \(hazed[i])")
    }
    expect(changed >= 8, "only \(changed) cells of a body hazed by the thin silt in front of them")
    expect(behind.count >= 8, "only \(behind.count) cells with thin silt behind a body to see that it changes nothing")
    for i in behind { expect(hazed[i] == plain[i], "silt behind a body changes cell \(i % scene.cols),\(i / scene.cols)") }
    return (changed, behind.count)
}
