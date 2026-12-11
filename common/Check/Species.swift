// The checks of the added species: what each says about itself, its options, and the probe in every scene.
import Foundation
#if canImport(simd)
import simd
#endif

func allOf(_ s: String, _ allowed: (Unicode.Scalar) -> Bool) -> Bool { s.unicodeScalars.allSatisfy(allowed) }
func lowerLetter(_ c: Unicode.Scalar) -> Bool { c >= "a" && c <= "z" }
func lowerOrDigit(_ c: Unicode.Scalar) -> Bool { lowerLetter(c) || (c >= "0" && c <= "9") }

/// Every option every scene has, in the order the site counts them by.
let builtInKeys = ["fish", "fishCount", "fishSize", "fishSpread", "lowest", "lowestSpread",
                   "crab", "crabCount", "crabSize", "crabSpread", "outline",
                   "jelly", "jellyCount", "jellySize", "jellySpread", "tentacles", "tentaclesSpread", "arms", "armsSpread",
                   "weight", "weightSpread", "hidden"]
/// the species that came with the project: only they may keep keys older than the scheme
let olderSpecies = ["fish", "crab", "jelly"]

/// What is wrong with what a species says about itself.
func speciesProblems(_ type: Creature.Type) -> [String] {
    var wrong: [String] = []
    func expect(_ ok: Bool, _ what: @autoclosure () -> String) { if !ok { wrong.append(what()) } }
    let s = type.species
    let older = olderSpecies.contains(s.key)
    expect((3...16).contains(s.key.count) && allOf(s.key, lowerOrDigit), "species key \(s.key): 3 to 16 lower-case letters and digits")
    expect(!s.name.isEmpty && !s.names.isEmpty && !s.title.isEmpty, "\(s.key) has no name")
    expect(s.about.count > 5, "\(s.key) says nothing about itself")
    expect((1...9).contains(s.most), "\(s.key): most is \(s.most), not 1...9")
    expect((1...Troupe.mostParts).contains(s.parts), "\(s.key): parts is \(s.parts), not 1...\(Troupe.mostParts)")
    expect(s.size.isFinite && s.size > 0, "\(s.key) has no size")
    expect(s.heft.isFinite && s.heft > 0, "\(s.key) has no heft")
    var knobs = Set<String>()
    for k in s.knobs {
        expect((3...12).contains(k.key.count) && allOf(k.key, lowerLetter), "\(s.key) knob \(k.key): 3 to 12 lower-case letters")
        expect(knobs.insert(k.key).inserted, "\(s.key) has two knobs called \(k.key)")
        expect(!k.title.isEmpty && k.about.count > 5, "\(s.key) knob \(k.key) says nothing about itself")
        expect(older || (k.storedKey == nil && !k.storedAsFlag),
               "\(s.key) knob \(k.key): only the species that came with the project keep their options under older keys")
        switch k.kind {
        case .amount(let r):
            expect(r.contains(0) && r.lowerBound.isFinite && r.upperBound.isFinite, "\(s.key) knob \(k.key): its range must hold 0")
        case .level(let r, let usual):
            expect(r.contains(usual) && r.lowerBound.isFinite && r.upperBound.isFinite,
                   "\(s.key) knob \(k.key): its range must hold its usual value")
        case .choice(let words):
            expect(!words.isEmpty && Set(words).count == words.count && !words.contains(""),
                   "\(s.key) knob \(k.key): its words must be there and differ")
        }
        if k.storedAsFlag, case .choice(let words) = k.kind {
            expect(words.count == 2, "\(s.key) knob \(k.key): only a choice of two words can be kept as a flag")
        } else {
            expect(!k.storedAsFlag, "\(s.key) knob \(k.key): only a choice can be kept as a flag")
        }
    }
    for f in SceneOptions.fields(of: s) { expect(f.doc.count > 5, "\(f.key) says nothing about itself") }
    return wrong
}

