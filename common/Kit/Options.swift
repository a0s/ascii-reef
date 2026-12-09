import Foundation

/// Which scene the saver shows: one of them every time, or any of them at random.
enum SceneChoice: String, CaseIterable {
    case reef, aquarium, forest, random
}

/// A value as it is stored: in the macOS property list or the Linux settings file.
enum Stored: Equatable {
    case flag(Bool)
    case whole(Int)
    case number(Double)
    case word(String)
    case words([String])

    /// what a property list or a parser hands over
    init?(_ any: Any?) {
        #if canImport(ObjectiveC)
        // a property list's numbers and booleans are all NSNumber, and 1 would pass for a Bool
        if let n = any as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() { self = .flag(n.boolValue) }
            else if CFNumberIsFloatType(n) { self = .number(n.doubleValue) }
            else { self = .whole(n.intValue) }
            return
        }
        #endif
        switch any {
        case let v as Bool: self = .flag(v)
        case let v as Int: self = .whole(v)
        case let v as Double: self = .number(v)
        case let v as Float: self = .number(Double(v))
        case let v as String: self = .word(v)
        case let v as [String]: self = .words(v)
        default: return nil
        }
    }

    var any: Any {
        switch self {
        case .flag(let v): return v
        case .whole(let v): return v
        case .number(let v): return Float(v)
        case .word(let v): return v
        case .words(let v): return v
        }
    }

    var double: Double? {
        switch self {
        case .whole(let v): return Double(v)
        case .number(let v): return v
        default: return nil
        }
    }
}

/// One setting: its name where it is stored, what it means and what it can be.
struct Field<Root> {
    enum Kind {
        case flag
        case whole(ClosedRange<Int>)
        /// one of these numbers
        case wholes([Int])
        case number(ClosedRange<Double>)
        /// one of these words
        case word([String])
        /// some of these words
        case words([String])
    }

    let key: String
    let doc: String
    let kind: Kind
    let get: (Root) -> Stored
    let put: (inout Root, Stored) -> Void

    static func flag(_ key: String, _ doc: String, _ at: WritableKeyPath<Root, Bool>) -> Field {
        Field(key: key, doc: doc, kind: .flag, get: { .flag($0[keyPath: at]) }) { root, v in
            if case .flag(let b) = v { root[keyPath: at] = b }
        }
    }

    static func whole(_ key: String, _ doc: String, _ range: ClosedRange<Int>, _ at: WritableKeyPath<Root, Int>) -> Field {
        Field(key: key, doc: doc, kind: .whole(range), get: { .whole($0[keyPath: at]) }) { root, v in
            if let d = v.double { root[keyPath: at] = min(max(Int(d.rounded()), range.lowerBound), range.upperBound) }
        }
    }

    static func number(_ key: String, _ doc: String, _ range: ClosedRange<Float>, _ at: WritableKeyPath<Root, Float>) -> Field {
        Field(key: key, doc: doc, kind: .number(Double(range.lowerBound)...Double(range.upperBound)),
              get: { .number(Double($0[keyPath: at])) }) { root, v in
            if let d = v.double { root[keyPath: at] = min(max(Float(d), range.lowerBound), range.upperBound) }
        }
    }

    /// Whether `value` is of the kind this field holds and within its range.
    func accepts(_ value: Stored) -> Bool {
        switch (kind, value) {
        case (.flag, .flag): return true
        case (.whole(let r), .whole(let v)): return r.contains(v)
        case (.wholes(let all), .whole(let v)): return all.contains(v)
        // in Float, as it is kept: -0.95 read from the file is a hair below Float(-0.95)
        case (.number(let r), _): return value.double.map { r.contains(Double(Float($0))) } ?? false
        case (.word(let all), .word(let v)): return all.contains(v)
        case (.words(let all), .words(let v)): return v.allSatisfy(all.contains)
        default: return false
        }
    }
}

