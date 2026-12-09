// The checks that nothing an animal hands the scene stops it, and that the smallest jellyfish keep their pace.
import Foundation
#if canImport(simd)
import simd
#endif

/// the fish go about a unit beyond the room in their own runs: further than this, they were flung out of it
let roomSlack: Float = 2

private func outside(_ scene: ReefScene, _ a: Creature) -> Float {
    let p = a.pos
    guard p.x.isFinite, p.y.isFinite, p.z.isFinite else { return .infinity }
    return simd_length(scene.room.fit(p, radius: 0) - p)
}

/// Each of the rogue's faults on its own, in a reef with the three species that came with the project: 300 frames
/// drawn, every row that has characters has its glow, nobody is shown a body that is not one, and the others are
/// still where they may be. Returns how many faults it went through.
func checkRogue() -> Int {
    // a small grid: it is what is handed over that is looked at, not the picture
    let cols = 96, rows = 36
    for fault in Rogue.all {
        Rogue.faults = [fault]
        Rogue.from = 1
        Rogue.unsound = 0
        let scene = ReefScene(cols: cols, rows: rows, cellAspect: 2, seed: 7, kind: .reef, density: 0.8, scattered: true)
        scene.showHUD = false
        var o = SceneKind.reef.defaults
        o.fish = true
        o.crab = true
        o.jelly = true
        o.fishCount = 1
        o.crabCount = 1
        o.jellyCount = 1
        var p = SpeciesOptions()
        p.on = true
        p.count = 2
        o.set(p, for: Rogue.species)
        o.apply(to: scene)
        var unlit = 0
        for _ in 0..<300 {
            scene.advance(1 / 30)
            scene.render()
            for r in 0..<scene.rows {
                var drawn = 0, glow = 0
                for c in 0..<scene.cols {
                    let i = (r * scene.cols + c) * 4
                    if scene.cells[i + 3] != 0 && Int(scene.cells[i]) + Int(scene.cells[i + 1]) + Int(scene.cells[i + 2]) > 60 { drawn += 1 }
                    glow += Int(scene.glow[i]) + Int(scene.glow[i + 1]) + Int(scene.glow[i + 2])
                }
                if drawn >= 5 && glow == 0 { unlit += 1 }
            }
        }
        expect(unlit == 0, "rogue \(fault): \(unlit) rows of characters had no glow")
        expect(Rogue.unsound == 0, "rogue \(fault): \(Rogue.unsound) bodies were shown with numbers that are not")
        expect(scene.charCount > cols * rows / 50, "rogue \(fault): only \(scene.charCount) characters were drawn")
        for t in scene.troupes where t.veteran != nil {
            for (i, a) in t.active.enumerated() {
                let v = a.vel, f = a.facing
                expect(v.x.isFinite && v.y.isFinite && v.z.isFinite && f.x.isFinite && f.y.isFinite && f.z.isFinite,
                       "rogue \(fault): \(t.species.key) \(i) goes at \(v) facing \(f)")
                let off = outside(scene, a)
                expect(off < roomSlack, "rogue \(fault): \(t.species.key) \(i) is \(off) out of the room")
            }
        }
    }
    Rogue.faults = []
    return Rogue.all.count
}

/// The jellyfish at their smallest, as far apart in size as they go, for a minute in each scene: where they are is a
/// place in the room, and none goes more than a few times as fast as those of the usual size. Returns the fastest any went, a second after
/// it was switched on, next to the fastest of the usual size.
func checkSmallJellyfish() -> (small: Float, usual: Float) {
    guard let layout = Layout(width: 640, height: 400, charSize: 1) else { fatalError("no layout for 640x400") }
    var fastest: (small: Float, usual: Float) = (0, 0)
    for kind in SceneKind.shown {
        for smallest in [true, false] {
            let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                                  density: layout.density, scattered: true)
            var o = kind.defaults
            o.jelly = true
            o.jellyCount = 5
            if smallest {
                o.jellySize = SceneOptions.sizes.lowerBound
                o.jellySpread = SceneOptions.spreads.upperBound
                o.weight = -0.8
                o.weightSpread = 0.5
            }
            o.apply(to: scene)
            guard let jellies = scene.troupe(Jellyfish.species.key)?.active.compactMap({ $0 as? Jellyfish }) else {
                expect(false, "\(kind) has no jellyfish")
                continue
            }
            var worst: Float = 0, fast: Float = 0
            for step in 1...3600 {
                scene.advance(1 / 60)
                for j in jellies {
                    worst = max(worst, outside(scene, j))
                    if step > 60 { fast = max(fast, simd_length(j.vel)) }
                }
            }
            if smallest {
                fastest.small = max(fastest.small, fast)
                expect(worst < roomSlack, "\(kind): the smallest jellyfish went \(worst) out of the room")
            } else {
                fastest.usual = max(fastest.usual, fast)
            }
            if arguments.contains("--verbose") { print("\(kind) \(smallest ? "smallest" : "usual") jellyfish: fastest \(fast), \(worst) out") }
        }
    }
    expect(fastest.small < 3 * fastest.usual, "the smallest jellyfish went at \(fastest.small), the usual ones at \(fastest.usual)")
    return fastest
}