/// A species that takes a key of the old scheme for itself, which the check must refuse.
final class Impostor: Creature {
    static let species = Species(
        key: "impostor", name: "impostor", names: "impostors", about: "A species that keeps an option under an older key.",
        realm: .water, size: 0.5,
        knobs: [Species.Knob(key: "tentacles", title: "Tentacles", about: "Borrowed from the jellyfish.", kind: .amount(-0.5...1),
                             storedKey: "tentacles")])
    var pos = V3.zero
    let vel = V3.zero
    let facing = V3(1, 0, 0)
    var size: Float = 0.5
    init(_ birth: Birth) {}
    func step(dt: Float, world: World) {}
    func pushOut(_ p: V3, margin: Float) -> V3? { nil }
    func draw(_ pen: Pen, world: World) {}
    func cell(_ patch: Patch) -> (glyph: UInt8, color: V3) { (0, .zero) }
}

/// Each species' keys are well formed and its options' keys are nobody else's; the options every scene has are
/// where they always were.
func checkSpecies() {
    var species = Set<String>()
    for type in Creatures.all {
        expect(species.insert(type.species.key).inserted, "two species are called \(type.species.key)")
        for p in speciesProblems(type) { expect(false, p) }
    }
    expect(!speciesProblems(Impostor.self).isEmpty, "an added species may keep an option under an older key")
    var keys = Set<String>()
    for f in SceneOptions.fields { expect(keys.insert(f.key).inserted, "the option \(f.key) has a key that is already used") }
    expect(SceneOptions.fields.prefix(builtInKeys.count).map(\.key) == builtInKeys,
           "the options every scene has are not the first ones: the site counts them by their place")
    expect(SceneOptions.fields(of: Fish.species).map(\.key) == Array(builtInKeys[0..<6]),
           "the fish's options are \(SceneOptions.fields(of: Fish.species).map(\.key))")
    expect(SceneOptions.fields(of: Crab.species).map(\.key) == Array(builtInKeys[6..<11]),
           "the crab's options are \(SceneOptions.fields(of: Crab.species).map(\.key))")
    expect(SceneOptions.fields(of: Jellyfish.species).map(\.key) == Array(builtInKeys[11..<21]),
           "the jellyfish's options are \(SceneOptions.fields(of: Jellyfish.species).map(\.key))")
    // the macOS property list keeps every scene's options in one place, the scene's prefix in front (Settings.key)
    var plist = Set(Preferences.fields.map(\.key))
    for kind in SceneKind.shown {
        for f in SceneOptions.fields(for: kind) {
            let p = kind.plistPrefix
            let key = p.isEmpty ? f.key : p + f.key.prefix(1).uppercased() + f.key.dropFirst()
            expect(plist.insert(key).inserted, "\(key) is used twice in the macOS property list")
        }
    }
}

