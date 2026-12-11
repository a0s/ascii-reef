// What must not change while the options windows, the flags and the site are made from the species: the settings
// file, the keys of the macOS property list and the keys the site finds options by, as they were before. A species
// added to the list brings keys of its own: they are left out, so only what was there is held to its copy.
import Foundation

/// The settings file of the defaults and of a full set, the property list's keys and the site's option keys, without
/// what any added species brings.
func goldenTexts() -> [(name: String, text: String)] {
    let added = Set(Creatures.added.flatMap { SceneOptions.fields(of: $0.species).map(\.key) })
    let keys = SceneOptions.fields.map(\.key).filter { !added.contains($0) }
    /// a setting's lines run to the blank line after it; those of an added species go
    func without(_ text: String) -> String {
        text.components(separatedBy: "\n\n").filter { block in
            guard let last = block.split(separator: "\n").last, let eq = last.range(of: " = ") else { return true }
            return !added.contains(String(last[..<eq.lowerBound]))
        }.joined(separator: "\n\n")
    }
    var full = Preferences()
    full.scene = .aquarium
    full.music = false
    full.volume = 0.3
    full.hud = true
    full.charSize = 0.8
    full.fps = 60
    full.oledDrift = 2.5
    full.idleMinutes = 5
    for kind in SceneKind.shown {
        if let o = optionSets(of: kind).first(where: { $0.name == "full" })?.options { full.set(o, for: kind) }
    }
    // each scene's own keys: what every scene has, then the knobs of its place
    let plist = Preferences.fields.map(\.key) + SceneKind.shown.flatMap { kind in
        SceneOptions.fields(for: kind).map(\.key).filter { !added.contains($0) }.map { kind.plistKey($0) }
    }
    return [("settings-default.toml", without(SettingsFile.render(Preferences()))),
            ("settings-full.toml", without(SettingsFile.render(full))),
            ("plist-keys.txt", plist.joined(separator: "\n") + "\n"),
            ("site-keys.txt", keys.joined(separator: " ") + "\n")]
}

/// `build/check golden DIR` writes them; the check reads them from `Check/golden`.
func writeGolden(_ dir: String) {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, text) in goldenTexts() { FileManager.default.createFile(atPath: dir + "/" + name, contents: Data(text.utf8)) }
}

/// Each is as its golden copy has it, to the character.
func checkGolden() {
    for (name, text) in goldenTexts() {
        let path = "Check/golden/" + name
        guard let data = FileManager.default.contents(atPath: path) else {
            expect(false, "no golden copy at \(path)")
            continue
        }
        let want = String(decoding: data, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false)
        let got = text.split(separator: "\n", omittingEmptySubsequences: false)
        let at = zip(want, got).enumerated().first { $0.element.0 != $0.element.1 }?.offset
            ?? (want.count == got.count ? nil : min(want.count, got.count))
        expect(at == nil, "\(name) is not its golden copy from line \((at ?? 0) + 1): \(at.map { $0 < got.count ? String(got[$0]) : "(ends)" } ?? "")")
    }
}