/// What one scene has of its own; each scene keeps its own.
struct SceneOptions: Equatable {
    var fish: Bool
    var crab: Bool
    /// The lowest level the fish swims at, as a share of the highest:
    /// 0 lets it go all the way down, 1 keeps it at the top.
    var lowest: Float = 0
    /// The crab's legs drawn with an outline and a filling, not as strokes.
    var outline = false
    var fishCount = 1
    var crabCount = 1
    /// next to the size the scene gives them: -0.95...2
    var fishSize: Float = 0
    var crabSize: Float = 0
    /// How far those of a kind are from one another in something, either way: 0...0.5.
    /// Of a size and of what is given next to the usual that is a share of it; of the lowest level, of the way up.
    var fishSpread: Float = 0
    var lowestSpread: Float = 0
    var crabSpread: Float = 0
    var tentaclesSpread: Float = 0
    var armsSpread: Float = 0
    var weightSpread: Float = 0
    var jelly = false
    var jellyCount = 1
    var jellySize: Float = 0
    var jellySpread: Float = 0
    /// how long the jellyfish's tentacles are next to the usual: -0.9...3
    var tentacles: Float = 0
    /// how large the arms round its mouth are next to the usual: -0.9...2
    var arms: Float = 0
    /// how much heavier than the water it is next to the usual: -0.8...1
    var weight: Float = 0
    /// what stands or grows there that is left out
    var hidden: Set<Scenery> = []
    /// the added species (common/Creatures), by key: only those not as `SpeciesOptions()` has them
    private(set) var cast: [String: SpeciesOptions] = [:]

    private static let spread = "How far they are from one another in this, either way: 0 all alike, 0.5 the most."
    private static let size = "Next to the size the scene gives: 0 the usual, -0.5 half, 1 twice."
    static let sizes: ClosedRange<Float> = -0.95...2
    static let spreads: ClosedRange<Float> = 0...0.5

    func options(for species: Species) -> SpeciesOptions { cast[species.key] ?? SpeciesOptions() }

    /// Kept as the species allows, and not at all when it is all as by default.
    mutating func set(_ options: SpeciesOptions, for species: Species) {
        let o = options.allowed(for: species)
        cast[species.key] = o == SpeciesOptions() ? nil : o
    }

    /// The options of the scenes that are the same for every scene, then those of each added species.
    static var fields: [Field<SceneOptions>] {
        Creatures.all.isEmpty ? builtIn : builtIn + Creatures.all.flatMap { fields(of: $0.species) }
    }

    static let builtIn: [Field<SceneOptions>] = [
        .flag("fish", "The clownfish.", \.fish),
        .whole("fishCount", "How many clownfish.", 1...5, \.fishCount),
        .number("fishSize", size, -0.95...2, \.fishSize),
        .number("fishSpread", spread, 0...0.5, \.fishSpread),
        .number("lowest", "The lowest level the fish swims at, as a share of the highest: 0 all the way down, 1 at the top.",
                0...1, \.lowest),
        .number("lowestSpread", spread, 0...0.5, \.lowestSpread),
        .flag("crab", "The crab.", \.crab),
        .whole("crabCount", "How many crabs.", 1...5, \.crabCount),
        .number("crabSize", size, -0.95...2, \.crabSize),
        .number("crabSpread", spread, 0...0.5, \.crabSpread),
        .flag("outline", "The crab's legs outlined and filled (true) or drawn as strokes (false).", \.outline),
        .flag("jelly", "The moon jellyfish.", \.jelly),
        .whole("jellyCount", "How many jellyfish.", 1...5, \.jellyCount),
        .number("jellySize", size, -0.95...2, \.jellySize),
        .number("jellySpread", spread, 0...0.5, \.jellySpread),
        .number("tentacles", "How long a jellyfish's tentacles are next to the usual: 0 the usual, -0.9 short, 3 long.",
                -0.9...3, \.tentacles),
        .number("tentaclesSpread", spread, 0...0.5, \.tentaclesSpread),
        .number("arms", "How large the arms round its mouth are next to the usual: 0 the usual, -0.9 small, 2 large.",
                -0.9...2, \.arms),
        .number("armsSpread", spread, 0...0.5, \.armsSpread),
        .number("weight", "How much heavier than the water it is next to the usual: -0.8 light, 0 the usual, 1 heavy.",
                -0.8...1, \.weight),
        .number("weightSpread", spread, 0...0.5, \.weightSpread),
        Field(key: "hidden", doc: "What stands or grows there that is left out.",
              kind: .words(Scenery.allCases.map(\.rawValue)),
              get: { .words($0.hidden.map(\.rawValue).sorted()) }) { o, v in
            if case .words(let all) = v { o.hidden = Set(all.compactMap(Scenery.init)) }
        },
    ]

    /// Whatever `source` has a value for replaces what is here.
    mutating func take(_ source: (String) -> Any?) {
        for f in SceneOptions.fields { if let v = Stored(source(f.key)) { f.put(&self, v) } }
    }

    var saved: [String: Any] {
        var all: [String: Any] = [:]
        for f in SceneOptions.fields { all[f.key] = f.get(self).any }
        return all
    }