/// The probe's options read back from the settings file, and options that act alike are equal.
func checkSpeciesOptions() {
    let s = Probe.species
    var p = SpeciesOptions()
    p.on = true
    p.count = 4
    p.size = -0.5
    p.spread = 0.25
    p.amounts["tail"] = 0.75
    p.spreads["tail"] = 0.5
    p.choices["gait"] = "dart"
    p.amounts["shade"] = 0.25
    p.spreads["shade"] = 0.125
    var prefs = Preferences()
    for kind in SceneKind.shown {
        var o = prefs.options(for: kind)
        o.set(p, for: s)
        prefs.set(o, for: kind)
    }
    let back = SettingsFile.parse(SettingsFile.render(prefs))
    expect(back.problems.isEmpty && back.values == prefs, "the probe's options do not read back: \(back.problems)")
    for kind in SceneKind.shown {
        expect(back.values.options(for: kind).options(for: s) == p, "the probe's options in \(kind) came back otherwise")
    }

    for type in Creatures.all {
        for kind in SceneKind.shown + [.stage, .water] {
            expect(kind.defaults.options(for: type.species).on == type.species.home.contains(kind),
                   "\(type.species.key) is in \(kind) by default, or not, against its home")
        }
    }

    // set back to what they were, they are what they were
    let start = SceneKind.reef.defaults
    var o = start
    var q = o.options(for: s)
    q.amounts["tail"] = 0.5
    q.choices["gait"] = "dart"
    q.count = 3
    o.set(q, for: s)
    expect(o != start, "changing the probe's options changes nothing")
    q.amounts["tail"] = 0
    q.choices["gait"] = "drift"
    q.count = 1
    o.set(q, for: s)
    expect(o == start, "the probe's options set back to the defaults are not equal to them")
    let fields = SceneOptions.fields(of: s)
    for f in fields {
        var x = start
        let was = f.get(x)
        switch f.kind {
        case .flag: f.put(&x, .flag(true))
        case .whole(let r): f.put(&x, .whole(r.upperBound))
        case .number(let r): f.put(&x, .number(r.upperBound))
        case .word(let all): f.put(&x, .word(all.last ?? ""))
        default: break
        }
        expect(x != start, "setting \(f.key) changes nothing")
        f.put(&x, was)
        expect(x == start, "\(f.key) set back to its default is not equal to the default")
        expect(f.accepts(was), "\(f.key) does not accept its own default")
    }
    // out of range, or not a number, it is kept as the species allows
    var wild = SpeciesOptions()
    wild.count = 99
    wild.size = .nan
    wild.amounts["tail"] = 7
    wild.amounts["nothing"] = 1
    wild.amounts["shade"] = .nan
    wild.choices["gait"] = "fly"
    var w = start
    w.set(wild, for: s)
    let kept = w.options(for: s)
    expect(kept.count == s.most && kept.size == 0 && kept.amounts == ["tail": 1] && kept.choices.isEmpty,
           "the probe's options are not kept within their ranges: \(kept)")
}

/// Everyone as the scene has them in the water, for the check of who is in whom.
func rods(_ scene: ReefScene) -> [(id: String, pos: V3, facing: V3, radius: Float, reach: Float, walks: Bool)] {
    var all: [(id: String, pos: V3, facing: V3, radius: Float, reach: Float, walks: Bool)] = []
    for t in scene.troupes {
        for (i, a) in t.active.enumerated() {
            all.append(("\(t.species.key) \(i)", a.pos, a.facing, a.radius, a.reach, t.species.realm == .floor))
        }
    }
    return all
}

func segmentGap(_ p1: V3, _ q1: V3, _ p2: V3, _ q2: V3) -> Float {
    // sampled finely enough for a check
    var best = Float.greatestFiniteMagnitude
    let n = 24
    for i in 0...n {
        let a = lerp(p1, q1, Float(i) / Float(n))
        let d = q2 - p2, l2 = simd_length_squared(d)
        let t = l2 > 1e-12 ? clamp01(simd_dot(a - p2, d) / l2) : 0
        best = min(best, simd_length(a - (p2 + d * t)))
    }
    return best
}

func probeScene(_ kind: SceneKind, seed: UInt64, hour: Float, steps: Int) -> ReefScene {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                          density: layout.density, scattered: true, first: withoutAdded)
    scene.showHUD = false
    var o = SceneKind.shown.contains(kind) ? kind.defaults : SceneOptions(fish: false, crab: kind == .stage, jelly: kind == .water)
    o.leaveOutAdded()
    var p = SpeciesOptions()
    p.on = true
    p.count = 3
    p.spread = 0.5
    o.set(p, for: Probe.species)
    o.apply(to: scene)
    scene.clock.hour = hour
    for _ in 0..<steps { scene.advance(1 / 60) }
    scene.render()
    return scene
}

