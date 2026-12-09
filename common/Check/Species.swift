// The checks of the added species: what each says about itself, its options, and the probe in every scene.
import Foundation
#if canImport(simd)
import simd
#endif

func allOf(_ s: String, _ allowed: (Unicode.Scalar) -> Bool) -> Bool { s.unicodeScalars.allSatisfy(allowed) }
func lowerLetter(_ c: Unicode.Scalar) -> Bool { c >= "a" && c <= "z" }
func lowerOrDigit(_ c: Unicode.Scalar) -> Bool { lowerLetter(c) || (c >= "0" && c <= "9") }

/// Each species' keys are well formed and its options' keys are nobody else's.
func checkSpecies() {
    var keys = Set(SceneOptions.builtIn.map(\.key))
    var species = Set<String>()
    for type in Creatures.all {
        let s = type.species
        expect((3...16).contains(s.key.count) && allOf(s.key, lowerOrDigit),
               "species key \(s.key): 3 to 16 lower-case letters and digits")
        expect(species.insert(s.key).inserted, "two species are called \(s.key)")
        expect(!s.name.isEmpty && !s.names.isEmpty && !s.title.isEmpty, "\(s.key) has no name")
        expect(s.about.count > 5, "\(s.key) says nothing about itself")
        expect((1...9).contains(s.most), "\(s.key): most is \(s.most), not 1...9")
        expect((1...32).contains(s.parts), "\(s.key): parts is \(s.parts), not 1...32")
        expect(s.size.isFinite && s.size > 0, "\(s.key) has no size")
        expect(s.heft.isFinite && s.heft > 0, "\(s.key) has no heft")
        var knobs = Set<String>()
        for k in s.knobs {
            expect((3...12).contains(k.key.count) && allOf(k.key, lowerLetter), "\(s.key) knob \(k.key): 3 to 12 lower-case letters")
            expect(knobs.insert(k.key).inserted, "\(s.key) has two knobs called \(k.key)")
            expect(!k.title.isEmpty && k.about.count > 5, "\(s.key) knob \(k.key) says nothing about itself")
            switch k.kind {
            case .amount(let r):
                expect(r.contains(0) && r.lowerBound.isFinite && r.upperBound.isFinite, "\(s.key) knob \(k.key): its range must hold 0")
            case .choice(let words):
                expect(!words.isEmpty && Set(words).count == words.count && !words.contains(""),
                       "\(s.key) knob \(k.key): its words must be there and differ")
            }
        }
        for f in SceneOptions.fields(of: s) {
            expect(keys.insert(f.key).inserted, "\(s.key): the option \(f.key) has a key that is already used")
            expect(f.doc.count > 5, "\(f.key) says nothing about itself")
        }
    }
    // the macOS property list keeps every scene's options in one place, the scene's prefix in front (Settings.key)
    var plist = Set(Preferences.fields.map(\.key))
    for kind in SceneKind.shown {
        for f in SceneOptions.fields {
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
        for kind in SceneKind.shown {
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
    wild.choices["gait"] = "fly"
    var w = start
    w.set(wild, for: s)
    let kept = w.options(for: s)
    expect(kept.count == s.most && kept.size == 0 && kept.amounts == ["tail": 1] && kept.choices.isEmpty,
           "the probe's options are not kept within their ranges: \(kept)")
}

/// Fish, crab and jellyfish as the scene has them in the water, for the check of who is in whom.
func rods(_ scene: ReefScene) -> [(id: String, pos: V3, facing: V3, radius: Float, reach: Float)] {
    var all: [(id: String, pos: V3, facing: V3, radius: Float, reach: Float)] = []
    if scene.showFish {
        for (i, f) in scene.school.prefix(scene.fishCount).enumerated() { all.append(("fish \(i)", f.pos, f.F, 0.27 * f.size, 0.45 * f.size)) }
    }
    if scene.showCrab && scene.place.walkable {
        for (i, c) in scene.crabs.prefix(scene.crabCount).enumerated() { all.append(("crab \(i)", c.pos, c.F, 0.62 * c.W, 0)) }
    }
    if scene.showJelly {
        for (i, j) in scene.bloom.prefix(scene.jellyCount).enumerated() { all.append(("jelly \(i)", j.pos, j.axis, 0.42 * j.size, 0)) }
    }
    for t in scene.troupes {
        for (i, a) in t.active.enumerated() { all.append(("\(t.species.key) \(i)", a.pos, a.facing, a.radius, a.reach)) }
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
                          density: layout.density, scattered: true)
    scene.showHUD = false
    var o = SceneKind.shown.contains(kind) ? kind.defaults : SceneOptions(fish: false, crab: kind == .stage, jelly: kind == .water)
    var p = SpeciesOptions()
    p.on = true
    p.count = 6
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
        expect(troupe.active.count == 6, "\(kind) has \(troupe.active.count) probes in the water, not 6")
        var drawn = 0
        for i in 0..<scene.buf.count where scene.buf.mat[i] == Mat.creature && scene.buf.glyph[i] != 0 {
            drawn += 1
            let c = scene.buf.color[i]
            expect(c.x.isFinite && c.y.isFinite && c.z.isFinite, "\(kind): a probe's cell has a colour that is not a number")
        }
        fewest = min(fewest, drawn)
        if arguments.contains("--verbose") { print("\(kind): the probes drew \(drawn) cells") }
        expect(drawn >= 150, "\(kind): the probes drew only \(drawn) cells")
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

/// With every animal in the water, no probe is in another body at the end of a step.
func checkKeepingApart() {
    for kind in [SceneKind.reef, .aquarium] {
        guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 1234, kind: kind,
                              density: layout.density, scattered: true)
        var o = kind.defaults
        o.fish = true
        o.crab = true
        o.jelly = true
        o.fishCount = 5
        o.crabCount = 5
        o.jellyCount = 5
        var p = SpeciesOptions()
        p.on = true
        p.count = 6
        p.spread = 0.5
        p.amounts["tail"] = 1
        p.choices["gait"] = "dart"
        o.set(p, for: Probe.species)
        o.apply(to: scene)
        var deepest: Float = 0
        var who = ""
        for _ in 0..<1500 {
            scene.advance(1 / 60)
            let all = rods(scene)
            for a in all where a.id.hasPrefix("probe") {
                for b in all where b.id != a.id {
                    let gap = segmentGap(a.pos + a.facing * a.reach, a.pos - a.facing * a.reach,
                                         b.pos + b.facing * b.reach, b.pos - b.facing * b.reach)
                    let depth = a.radius + b.radius - gap
                    if depth > deepest {
                        deepest = depth
                        who = "\(a.id) in \(b.id)"
                    }
                }
            }
        }
        expect(deepest < 0.02, "\(kind): \(who) by \(deepest)")
        if arguments.contains("--verbose") { print("\(kind): deepest \(deepest) (\(who))") }
    }
}
