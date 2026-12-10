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
        Rogue.strayParts = 0
        let scene = ReefScene(cols: cols, rows: rows, cellAspect: 2, seed: 7, kind: .reef, density: 0.8, scattered: true,
                              first: withoutAdded)
        scene.showHUD = false
        scene.keepsCues = true
        var o = SceneKind.reef.defaults
        o.leaveOutAdded()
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
        var unlit = 0, ownerless = 0, rogueCells = 0, silt = 0
        let rogue = Creatures.all.firstIndex { $0.species.key == Rogue.species.key }
        let species = Creatures.all.map { $0.species.key }
        for _ in 0..<300 {
            scene.advance(1 / 30)
            scene.render()
            silt = max(silt, scene.siltCount)
            for i in 0..<scene.buf.count where scene.buf.mat[i] == Mat.creature {
                let who = scene.speciesIndex(ofCell: i)
                if who == nil { ownerless += 1 }
                if who == rogue { rogueCells += 1 }
            }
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
        expect(ownerless == 0, "rogue \(fault): \(ownerless) cells were drawn with object ids that are nobody's")
        // with no size it has no body to draw
        expect(rogueCells > 0 || fault == "size", "rogue \(fault): not a cell of it was drawn")
        expect(Rogue.strayParts == 0, "rogue \(fault): \(Rogue.strayParts) of its cells came back as parts it does not have")
        expect(scene.charCount > cols * rows / 50, "rogue \(fault): only \(scene.charCount) characters were drawn")
        expect(Creatures.all.map { $0.species.key } == species, "rogue \(fault): the species are now \(Creatures.all.map { $0.species.key })")
        expect(silt <= 400, "rogue \(fault): \(silt) specks of silt hang in the water")
        let heard = scene.cues
        let measured = heard.allSatisfy { $0.force >= 0 && $0.force <= 1 && $0.pan.isFinite && $0.kind.count <= 16 }
        expect(heard.count <= 64 * Int(scene.time * 60 + 1) && measured,
               "rogue \(fault): \(heard.count) sounds were kept, some of them out of measure")
        for t in scene.troupes where olderSpecies.contains(t.species.key) {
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

/// A jellyfish made as small as the options go from as large as they go in the middle of a run, or the other way: for
/// the two seconds after, it goes no faster for its size than one of its new size goes in 99 ticks of 100 of a minute
/// of its own. Returns the most it went over the two seconds next to that, of all the changes.
func checkJellyfishResize() -> Float {
    guard let layout = Layout(width: 640, height: 400, charSize: 1) else { fatalError("no layout for 640x400") }
    let ends = [SceneOptions.sizes.upperBound, SceneOptions.sizes.lowerBound]
    /// speed for its size on each tick, from `from` seconds on
    func run(_ kind: SceneKind, _ size: Float, then later: Float?, seconds: Int, from: Int) -> [Float] {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density, scattered: true, first: withoutAdded)
        var o = kind.defaults
        // alone, so that nobody it comes to touch pushes it along
        o.leaveOutAdded()
        o.fish = false
        o.crab = false
        o.jelly = true
        o.jellyCount = 1
        o.jellySize = size
        o.apply(to: scene)
        guard let j = scene.troupe(Jellyfish.species.key)?.active.first else { return [] }
        var paces: [Float] = []
        var was = j.pos
        for step in 1...(seconds * 60) {
            if let l = later, step == 20 * 60 {
                o.jellySize = l
                o.apply(to: scene)
            }
            scene.advance(1 / 60)
            if step > from * 60 { paces.append(simd_length(j.pos - was) * 60 / j.size) }
            was = j.pos
        }
        return paces
    }
    var most: Float = 0
    for kind in SceneKind.shown {
        for (a, b) in [(ends[0], ends[1]), (ends[1], ends[0])] {
            let usual = run(kind, b, then: nil, seconds: 61, from: 1).sorted()
            guard !usual.isEmpty else { expect(false, "\(kind) has no jellyfish"); continue }
            let p99 = usual[usual.count * 99 / 100]
            let after = run(kind, a, then: b, seconds: 22, from: 20).max() ?? .infinity
            most = max(most, after / p99)
            if arguments.contains("--verbose") { print("\(kind): size \(a) to \(b): \(after) for its size, at most \(p99) in 99 of 100") }
            expect(after <= p99, "\(kind): a jellyfish made of size \(b) from \(a) went at \(after) for its size, where one of that size "
                   + "goes at \(p99) in 99 ticks of 100")
        }
    }
    return most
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
                                  density: layout.density, scattered: true, first: withoutAdded)
            var o = kind.defaults
            o.leaveOutAdded()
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

/// What a pen writes: a dot is one cell of the material of animals and the object id of its part, kept only where it
/// is nearer than what is there; a part out of range is the nearest there is, so never another's id; a dot outside
/// the picture or at no depth at all writes nothing; for the light, the depth alone. And a patch gives each part back.
func checkPen() {
    let ids = Pen.Ids(10..<15)
    let buf = CellBuffer(cols: 8, rows: 4)
    let pen = Pen(buf, Camera(), ids: ids)
    let i = 1 * 8 + 3
    // kept a share of its depth nearer, to show on what it sits on
    let lifted = 2 * (1 - CellBuffer.lift)
    pen.dot(V3(3.5, 1.5, 2), lum: 0.5, par: V3(1, 2, 3), part: 3)
    expect(buf.mat[i] == Mat.creature && buf.oid[i] == 13 && buf.lum[i] == 0.5 && buf.par[i] == V3(1, 2, 3) && buf.depth[i] == lifted,
           "a dot wrote \(buf.mat[i]) \(buf.oid[i]) \(buf.lum[i]) \(buf.par[i]) at \(buf.depth[i])")
    pen.dot(V3(3.2, 1.9, 3), lum: 0.9, par: .zero)
    pen.dot(V3(3.5, 1.5, .nan), lum: 0.9, par: .zero)
    for p in [V3(-0.01, 1, 1), V3(8, 1, 1), V3(1, 4, 1), V3(1, -1e30, 1), V3(.nan, 1, 1), V3(1, .infinity, 1), V3(.nan, .nan, .nan)] {
        pen.dot(p, lum: 1, par: .zero)
    }
    expect(buf.lum[i] == 0.5 && buf.oid[i] == 13 && buf.mat.filter { $0 != Mat.empty }.count == 1,
           "a dot behind, at no depth or out of the picture wrote something")
    var z: Float = 10
    for (part, oid) in [(-1, 10), (0, 10), (2, 12), (4, 14), (5, 14), (10_000, 14), (Int.min, 10), (Int.max, 14)] {
        z -= 1
        pen.dot(V3(0.5, 0.5, z), lum: 1, par: .zero, part: part)
        expect(buf.oid[0] == UInt16(oid), "part \(part) drew with object id \(buf.oid[0]), not \(oid)")
    }
    for part in 0..<5 {
        pen.dot(V3(Float(part) + 0.5, 3.5, 1), lum: 1, par: .zero, part: part)
        expect(Patch(buf, part, 3, ids: ids).part == part, "part \(part) came back as \(Patch(buf, part, 3, ids: ids).part)")
    }
    let light = CellBuffer(depths: 8, rows: 4)
    Pen(light, Camera(), ids: ids).dot(V3(3.5, 1.5, 2), lum: 1, par: .zero)
    expect(light.depth[i] == 2, "a dot drawn for the light kept the depth \(light.depth[i])")
    let under = CellBuffer(cols: 8, rows: 4)
    under.undersides = true
    let low = Pen(under, Camera(), ids: ids)
    low.dot(V3(3.5, 1.5, 2), lum: 1, par: .zero)
    low.dot(V3(3.5, 1.5, 1), lum: 1, par: .zero)
    expect(under.depth[i] == -2 && under.mat[i] == Mat.empty, "a dot drawn for the light's undersides kept \(under.depth[i])")
}