/// The probe in every scene: drawn, with colours that are numbers, in its room, the same twice, and by the clock.
/// Returns the fewest cells it drew in any of them.
func checkProbes() -> Int {
    var fewest = Int.max
    for kind in SceneKind.shown + [.stage, .water] {
        let scene = probeScene(kind, seed: 7, hour: 12, steps: 3000)
        guard let troupe = scene.troupe("probe") else {
            expect(false, "\(kind) has no probes")
            continue
        }
        expect(troupe.active.count == 3, "\(kind) has \(troupe.active.count) probes in the water, not 3")
        var drawn = 0
        for i in 0..<scene.buf.count where scene.buf.mat[i] == Mat.creature && scene.buf.glyph[i] != 0 {
            drawn += 1
            let c = scene.buf.color[i]
            expect(c.x.isFinite && c.y.isFinite && c.z.isFinite, "\(kind): a probe's cell has a colour that is not a number")
        }
        fewest = min(fewest, drawn)
        if arguments.contains("--verbose") { print("\(kind): the probes drew \(drawn) cells") }
        // seen from below, the water they have begins further from the eye than anywhere else
        expect(drawn >= (kind == .surface ? 100 : 150), "\(kind): the probes drew only \(drawn) cells")
        for (i, a) in troupe.active.enumerated() {
            let off = simd_length(scene.room.fit(a.pos, radius: a.radius) - a.pos)
            expect(off < 1e-3, "\(kind): probe \(i) is \(off) out of its room")
            expect(a.pos.x.isFinite && a.pos.y.isFinite && a.pos.z.isFinite, "\(kind): probe \(i) is nowhere")
        }
        let once = probeScene(kind, seed: 7, hour: 12, steps: 600)
        let again = probeScene(kind, seed: 7, hour: 12, steps: 600)
        let night = probeScene(kind, seed: 7, hour: 2, steps: 600)
        expect(fnv1a(once.cells) == fnv1a(again.cells), "\(kind): two runs with one seed differ")
        expect(fnv1a(once.cells) != fnv1a(night.cells), "\(kind): the probes at 2 at night do as at noon")
    }
    return fewest
}

extension SceneOptions {
    /// Every species added to the list left out: for the checks of what the first three do among themselves.
    mutating func leaveOutAdded() {
        for t in Creatures.added {
            var so = options(for: t.species)
            so.on = false
            set(so, for: t.species)
        }
    }
}

/// Every species added to the list out of the water from the start, even while the scene settles.
func withoutAdded(_ scene: ReefScene) {
    for t in Creatures.added { scene.troupe(t.species.key)?.shown = false }
}

/// Every species added to the list, not only the probe, in every scene it can be in, three of it there: it draws,
/// every colour it gives is a number, everyone of it is in the room, and two runs with one seed are the same. Returns
/// the fewest cells each drew in any scene, by its key.
@discardableResult
func checkAdded() -> [String: Int] {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    var fewest: [String: Int] = [:]
    for type in Creatures.added where type.species.key != Probe.species.key {
        let s = type.species
        func scene(_ kind: SceneKind, steps: Int) -> ReefScene {
            let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                                  density: layout.density, scattered: true)
            scene.showHUD = false
            var o = SceneKind.shown.contains(kind) ? kind.defaults : SceneOptions()
            var p = SpeciesOptions()
            p.on = true
            p.count = min(3, max(s.most, 1))
            p.spread = 0.5
            o.set(p, for: s)
            o.apply(to: scene)
            for _ in 0..<steps { scene.advance(1 / 60) }
            scene.render()
            return scene
        }
        for kind in SceneKind.shown + [.stage, .water] where s.realm != .floor || kind.hasFloor {
            let here = scene(kind, steps: 1800)
            guard let troupe = here.troupe(s.key) else {
                expect(false, "\(kind) has no \(s.names)")
                continue
            }
            let ids = Set(troupe.oids.joined())
            var drawn = 0
            for i in 0..<here.buf.count where here.buf.mat[i] == Mat.creature && ids.contains(Int(here.buf.oid[i])) {
                drawn += 1
                let c = here.buf.color[i]
                expect(c.x.isFinite && c.y.isFinite && c.z.isFinite, "\(kind): a cell of the \(s.names) has a colour that is not a number")
            }
            expect(drawn >= 20, "\(kind): the \(s.names) drew only \(drawn) cells")
            fewest[s.key] = min(fewest[s.key] ?? .max, drawn)
            for (i, a) in troupe.active.enumerated() {
                let p = a.pos, off = simd_length(here.room.contain(p, radius: 0, solids: false) - p)
                expect(p.x.isFinite && p.y.isFinite && p.z.isFinite && off < 1e-3, "\(kind): \(s.name) \(i) is \(off) out of the room")
            }
            expect(fnv1a(scene(kind, steps: 600).cells) == fnv1a(scene(kind, steps: 600).cells),
                   "\(kind): two runs of the \(s.names) with one seed differ")
        }
    }
    return fewest
}