/// The options windows as they were drawn by hand, row by row: what `Panel` makes of the three species must be that,
/// but for the crab's block coming before the jellyfish's and the crab's legs offering "Strokes" first.
func checkPanel() {
    typealias Row = (title: String, range: ClosedRange<Float>?, step: Float?, shows: String, spread: String, tip: String?)
    let jelly = "a jellyfish"
    let table: [(title: String, fits: [SceneKind], rows: [Row])] = [
        ("Fish", [.reef, .aquarium, .forest, .surface], [
            ("Fish's lowest", 0...1, 0.01, "0.25", "±0.10", "How far down the fish swims, as a share of its highest level: "
                + "0.00 lets it go all the way down, 1.00 keeps it at the top."),
            ("Fish size", -0.95...2, 0.001, "+25.0%", "±10.0%", nil)]),
        ("Crab", [.reef, .aquarium], [
            ("Crab's legs", nil, nil, "Strokes Outlined", "", "How the crab's legs are drawn: with an outline and a filling, "
                + "like its claws (true), or as strokes that run along them (false)."),
            ("Crab size", -0.95...2, 0.001, "+25.0%", "±10.0%", nil)]),
        ("Jellyfish", [.reef, .aquarium, .forest, .surface], [
            ("Jellyfish size", -0.95...2, 0.001, "+25.0%", "±10.0%", nil),
            ("Tentacles", -0.9...3, 0.01, "+25%", "±10.0%",
             "How long the tentacles round the edge of \(jelly)'s bell are, next to a moon jellyfish's own short ones."),
            ("Mouth arms", -0.9...2, 0.01, "+25%", "±10.0%", "How large the four frilled arms that hang from the middle of \(jelly) are."),
            ("Weight", -0.8...1, 0.05, "+25%", "±10.0%", "How much heavier than the water \(jelly) is. A lighter one hangs in the "
                + "water between beats and swims gently; a heavier one sinks sooner and has to beat harder and more often.")]),
    ]
    let blocks = Panel.blocks.filter { olderSpecies.contains($0.species.key) }
    expect(blocks.map(\.title) == table.map(\.title), "the windows' blocks are \(blocks.map(\.title))")
    for (b, want) in zip(blocks, table) {
        expect(b.counts == 1...9, "\(b.title): how many is \(b.counts)")
        expect(SceneKind.shown.filter(b.fits) == want.fits, "\(b.title) fits \(SceneKind.shown.filter(b.fits))")
        expect(b.rows.count == want.rows.count, "\(b.title) has \(b.rows.count) rows")
        for (row, w) in zip(b.rows, want.rows) {
            switch row {
            case .slider(let s):
                expect(s.title == w.title && s.range == w.range && s.step == w.step && s.shows(0.25) == w.shows
                       && s.spreadShows(0.1) == w.spread && s.tip == w.tip, "\(b.title): the slider \(s.title) is not \(w.title)'s")
            case .choice(let c):
                expect(c.title == w.title && c.items.joined(separator: " ") == w.shows && c.tip == w.tip,
                       "\(b.title): the choice \(c.title) is not \(w.title)'s")
            }
        }
    }
    expect(Panel.spreadTip.hasPrefix("With more than one") && Panel.reset == "Sizes to 0%" && Panel.count == "How many",
           "the windows' own words have changed")

    // every row reaches what the old windows set, and "Sizes to 0%" sets back what theirs did
    var full = optionSets(of: .reef)[1].options
    var each = full
    for b in blocks {
        var o = each.options(for: b.species)
        for row in b.rows {
            if case .slider(let s) = row {
                s.put(&o, s.range.upperBound)
                s.putSpread(&o, 0.5)
            }
        }
        each.set(o, for: b.species)
    }
    expect(each.lowest == 1 && each.fishSize == 2 && each.crabSize == 2 && each.jellySize == 2 && each.tentacles == 3
           && each.arms == 2 && each.weight == 1 && each.lowestSpread == 0.5 && each.fishSpread == 0.5 && each.crabSpread == 0.5
           && each.jellySpread == 0.5 && each.tentaclesSpread == 0.5 && each.armsSpread == 0.5 && each.weightSpread == 0.5,
           "a slider of the windows sets something other than it did")
    var old = full
    old.fishSize = 0; old.crabSize = 0; old.jellySize = 0; old.tentacles = 0; old.arms = 0; old.weight = 0
    old.fishSpread = 0; old.lowestSpread = 0; old.crabSpread = 0; old.jellySpread = 0
    old.tentaclesSpread = 0; old.armsSpread = 0; old.weightSpread = 0
    for b in blocks {
        var o = full.options(for: b.species)
        b.reset(&o)
        full.set(o, for: b.species)
    }
    expect(full == old, "\"Sizes to 0%\" sets back something other than it did")

    // every row is kept under a key of the settings, which the site sets it by
    Creatures.with([Probe.self]) {
        let keys = Set(SceneOptions.fields.map(\.key))
        for b in Panel.blocks {
            var all = [b.key, b.countKey]
            for row in b.rows {
                switch row {
                case .slider(let s): all += [s.key, s.spreadKey]
                case .choice(let c): all.append(c.key)
                }
            }
            expect(all.allSatisfy(keys.contains), "\(b.title): a row of the windows is kept under no key: \(all.filter { !keys.contains($0) })")
        }
    }

    // an added species gets a block of its own, a slider or a choice for every knob
    Creatures.with([Probe.self]) {
        let probe = Panel.blocks.last
        expect(probe?.species.key == Probe.species.key && probe?.rows.count == Probe.species.knobs.count + 1,
               "an added species has no block of its own in the windows")
    }
}

