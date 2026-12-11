// `make check` on every platform: that the scenes, their options and the settings
// file agree with one another, and that every scene draws.
import Foundation

func fnv1a(_ bytes: [UInt8]) -> String {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for b in bytes { hash = (hash ^ UInt64(b)) &* 0x100_0000_01b3 }
    let hex = String(hash, radix: 16)
    return String(repeating: "0", count: 16 - hex.count) + hex
}

// the option sets of a scene, as `frames` and `cells` draw it
func optionSets(of kind: SceneKind) -> [(name: String, options: SceneOptions, hidden: Set<Scenery>)] {
    let hiddenHere = Set(Scenery.allCases.filter { $0.scene == kind })
    let fromDefaults = SceneKind.shown.contains(kind) ? kind.defaults : SceneOptions(fish: true, crab: true, jelly: true)
    var full = fromDefaults
    full.fish = true; full.crab = true; full.jelly = true
    full.fishCount = 3; full.crabCount = 3; full.jellyCount = 3
    full.fishSize = 0.3; full.crabSize = -0.2; full.jellySize = 0.4
    full.fishSpread = 0.5; full.crabSpread = 0.5; full.jellySpread = 0.5
    full.lowest = 0.3; full.lowestSpread = 0.4; full.outline = true
    full.tentacles = 1.5; full.tentaclesSpread = 0.5
    full.arms = 0.8; full.armsSpread = 0.5
    full.weight = 0.5; full.weightSpread = 0.5
    var bare = fromDefaults
    bare.hidden = hiddenHere
    return [
        ("defaults", fromDefaults, []),
        ("full", full, []),
        ("bare", bare, hiddenHere),
    ]
}