/// With every animal in the water, no two are in one another at the end of a tick, by more than a fiftieth: the
/// trunks of two that walk taken across the floor; and no trunk is in the clam by more than a hundredth. And `Body` is
/// a value that says it as each animal does.
func checkKeepingApart() {
    for (kind, seed) in [(SceneKind.reef, UInt64(1234)), (.aquarium, 1234), (.aquarium, 7), (.aquarium, 11), (.forest, 1234)] {
        guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                              density: layout.density, scattered: true)
        var o = kind.defaults
        o.fish = true
        o.crab = true
        o.jelly = true
        o.fishCount = 3
        o.crabCount = 3
        o.jellyCount = 3
        var p = SpeciesOptions()
        p.on = true
        p.count = 3
        p.spread = 0.5
        p.amounts["tail"] = 1
        p.choices["gait"] = "dart"
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        var deepest: Float = 0, solid: Float = 0
        var who = "", inSolid = ""
        for tick in 0..<1500 {
            scene.advance(1 / 60)
            // those just switched on come in anywhere, and are given half a second to part
            guard tick >= 30 else { continue }
            let all = rods(scene)
            for (n, a) in all.enumerated() {
                let depth = scene.room.depth(a.pos + a.facing * a.reach, a.pos - a.facing * a.reach, radius: a.radius)
                if depth > solid {
                    solid = depth
                    inSolid = "\(a.id) at tick \(tick)"
                }
                for b in all[(n + 1)...] {
                    let flat = a.walks && b.walks ? V3(1, 0, 1) : V3(1, 1, 1)
                    let gap = segmentGap((a.pos + a.facing * a.reach) * flat, (a.pos - a.facing * a.reach) * flat,
                                         (b.pos + b.facing * b.reach) * flat, (b.pos - b.facing * b.reach) * flat)
                    let depth = a.radius + b.radius - gap
                    if depth > deepest {
                        deepest = depth
                        who = "\(a.id) in \(b.id)"
                    }
                }
            }
        }
        expect(deepest < 0.02, "\(kind): \(who) by \(deepest)")
        expect(solid <= 0.01, "\(kind) seed \(seed): \(inSolid) is in the clam by \(solid)")
        if arguments.contains("--verbose") { print("\(kind) \(seed): deepest \(deepest) (\(who)), in the clam \(solid) (\(inSolid))") }
    }

    let a = Body(species: "a", id: 1, pos: V3(0, 1, 0), vel: .zero, facing: V3(1, 0, 0), size: 1, radius: 0.2, reach: 0.5, heft: 1,
                 onFloor: true, alarm: 0, mood: "")
    let b = Body(species: "b", id: 2, pos: V3(0.6, 1.5, 0.3), vel: .zero, facing: V3(0, 0, 1), size: 1, radius: 0.1, reach: 0, heft: 1,
                 onFloor: true, alarm: 0, mood: "")
    let c = Body(species: "c", id: 3, pos: b.pos, vel: .zero, facing: b.facing, size: 1, radius: 0.1, reach: 0, heft: 1,
                 onFloor: false, alarm: 0, mood: "")
    // two that walk across the floor, a walker and a swimmer as they are
    expect(abs(a.gap(to: b) - (Float(0.1).squareRoot() - 0.3)) < 1e-5 && abs(a.gap(to: c) - (Float(0.35).squareRoot() - 0.3)) < 1e-5
           && abs(a.gap(to: b) - b.gap(to: a)) < 1e-6, "Body.gap: \(a.gap(to: b)) and \(a.gap(to: c))")
    expect(abs(a.gap(to: V3(-0.9, 1, 0), radius: 0.1) - 0.1) < 1e-5 && abs(a.gap(to: V3(0.2, 1.3, 0), radius: 0) - 0.1) < 1e-5,
           "Body.gap to a ball")
    let out = a.clear(V3(0.2, 1.1, 0), margin: 0.05)
    expect(a.clear(V3(0.2, 1.3, 0), margin: 0) == nil && out.map { abs($0.x - 0.2) < 1e-5 && abs($0.y - 1.25) < 1e-5 } == true,
           "Body.clear: \(String(describing: out))")
    // a value: nothing in it reaches the animal itself
    let held = Mirror(reflecting: a).children
    expect(held.allSatisfy { !(type(of: $0.value) is AnyObject.Type) } && !held.contains { $0.label == "mover" },
           "a Body holds more than values: \(held.compactMap(\.label))")
}