    func apply(to scene: ReefScene) {
        for type in Creatures.all {
            let s = type.species
            guard let t = scene.troupe(s.key) else { continue }
            let o = options(for: s)
            t.shown = o.on
            t.count = o.count
            if t.scale != 1 + o.size { t.scale = 1 + o.size }
            if t.spread != o.spread { t.spread = o.spread }
            for k in s.knobs {
                switch k.kind {
                case .amount: t.set(k.key, amount: o.amounts[k.key] ?? 0, spread: o.spreads[k.key] ?? 0)
                case .choice(let words): t.set(k.key, choice: o.choices[k.key] ?? words.first ?? "")
                }
            }
        }
        scene.lowest = lowest
        scene.showFish = fish
        scene.showCrab = crab
        for c in scene.crabs where c.outlinedLegs != outline { c.outlinedLegs = outline }
        scene.fishCount = fishCount
        scene.crabCount = crabCount
        scene.lowestSpread = lowestSpread
        scene.showJelly = jelly
        scene.jellyCount = jellyCount
        // these rebuild what they size
        if scene.fishScale != 1 + fishSize { scene.fishScale = 1 + fishSize }
        if scene.fishSpread != fishSpread { scene.fishSpread = fishSpread }
        if scene.crabScale != 1 + crabSize { scene.crabScale = 1 + crabSize }
        if scene.crabSpread != crabSpread { scene.crabSpread = crabSpread }
        if scene.jellyScale != 1 + jellySize { scene.jellyScale = 1 + jellySize }
        if scene.jellySpread != jellySpread { scene.jellySpread = jellySpread }
        if scene.tentacles != 1 + tentacles { scene.tentacles = 1 + tentacles }
        if scene.tentaclesSpread != tentaclesSpread { scene.tentaclesSpread = tentaclesSpread }
        if scene.mouthArms != 1 + arms { scene.mouthArms = 1 + arms }
        if scene.mouthArmsSpread != armsSpread { scene.mouthArmsSpread = armsSpread }
        if scene.jellyWeight != 1 + weight { scene.jellyWeight = 1 + weight }
        if scene.jellyWeightSpread != weightSpread { scene.jellyWeightSpread = weightSpread }
    }
}

/// What one scene has of an added species: as the user has set it, 0 being the usual in each amount.
struct SpeciesOptions: Equatable {
    var on = false
    var count = 1
    var size: Float = 0
    var spread: Float = 0
    /// by the knob's key
    var amounts: [String: Float] = [:]
    var spreads: [String: Float] = [:]
    var choices: [String: String] = [:]

    /// Within the ranges the species gives, with nothing kept that is as by default.
    func allowed(for s: Species) -> SpeciesOptions {
        func within(_ x: Float, _ r: ClosedRange<Float>) -> Float { x.isFinite ? min(max(x, r.lowerBound), r.upperBound) : 0 }
        var o = SpeciesOptions(on: on, count: min(max(count, 1), max(s.most, 1)), size: within(size, SceneOptions.sizes),
                               spread: within(spread, SceneOptions.spreads))
        for k in s.knobs {
            switch k.kind {
            case .amount(let r):
                if let v = amounts[k.key].map({ within($0, r) }), v != 0 { o.amounts[k.key] = v }
                if let v = spreads[k.key].map({ within($0, SceneOptions.spreads) }), v != 0 { o.spreads[k.key] = v }
            case .choice(let words):
                if let w = choices[k.key], words.contains(w), w != words.first { o.choices[k.key] = w }
            }
        }
        return o
    }
}

extension SceneOptions {
    /// What a species' options are called where they are kept: its key, then the option's name with a capital.
    static func key(_ species: Species, _ what: String = "") -> String {
        species.key + what.prefix(1).uppercased() + what.dropFirst()
    }

    private static func field(_ key: String, _ doc: String, _ kind: Field<SceneOptions>.Kind, _ s: Species,
                              get: @escaping (SpeciesOptions) -> Stored,
                              put: @escaping (inout SpeciesOptions, Stored) -> Void) -> Field<SceneOptions> {
        Field(key: key, doc: doc, kind: kind, get: { get($0.options(for: s)) }) { root, v in
            var o = root.options(for: s)
            put(&o, v)
            root.set(o, for: s)
        }
    }

    private static func range(_ r: ClosedRange<Float>) -> Field<SceneOptions>.Kind {
        .number(Double(r.lowerBound)...Double(r.upperBound))
    }