/// What every command line takes besides its own flags: `--set` in the settings file's words, for all scenes or one,
/// and `--<animal> N` for every species, the added one too; a wrong one says so.
func checkFlags() {
    var flags = SceneFlags()
    var args = ["--set", "reef.fishCount=3", "--set", "music=off", "--probe", "4", "--no-crab", "--set", "aquarium.hidden=clam"]
    do {
        while !args.isEmpty {
            let a = args.removeFirst()
            expect(try flags.take(a, &args), "\(a) is not taken")
        }
    } catch { expect(false, "a right flag is refused: \(error)") }
    var p = Preferences()
    flags.apply(to: &p)
    let reef = p.options(for: .reef), tank = p.options(for: .aquarium)
    expect(!p.music && reef.fishCount == 3 && tank.fishCount == Preferences().options(for: .aquarium).fishCount,
           "--set does not set what it names, where it names it")
    expect(SceneKind.shown.allSatisfy { p.options(for: $0).options(for: Probe.species).on && p.options(for: $0).options(for: Probe.species).count == 4
                                         && !p.options(for: $0).crab }, "--probe 4 and --no-crab are not in every scene")
    expect(tank.hidden == [.clam] && reef.hidden.isEmpty, "--set aquarium.hidden reaches another scene")
    for bad in [["--set", "nonsense=1"], ["--set", "fishCount=99"], ["--probe", "10"], ["--set", "fps=45"], ["--set", "nope.fish=on"],
                ["--set", "music"]] {
        var f = SceneFlags(), rest = Array(bad.dropFirst())
        expect((try? f.take(bad[0], &rest)) == nil, "\(bad.joined(separator: " ")) is taken")
    }
    var f = SceneFlags(), none: [String] = []
    expect((try? f.take("--frobnicate", &none)) == false, "a flag of nobody's is taken")
}

/// The knobs of each scene's own place: every one has a key no other option of its scene has, a sentence and a usual
/// value within its range; it is kept within that range, and at its usual when it is given no number; the settings
/// file, `--print-options` and `--set` have it in its own scene and in no other; and the windows have a slider for it.
/// Returns how many knobs there are.
func checkPlaces() -> Int {
    var count = 0
    var changed = Preferences()
    for kind in SceneKind.shown {
        let knobs = kind.place.knobs
        count += knobs.count
        let keys = SceneOptions.fields(for: kind).map(\.key)
        expect(Set(keys).count == keys.count, "\(kind): an option's key is used twice: \(keys)")
        expect(keys.count == SceneOptions.fields.count + knobs.count, "\(kind) has \(keys.count) options for \(knobs.count) knobs")
        var o = changed.options(for: kind)
        for (i, k) in knobs.enumerated() {
            expect(k.key.count >= 3 && k.key.count <= 12 && k.key.allSatisfy { $0 >= "a" && $0 <= "z" },
                   "\(kind): the knob \(k.key) is not 3...12 lower-case letters")
            expect(k.title.count > 2 && k.about.count > 5, "\(kind): the knob \(k.key) says nothing about itself")
            expect(k.range.contains(k.usual) && k.step > 0 && k.range.lowerBound < k.range.upperBound,
                   "\(kind): the knob \(k.key) has no usual value in a range of its own")
            expect(!Preferences.fields.contains { $0.key == k.key }, "\(kind): the knob \(k.key) has the key of a setting of the saver")
            var t = SceneOptions()
            expect(t.value(of: k) == k.usual, "\(kind): \(k.key) is \(t.value(of: k)) before anyone turns it")
            for (given, kept) in [(k.range.upperBound + 1e6, k.range.upperBound), (k.range.lowerBound - 1e6, k.range.lowerBound),
                                  (Float.nan, k.usual), (Float.infinity, k.usual)] {
                t.set(given, for: k)
                expect(t.value(of: k) == kept, "\(kind): \(k.key) given \(given) is \(t.value(of: k)), not \(kept)")
            }
            t.set(k.usual, for: k)
            expect(t == SceneOptions(), "\(kind): \(k.key) at its usual is kept as if it were not")
            // an end of its range that is not its usual, for the file to read back
            o.set(k.usual == k.range.upperBound || (i % 2 == 0 && k.usual != k.range.lowerBound) ? k.range.lowerBound : k.range.upperBound,
                  for: k)
        }
        changed.set(o, for: kind)
        let turns = Panel.settings.first { $0.kind == kind }?.turns ?? []
        expect(turns.map(\.key) == knobs.map(\.key), "\(kind): the windows have sliders for \(turns.map(\.key)), not for its knobs")
        for (t, k) in zip(turns, knobs) {
            var p = SceneOptions()
            t.put(&p, k.range.upperBound)
            expect(t.get(p) == k.range.upperBound && p.value(of: k) == k.range.upperBound && t.shows(k.usual) == k.shows(k.usual),
                   "\(kind): the slider of \(k.key) does not set it")
        }
    }
    let back = SettingsFile.parse(SettingsFile.render(changed))
    expect(back.problems.isEmpty && back.values == changed, "the places' knobs do not read back from the settings file: \(back.problems)")

    // a knob is in the section, the listing and the property list of its own scene, and of no other
    let text = SettingsFile.render(changed)
    var section = "", lines: [String: Set<String>] = [:]
    for line in text.split(separator: "\n") where !line.hasPrefix("#") {
        if line.hasPrefix("[") { section = String(line.dropFirst().dropLast()) }
        else if let eq = line.range(of: " = ") { lines[section, default: []].insert(String(line[..<eq.lowerBound])) }
    }
    for kind in SceneKind.shown {
        let own = Set(kind.place.knobs.map(\.key))
        for other in SceneKind.shown {
            let has = Set(other.place.knobs.map(\.key))
            let listed = Set(changed.options(for: other).listing(in: other).split(separator: "\n").compactMap { $0.split(separator: " ").first.map(String.init) })
            for key in own {
                expect((lines[other.rawValue] ?? []).contains(key) == has.contains(key),
                       "\(key) of \(kind) is \(has.contains(key) ? "not " : "")in [\(other)] of the settings file")
                expect(listed.contains(key) == has.contains(key), "\(key) of \(kind) is \(has.contains(key) ? "not " : "")listed for \(other)")
                expect((changed.options(for: other).saved(in: other)[key] != nil) == has.contains(key),
                       "\(key) of \(kind) is \(has.contains(key) ? "not " : "")saved for \(other)")
            }
        }
    }

    // read from a file, one out of its range is the nearest it can be and is reported; one of another scene is unknown
    for kind in SceneKind.shown {
        guard let k = kind.place.knobs.first else { continue }
        let far = SettingsFile.parse("[\(kind.rawValue)]\n\(k.key) = 1e30\n")
        expect(far.problems.count == 1 && far.values.options(for: kind).value(of: k) == k.range.upperBound,
               "\(kind): \(k.key) far out of its range is \(far.values.options(for: kind).value(of: k)): \(far.problems)")
        for other in SceneKind.shown where !other.place.knobs.contains(where: { $0.key == k.key }) {
            let lost = SettingsFile.parse("[\(other.rawValue)]\n\(k.key) = \(k.usual)\n")
            expect(lost.problems.count == 1 && lost.values == Preferences(), "\(k.key) of \(kind) is read in [\(other)]")
            var f = SceneFlags(), rest = ["\(other.rawValue).\(k.key)=\(k.usual)"]
            expect((try? f.take("--set", &rest)) == nil, "--set \(other.rawValue).\(k.key) is taken")
        }
        // on a command line: with its scene in front or without, and never out of its range
        let to = k.usual == k.range.lowerBound ? k.range.upperBound : k.range.lowerBound
        for name in ["\(kind.rawValue).\(k.key)", k.key] {
            var f = SceneFlags(), rest = ["\(name)=\(to)"]
            expect((try? f.take("--set", &rest)) == true, "--set \(name)=\(to) is not taken")
            var p = Preferences()
            f.apply(to: &p)
            expect(p.options(for: kind).value(of: k) == to, "--set \(name)=\(to) leaves it at \(p.options(for: kind).value(of: k))")
            for other in SceneKind.shown where other != kind { expect(p.options(for: other) == Preferences().options(for: other), "--set \(name) changes \(other)") }
        }
        var f = SceneFlags(), rest = ["\(kind.rawValue).\(k.key)=\(k.range.upperBound + 1000)"]
        expect((try? f.take("--set", &rest)) == nil, "--set takes \(k.key) out of its range")
    }
    return count
}