/// A species is woken once each time it is switched on, is told at its birth who of its kind came before it and
/// whether the scene was scattered, and on each step is shown everyone where they are now, those of a species
/// that stepped before it in this tick among them.
func checkTelling() {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    for scattered in [false, true] {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: .reef,
                              density: layout.density, scattered: scattered)
        guard let t = scene.troupe("probe") else { expect(false, "the reef has no probes"); continue }
        let probes = t.animals.compactMap { $0 as? Probe }
        for (i, p) in probes.enumerated() {
            expect(p.bornScattered == scattered, "probe \(i) was not told whether the scene was scattered")
            expect(p.kin.count == i && zip(p.kin, t.animals).allSatisfy { $0 === $1 }, "probe \(i) was not told who came before it")
        }
        func wakes() -> [Int] { probes.map(\.wakes) }
        expect(wakes().allSatisfy { $0 == 0 }, "the probes were woken before they were switched on")
        var o = SceneKind.reef.defaults
        o.jelly = true
        o.jellyCount = 3
        var p = SpeciesOptions()
        p.on = true
        p.count = 2
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        expect(wakes().allSatisfy { $0 == 1 }, "switched on, the probes were woken \(wakes()) times")
        for _ in 0..<30 {
            o.apply(to: scene)
            scene.advance(1 / 30)
        }
        expect(wakes().allSatisfy { $0 == 1 }, "left on, the probes were woken \(wakes()) times")
        p.on = false
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        scene.advance(1 / 30)
        p.on = true
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        expect(wakes().allSatisfy { $0 == 2 }, "switched off and on again, the probes were woken \(wakes()) times")
        // every time anyone is shown the others, each is where it is
        var lag: Float = 0, bodies = 0
        scene.bodiesShown = { shown in
            for b in shown {
                guard let t = scene.troupes.first(where: { $0.species.key == b.species }),
                      t.active.indices.contains(b.id - t.firstId) else { lag = .infinity; continue }
                lag = max(lag, simd_length(b.pos - t.active[t.active.startIndex + b.id - t.firstId].pos))
                bodies += 1
            }
        }
        for _ in 0..<60 { scene.advance(1 / 60) }
        scene.bodiesShown = nil
        let shown = probes.prefix(2)
        expect(shown.allSatisfy { $0.othersSeen > 0 } && bodies > 0, "the probes were shown nobody")
        expect(lag == 0, "an animal was shown another \(lag) from where it was")
    }
}