// `frames`: every scene, option set and character size drawn at three moments, one line each
func printFrames() {
    for kind in SceneKind.allCases {
        for seed: UInt64 in [7, 1234] {
            for scattered in [false, true] {
                let sets = optionSets(of: kind)
                for pick in sets {
                    let sizes: [Double] = seed == 7 && !scattered && pick.name == "full" ? [1.0, 0.5] : [1.0]
                    for charSize in sizes {
                        guard let layout = Layout(width: 1280, height: 800, charSize: charSize) else { fatalError("no layout") }
                        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed,
                                              kind: kind, density: layout.density, scattered: scattered, hidden: pick.hidden)
                        scene.showHUD = false
                        pick.options.apply(to: scene)
                        for step in 1...900 {
                            scene.advance(1 / 30)
                            guard [60, 300, 900].contains(step) else { continue }
                            scene.render()
                            print("\(kind.rawValue) seed=\(seed) scattered=\(scattered ? 1 : 0) opts=\(pick.name) char=\(charSize) "
                                  + "step=\(step) chars=\(scene.charCount) cells=\(fnv1a(scene.cells)) "
                                  + "glow=\(fnv1a(scene.glow)) backdrop=\(fnv1a(scene.backdrop))")
                        }
                    }
                }
            }
        }
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "frames" {
    // `frames probe`: the same with a species added and left off, which must change nothing
    Creatures.with(arguments.dropFirst().first == "probe" ? [Probe.self] : []) { printFrames() }
    exit(0)
}
switch arguments.first {
case "cells" where arguments.count == 2:
    writeCells(arguments[1])
    exit(0)
case "celldiff" where arguments.count == 3:
    exit(compareCells(arguments[1], arguments[2]))
case "metrics" where (3...5).contains(arguments.count):
    guard let seeds = Int(arguments[1]), let minutes = Int(arguments[2]), seeds > 0, minutes > 0,
          let first = arguments.count >= 4 ? UInt64(arguments[3]) : 1,
          let hz = arguments.count == 5 ? Double(arguments[4]) : 60, hz >= 60 else { break }
    Creatures.with([Probe.self]) { printMetrics(seeds: seeds, minutes: minutes, first: first, hz: hz) }
    exit(0)
case "metrics-diff" where (3...4).contains(arguments.count):
    exit(diffMetrics(arguments[1], arguments[2], tolerances: arguments.count == 4 ? arguments[3] : nil))
case "shots" where arguments.count >= 3:
    guard let shot = ShotOptions(Array(arguments.dropFirst(3))) else {
        FileHandle.standardError.write("usage: build/check shots KEY DIR [--at SECONDS[,SECONDS...]] [--hour H] [--seed N] [--alone]\n"
                                       .data(using: .utf8)!)
        exit(2)
    }
    exit(writeShots(arguments[1], arguments[2], shot))
case "mesh" where arguments.count == 3:
    exit(writeMesh(arguments[1], arguments[2]))
case "fields" where arguments.count == 1:
    printFields()
    exit(0)
case "golden" where arguments.count == 2:
    writeGolden(arguments[1])
    exit(0)
default:
    break
}
switch arguments.first {
case "cells", "celldiff", "metrics", "metrics-diff":
    FileHandle.standardError.write(("usage: build/check cells DIR | build/check celldiff DIR_A DIR_B\n"
                                    + "       build/check metrics SEEDS MINUTES [FIRST_SEED [STEP_HZ]] | build/check metrics-diff BASE NEW [TOLERANCES]\n")
                                   .data(using: .utf8)!)
    exit(2)
default:
    break
}
var failures = 0
/// what failed, and in which check
var failed: [(check: String, what: String)] = []
var checking = "main"
func expect(_ ok: Bool, _ what: @autoclosure () -> String) {
    guard !ok else { return }
    let w = what()
    failures += 1
    failed.append((checking, w))
    print("FAIL: \(w)")
}

/// One check, its name kept with whatever fails in it.
func run<T>(_ name: String, _ check: () -> T) -> T {
    checking = name
    defer { checking = "main" }
    return check()
}

/// Whether a line names this word on its own, not as part of a longer one.
func names(_ line: String, _ word: String) -> Bool {
    var from = line.startIndex
    while let r = line.range(of: word, range: from..<line.endIndex) {
        let before = r.lowerBound == line.startIndex ? nil : line[line.index(before: r.lowerBound)]
        let after = r.upperBound == line.endIndex ? nil : line[r.upperBound]
        if !(before?.isLetter ?? false) && !(after?.isLetter ?? false) { return true }
        from = r.upperBound
    }
    return false
}

/// The checks some failures were in, each once, in the order they ran.
func checks(of these: [Int]) -> String {
    var seen: [String] = []
    for i in these where !seen.contains(failed[i].check) { seen.append(failed[i].check) }
    return seen.joined(separator: ", ")
}

/// The last lines of the check: one for each species added to the list, whether it passes and, if not, the checks
/// whose failures name it; then those that name none of them.
func summary(costs: [String: Double], drawn: [String: Int]) {
    let added = Creatures.added.map { $0.species }.filter { $0.key != Probe.species.key }
    var told = Set<Int>()
    for s in added {
        let words = [s.key, s.name, s.names]
        var mine: [Int] = []
        for (i, f) in failed.enumerated() where words.contains(where: { names(f.what, $0) }) { mine.append(i) }
        told.formUnion(mine)
        if let first = mine.first {
            print("\(s.key): FAILS \(mine.count) in \(checks(of: mine)); the first: \(failed[first].what.prefix(160))")
        } else {
            let cost = String(format: "%.1f", costs[s.key] ?? 0)
            print("\(s.key): \(failed.isEmpty ? "passes every check" : "no FAIL line names it"); each of "
                  + "\(min(3, max(s.most, 1))) costs \(cost) times a jellyfish, "
                  + "at least \(drawn[s.key] ?? 0) cells drawn in each scene")
        }
    }
    let rest = failed.indices.filter { !told.contains($0) }
    guard !rest.isEmpty else { return }
    print("\(rest.count) more FAIL lines above name no added animal, in \(checks(of: rest))"
          + (added.isEmpty ? "" : ": the first three or the engine fail with yours there"))
}

// before any species is added, what must not change has not
run("checkGolden", checkGolden)
run("checkPanel", checkPanel)

// the checks of an added species: one is added for all of them, and two more each for its own
Creatures.with([Probe.self]) {

    // one list of scenes, and everything else agrees with it
    let shown = SceneKind.shown.map(\.rawValue)
    expect(SceneChoice.allCases.map(\.rawValue) == shown + ["random"],
           "SceneChoice has \(SceneChoice.allCases.map(\.rawValue)); it should be the scenes \(shown) and random")
    for thing in Scenery.allCases {
        expect(SceneKind.shown.contains(thing.scene), "\(thing) belongs to \(thing.scene), which is not a scene that is shown")
    }
    for kind in SceneKind.shown {
        expect(!kind.title.isEmpty && !kind.tab.isEmpty, "\(kind) has no title")
    }
    expect(Set(SceneKind.shown.map(\.plistPrefix)).count == SceneKind.shown.count, "two scenes share a property list prefix")

    // every option has its own name, a sentence and a range
    run("checkSpecies", checkSpecies)
    for keys in [SceneOptions.fields.map(\.key), Preferences.fields.map(\.key)] {
        expect(Set(keys).count == keys.count, "an option's key is used twice: \(keys)")
    }
    for f in SceneOptions.fields { expect(f.doc.count > 5, "\(f.key) says nothing about itself") }
    for f in Preferences.fields { expect(f.doc.count > 5, "\(f.key) says nothing about itself") }

    // the settings file: the defaults read back without a problem, and so does every value changed
    let blank = SettingsFile.parse(SettingsFile.render(Preferences()))
    expect(blank.problems.isEmpty && blank.values == Preferences(), "the default settings file does not read back: \(blank.problems)")
    var changed = Preferences()
    changed.scene = SceneChoice.allCases[1]
    changed.volume = 0.35
    changed.fps = Preferences.rates.last ?? 30
    for (i, kind) in SceneKind.shown.enumerated() {
        var o = changed.options(for: kind)
        o.fish.toggle()
        o.fishCount = 2 + i
        o.tentacles = 0.5 + Float(i) / 4
        // the ends of a range read back too
        o.fishSize = -0.95
        o.crabSize = 2
        o.hidden = Set(Scenery.allCases.filter { $0.scene == kind }.prefix(1))
        changed.set(o, for: kind)
    }
    let back = SettingsFile.parse(SettingsFile.render(changed))
    expect(back.problems.isEmpty && back.values == changed, "changed settings do not read back: \(back.problems)")
    let text = SettingsFile.render(Preferences())
    run("checkSpeciesOptions", checkSpeciesOptions)

    // a whole number far out of its range, or no number at all, does not stop the program; nor is a number that is
    // not one kept, to be handed to a scene
    for f in SceneOptions.fields + SceneKind.shown.flatMap({ SceneOptions.fields(for: $0).dropFirst(SceneOptions.fields.count) }) {
        for v in [1e300, -1e300, Double.nan, Double.infinity, -Double.infinity] {
            var o = SceneKind.reef.defaults
            f.put(&o, .number(v))
            switch (f.kind, f.get(o)) {
            case (.whole(let r), .whole(let n)): expect(r.contains(n), "\(f.key) set to \(v) is \(n)")
            case (.number, .number(let d)): expect(d.isFinite && f.accepts(.number(d)), "\(f.key) set to \(v) is \(d)")
            default: break
            }
        }
    }
    for f in Preferences.fields {
        for v in [1e300, -1e300, Double.nan, Double.infinity] {
            var p = Preferences()
            f.put(&p, .number(v))
            switch (f.kind, f.get(p)) {
            case (.whole(let r), .whole(let n)): expect(r.contains(n), "\(f.key) set to \(v) is \(n)")
            case (.wholes(let all), .whole(let n)): expect(all.contains(n), "\(f.key) set to \(v) is \(n)")
            case (.number, .number(let d)): expect(d.isFinite && f.accepts(.number(d)), "\(f.key) set to \(v) is \(d)")
            default: break
            }
        }
    }
    let huge = SettingsFile.parse("fps = 1e30\nidleMinutes = -1e30\n[reef]\nfishCount = 1e30\njellyCount = 1e30\nprobeCount = -1e30\n")
    let hugeReef = huge.values.options(for: .reef)
    expect(huge.problems.count == 5 && huge.values.fps == Preferences().fps && huge.values.idleMinutes == 0
           && hugeReef.fishCount == Fish.species.most && hugeReef.jellyCount == Jellyfish.species.most
           && hugeReef.options(for: Probe.species).count == 1,
           "whole numbers far out of range are not read as the nearest they can be: \(huge.problems)")
    for kind in SceneKind.shown { expect(text.contains("[\(kind.rawValue)]"), "the settings file has no [\(kind.rawValue)]") }

    // every scene draws, with its own defaults, at a few sizes of character
    for kind in SceneKind.shown {
        for charSize in [0.5, 1.0] {
            guard let layout = Layout(width: 1280, height: 800, charSize: charSize) else {
                expect(false, "no layout for 1280x800"); continue
            }
            let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                                  density: layout.density, scattered: true)
            kind.defaults.apply(to: scene)
            for _ in 0..<60 { scene.advance(1 / 30) }
            scene.render()
            expect(scene.charCount > layout.cols * layout.rows / 50,
                   "\(kind) at character size \(charSize) drew only \(scene.charCount) characters")
        }
    }

    run("checkFlags", checkFlags)
    let knobs = run("checkPlaces", checkPlaces)
    let costs = run("checkCost", checkCost)
    let cost = costs.values.max() ?? 0
    run("checkPen", checkPen)
    run("checkIds", checkIds)
    run("checkTroupes", checkTroupes)
    run("checkContain", checkContain)
    let probes = run("checkProbes", checkProbes)
    let drawn = run("checkAdded", checkAdded)
    run("checkKeepingApart", checkKeepingApart)
    run("checkTelling", checkTelling)
    run("checkOriginals", checkOriginals)
    run("checkStirsAndSounds", checkStirsAndSounds)
    run("checkStarts", checkStarts)
    run("checkFansChangeNobody", checkFansChangeNobody)
    let alone = run("checkNewcomersChangeNobody", checkNewcomersChangeNobody)
    let astray = Creatures.with([Ball.self]) { run("checkShadows", checkShadows) }
    let shade = Creatures.with([Ball.self]) { run("checkFloorShade", checkFloorShade) }
    let faults = Creatures.with([Rogue.self]) { run("checkRogue", checkRogue) }
    let pace = run("checkSmallJellyfish", checkSmallJellyfish)
    let resized = run("checkJellyfishResize", checkJellyfishResize)
    let haze = run("checkSiltHaze", checkSiltHaze)
    let flight = run("checkFlight", checkFlight)

    if failures > 0 {
        summary(costs: costs, drawn: drawn)
        print("\(failures) failed")
        exit(1)
    }
    defer { summary(costs: costs, drawn: drawn) }
    let first = Creatures.cameWith.count
    let addedFields = Creatures.added.flatMap({ SceneOptions.fields(of: $0.species) }).count
    print("common: \(SceneKind.shown.count) scenes, \(SceneOptions.fields.count - addedFields) options each and \(Preferences.fields.count) "
          + "for all of them agree, the settings file reads back, whole numbers out of range are kept in it, every scene draws; "
          + "\(knobs) knobs of the places' own are kept in their ranges and are in their own scene's settings, listing and flags only; "
          + "\(first) species that came with the project \(first == 1 ? "lives" : "live") on the Creature interface, "
          + "\(first == 1 ? "keeps its" : "keep their") keys, and what they stir up and what is heard of them goes through the world; each animal draws "
          + "from dice of its own: with the sea fans "
          + "hidden every fish and jellyfish goes the same way, and a jellyfish or a probe come to fish and crabs change nothing "
          + "they do before they come near them, for as long as \(String(format: "%.1f", alone)) s; every animal draws with object "
          + "ids the scene gives it, above those of every place, and its size in each scene, the order it is spread in and whether "
          + "it is in the water while the scene settles come from what its species says of itself; "
          + "each place's room holds a body out of the sand, the clam and the glass; "
          + "\(Creatures.added.count) added species with \(addedFields) options of its own "
          + "costs \(String(format: "%.1f", cost)) times what a jellyfish does, "
          + "reads back, is woken once each time it is switched on, is told who came before it and where everyone is now, "
          + "draws \(probes) cells or more in every scene, keeps to its room; no two animals of any kinds are in one another, nor any in the clam; "
          + "whoever is low over the sand darkens it under them, \(String(format: "%.3f", astray)) from where the light puts the "
          + "shadow, and high in the water not at all; a crab's shadow is about as large as the crab seen from the light, and "
          + "drawing everyone again for the light changes nothing anyone does; what stands in a place keeps its light "
          + "from the floor, worked out once and the same however late: the sand round the anemone gets "
          + "\(String(format: "%.2f", shade.pool)) of it, the sand before a stone \(String(format: "%.2f", shade.lee)) more than past "
          + "it, away from the lamp; "
          + "a pen writes only its own parts' cells, nearer than what is there; "
          + "nothing an animal hands the scene that is not a number, or is out of all measure, in any of \(faults) places it can, "
          + "stops it, dims the glow or reaches another animal; the smallest jellyfish swim at \(String(format: "%.2f", pace.small)) "
          + "at most, those of the usual size at \(String(format: "%.2f", pace.usual)), and one made as small or as large as "
          + "it can be in the middle of a run goes on at \(String(format: "%.2f", resized)) of the pace of its new size at most; "
          + "thinned-out silt in front of a body takes \(haze.hazed) of its cells towards the colour of the dust and leaves "
          + "their characters, and behind one changes none of \(haze.behind); at an OLED drift of 0 the eye is where it was, "
          + "at 10 the middle of each place goes as far as the place lets it, in columns across, up and down, over an hour: "
          + flight.map { "\($0.kind) \(String(format: "%.1f, %.1f, %.1f", $0.across, $0.up, $0.down))" }.joined(separator: ", ")
          + ", inside what the place built, and nobody does anything else for it")
}