/// `build/check fields`: every key the macOS property list can hold, a line each, for `reefctl`: the key, what it is
/// (flag, whole LO HI, wholes A,B, number LO HI, word A,B, words A,B) and its default, with tabs between.
func printFields() {
    func line<R>(_ key: String, _ kind: Field<R>.Kind, _ fallback: Stored, words: [String]? = nil) -> String {
        let what: String
        switch kind {
        case .flag: what = "flag"
        case .whole(let r): what = "whole\t\(r.lowerBound) \(r.upperBound)"
        case .wholes(let all): what = "wholes\t" + all.map(String.init).joined(separator: ",")
        case .number(let r): what = "number\t\(r.lowerBound) \(r.upperBound)"
        case .word(let all): what = "word\t" + all.joined(separator: ",")
        case .words(let all): what = "words\t" + (words ?? all).joined(separator: ",")
        }
        let value: String
        switch fallback {
        case .flag(let b): value = b ? "true" : "false"
        case .whole(let n): value = String(n)
        case .number(let d): value = String(d)
        case .word(let w): value = w
        case .words(let all): value = all.joined(separator: ",")
        }
        return "\(key)\t\(what)\t\(value)"
    }
    let defaults = Preferences()
    for f in Preferences.fields { print(line(f.key, f.kind, f.get(defaults))) }
    for kind in SceneKind.shown {
        let o = defaults.options(for: kind)
        let here = Scenery.allCases.filter { $0.scene == kind }.map(\.rawValue)
        for f in SceneOptions.fields(for: kind) {
            print(line(kind.plistKey(f.key), f.kind, f.get(o), words: f.key == "hidden" ? here : nil))
        }
    }
}