/// The species that came with the project, in order; the place is told of everyone in the water; a crab draws in full.
func checkOriginals() {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    func scene(_ kind: SceneKind, scattered: Bool, steps: Int = 2, cues: Bool = false, outline: Bool = false,
               added: Bool = true) -> ReefScene {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density, scattered: scattered, first: added ? { _ in } : withoutAdded)
        scene.keepsCues = cues
        var o = SceneKind.shown.contains(kind) ? kind.defaults : SceneOptions(fish: false, crab: true)
        if !added { o.leaveOutAdded() }
        o.fishCount = 3
        o.crabCount = 3
        o.jelly = false
        o.outline = outline
        o.apply(to: scene)
        for _ in 0..<steps { scene.advance(1 / 60) }
        scene.render()
        return scene
    }
    let reef = scene(.reef, scattered: false)
    let keys = Creatures.cameWith.map { $0.species.key }
    expect(keys == olderSpecies, "the species that came with the project are \(keys), in this order")
    guard let fish = reef.troupe(Fish.species.key), let crab = reef.troupe(Crab.species.key),
          reef.troupe(Jellyfish.species.key) != nil else { expect(false, "the reef has not every species that came with the project"); return }
    // everyone in the water in the order of the species, an added one's after the three fish and three crabs
    let movers = reef.place.movers, along = reef.troupes.flatMap { Array($0.active) }
    expect(fish.active.count == 3 && crab.active.count == 3 && movers.count == along.count
           && zip(movers, along).allSatisfy { $0.pos == $1.pos && $0.vel == $1.vel },
           "the place is told of its movers in another order")

    // every cell of a crab is a character, its legs drawn either way
    let crabIds = Set(crab.oids.joined())
    for outline in [false, true] {
        // nobody added stands in front of them
        let s = scene(.reef, scattered: true, steps: 600, outline: outline, added: false)
        var drawn = 0
        for i in 0..<s.buf.count where s.buf.mat[i] == Mat.creature && crabIds.contains(Int(s.buf.oid[i])) {
            drawn += 1
            expect(s.buf.glyph[i] != 0, "a crab's cell at \(i) has no character")
        }
        expect(drawn > 100, "the crabs drew only \(drawn) cells")
    }
}

/// What an animal stirs up and what could be heard of it go through the world: a crab digging raises silt from the
/// sand, and what it does is heard when the scene is asked to keep it, and listening changes nothing it does.
func checkStirsAndSounds() {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    func stage(cues: Bool) -> (scene: ReefScene, silt: Int) {
        let s = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: .stage,
                          density: layout.density)
        s.keepsCues = cues
        var o = SceneOptions(fish: false, crab: true)
        o.crabCount = 3
        o.jelly = false
        o.apply(to: s)
        var most = 0
        for _ in 0..<3600 {
            s.advance(1 / 60)
            most = max(most, s.siltCount)
        }
        s.render()
        return (s, most)
    }
    let quiet = stage(cues: false), heard = stage(cues: true)
    let kinds = Set(heard.scene.cues.map(\.kind))
    expect(quiet.scene.cues.isEmpty, "the crab was heard though nobody asked")
    expect(kinds.contains("dig") && kinds.contains("step") && kinds.contains("snap"), "the crab was heard doing only \(kinds.sorted())")
    expect(heard.silt > 20, "the crab raised no more than \(heard.silt) specks of silt at once")
    expect(quiet.silt == heard.silt && fnv1a(quiet.scene.cells) == fnv1a(heard.scene.cells), "listening to the crab changed what it did")
}