    /// Every option of an added species, made from what it says about itself.
    static func fields(of s: Species) -> [Field<SceneOptions>] {
        var all: [Field<SceneOptions>] = [
            field(key(s), s.about, .flag, s, get: { .flag($0.on) }) { o, v in
                if case .flag(let b) = v { o.on = b }
            },
            field(key(s, "count"), "How many \(s.names).", .whole(1...max(s.most, 1)), s, get: { .whole($0.count) }) { o, v in
                if let d = v.double { o.count = Int(min(max(d.rounded(), 0), 99)) }
            },
            field(key(s, "size"), size, range(sizes), s, get: { .number(Double($0.size)) }) { o, v in
                if let d = v.double { o.size = Float(d) }
            },
            field(key(s, "spread"), spread, range(spreads), s, get: { .number(Double($0.spread)) }) { o, v in
                if let d = v.double { o.spread = Float(d) }
            },
        ]
        for k in s.knobs {
            switch k.kind {
            case .amount(let r):
                all.append(field(key(s, k.key), k.about, range(r), s, get: { .number(Double($0.amounts[k.key] ?? 0)) }) { o, v in
                    if let d = v.double { o.amounts[k.key] = Float(d) }
                })
                all.append(field(key(s, k.key + "Spread"), spread, range(spreads), s,
                                 get: { .number(Double($0.spreads[k.key] ?? 0)) }) { o, v in
                    if let d = v.double { o.spreads[k.key] = Float(d) }
                })
            case .choice(let words):
                all.append(field(key(s, k.key), k.about, .word(words), s, get: { .word($0.choices[k.key] ?? words.first ?? "") }) { o, v in
                    if case .word(let w) = v { o.choices[k.key] = w }
                })
            }
        }
        return all
    }
}

/// Everything the user can choose, with its defaults: what "Options…" shows on
/// macOS and what the settings file holds elsewhere.
struct Preferences: Equatable {
    var scene = SceneChoice.random
    var music = true
    var volume: Float = 0.6
    var hud = false
    /// The size of the characters, as a share of the default: smaller
    /// characters make a finer grid, with more columns and rows.
    var charSize: Float = 1
    var fps = 30
    /// Linux: how long nothing is touched before the idle service starts the saver, 0 never;
    /// macOS has its own setting for it in System Settings
    var idleMinutes = 2
    /// each scene's own options, from `SceneKind.defaults`
    private var perScene = Dictionary(uniqueKeysWithValues: SceneKind.shown.map { ($0, $0.defaults) })

    /// Wide on purpose, to play with: the renderer stops at characters 2 pixels
    /// wide, and a scene needs a few dozen columns to be one.
    static let charSizes: ClosedRange<Float> = 0.05...2
    /// how many frames a second there are to choose from
    static let rates = [30, 60]

    static let fields: [Field<Preferences>] = [
        Field(key: "scene", doc: "Which scene: " + SceneChoice.allCases.map(\.rawValue).joined(separator: ", ")
                + "; random is any of them each time.",
              kind: .word(SceneChoice.allCases.map(\.rawValue)), get: { .word($0.scene.rawValue) }) { p, v in
            if case .word(let w) = v, let c = SceneChoice(rawValue: w) { p.scene = c }
        },
        .flag("music", "Play the ambient music.", \.music),
        .number("volume", "How loud the music is: 0 to 1.", 0...1, \.volume),
        .flag("hud", "Show the status line in the corner.", \.hud),
        .number("charSize", "The size of the characters next to the default: 0.5 half as large, for a finer grid; 2 twice.",
                charSizes, \.charSize),
        Field(key: "fps", doc: "Frames a second: 30 or 60.", kind: .wholes(rates), get: { .whole($0.fps) }) { p, v in
            if let d = v.double, rates.contains(Int(d)) { p.fps = Int(d) }
        },
        .whole("idleMinutes", "Linux: minutes with nothing touched before the screen saver starts, 0 never (macOS sets this in System Settings).",
               0...60, \.idleMinutes),
    ]

    func options(for kind: SceneKind) -> SceneOptions { perScene[kind] ?? kind.defaults }

    mutating func set(_ options: SceneOptions, for kind: SceneKind) { perScene[kind] = options }

    /// Whatever `source` has a value for replaces what is here; `source` takes
    /// a scene (nil for the settings of all of them) and a key.
    mutating func take(_ source: (SceneKind?, String) -> Any?) {
        for f in Preferences.fields { if let v = Stored(source(nil, f.key)) { f.put(&self, v) } }
        for kind in SceneKind.shown {
            var o = options(for: kind)
            o.take { source(kind, $0) }
            set(o, for: kind)
        }
    }
}