/// The engine gives out the ids, the same way for every species: each animal one run of object ids, one for each of
/// its species' parts, from 2048 up, above every id a place draws with and nobody else's; and a `Body.id` of its own.
func checkIds() {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    for kind in SceneKind.shown {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density, scattered: true)
        scene.showHUD = false
        var o = kind.defaults
        o.fish = true
        o.crab = true
        o.jelly = true
        o.fishCount = 3
        o.crabCount = 3
        o.jellyCount = 3
        var p = SpeciesOptions()
        p.on = true
        p.count = 3
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        for _ in 0..<120 { scene.advance(1 / 60) }
        scene.render()
        var taken: [Int: String] = [:]
        var bodies = Set<Int>()
        for t in scene.troupes {
            expect(t.oids.count == t.animals.count, "\(kind): \(t.species.key) has \(t.oids.count) runs of ids for \(t.animals.count)")
            for (i, ids) in t.oids.enumerated() {
                let who = "\(t.species.key) \(i)"
                expect(ids.count == t.species.parts && ids.lowerBound >= 2048, "\(kind): \(who) draws with the object ids \(ids)")
                for id in ids {
                    if let other = taken[id] { expect(false, "\(kind): \(who) draws with \(id), which is \(other)'s") }
                    taken[id] = who
                }
                expect(bodies.insert(t.firstId + i).inserted, "\(kind): \(who) has another's Body.id \(t.firstId + i)")
            }
        }
        var scenery = Set<UInt16>(), stray = Set<UInt16>()
        for i in 0..<scene.buf.count {
            let id = scene.buf.oid[i]
            switch scene.buf.mat[i] {
            case Mat.empty: break
            case Mat.creature: if taken[Int(id)] == nil { stray.insert(id) }
            default: scenery.insert(id)
            }
        }
        expect(scenery.allSatisfy { $0 < 2048 }, "\(kind): the place draws with \(scenery.filter { $0 >= 2048 }.sorted())")
        expect(stray.isEmpty, "\(kind): cells of animals with the object ids \(stray.sorted()), which are nobody's")
    }
}

/// What a troupe makes of a species, the same way for all of them: the first three of every order span the spread, the
/// largest is not the one with the most of any knob, the kelp forest has its three jellyfish not quite of one size
/// and the surface its three manta rays,
/// and each is as large in each scene as it always was.
func checkTroupes() {
    for type in Creatures.all {
        let s = type.species
        for (place, key) in [(0, "size")] + s.knobs.enumerated().map({ ($0.offset + 1, $0.element.key) }) {
            let at = Troupe.order(place, key)
            expect(at.count >= s.most && Set(at).count == at.count && at.first == 0 && Set(at.prefix(3)) == [0, 1, -1]
                   && (place == 0 ? at[1] == 1 : at[1] == -1),
                   "\(s.key) \(key): the order \(at) does not span the spread with its first three")
        }
    }
    let forest = SceneKind.forest.defaults.options(for: Jellyfish.species)
    expect(forest.on && forest.count == 3 && forest.spread == 0.25, "the kelp forest has \(forest.count) jellyfish spread \(forest.spread)")
    // the manta rays have a scene of their own, and are in no other until the user says so
    for kind in SceneKind.shown {
        let mantas = kind.defaults.options(for: Manta.species)
        expect(mantas.on == (kind == .surface), "\(kind): the manta rays are \(mantas.on ? "on" : "off") by default")
    }
    let passing = SceneKind.surface.defaults.options(for: Manta.species)
    expect(passing.count == 3 && passing.spread == 0.25 && Manta.species.most == 5,
           "under the surface there are \(passing.count) manta rays spread \(passing.spread), \(Manta.species.most) at the most")
    guard let layout = Layout(width: 640, height: 400, charSize: 1) else { fatalError("no layout for 640x400") }
    let usual: [(SceneKind, [String: Float])] = [
        (.reef, ["fish": 1.2, "crab": 0.28, "jelly": 0.7]), (.aquarium, ["fish": 0.52, "crab": 0.28, "jelly": 0.36]),
        (.forest, ["fish": 1.2, "crab": 0.28, "jelly": 0.7]), (.surface, ["fish": 1.2, "crab": 0.28, "jelly": 0.7, "manta": 1.6]),
    ]
    for (kind, sizes) in usual {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density)
        for (key, size) in sizes.sorted(by: { $0.key < $1.key }) {
            let made = scene.troupe(key)?.animals.first?.size ?? 0
            expect(abs(made - size) < 1e-5, "\(kind): a \(key) is \(made) across, not \(size)")
        }
    }
}
