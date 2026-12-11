import Foundation

/// The options of every species as the options windows lay them out, made from what each says of itself: a block for
/// each in the order of `Creatures.all`, its box with how many, then a row for each thing that can be set about it,
/// every slider with a spread under it. What is its own (a level, a choice) comes first, then its size, then what is
/// next to the usual.
enum Panel {
    /// A slider: what it is called, its range and step, how its value is shown, and where it is kept.
    struct Slider {
        /// what it and its spread are kept under in the settings
        let key: String, spreadKey: String
        let title: String
        let tip: String?
        let range: ClosedRange<Float>
        let step: Float
        let shows: (Float) -> String
        let get: (SpeciesOptions) -> Float
        let put: (inout SpeciesOptions, Float) -> Void
        /// the spread under it, how it is shown and where it is kept
        let spreadShows: (Float) -> String
        let spread: (SpeciesOptions) -> Float
        let putSpread: (inout SpeciesOptions, Float) -> Void
    }

    /// A choice between words, shown with a capital, the species' own first.
    struct Choice {
        let key: String
        let title: String
        let tip: String?
        let items: [String]
        let get: (SpeciesOptions) -> Int
        let put: (inout SpeciesOptions, Int) -> Void
    }

    enum Row {
        case slider(Slider)
        case choice(Choice)
    }

    struct Block {
        let species: Species
        let rows: [Row]
        var title: String { species.title }
        /// what whether it is there and how many are kept under in the settings
        var key: String { SceneOptions.key(species) }
        var countKey: String { SceneOptions.key(species, "count") }
        var counts: ClosedRange<Int> { 1...max(species.most, 1) }
        /// whether it can be in this scene at all: one that walks needs a floor
        func fits(_ kind: SceneKind) -> Bool { species.realm != .floor || kind.hasFloor }

        /// What "Sizes to 0%" sets back: its size and every amount to the usual, every spread to 0. A level stays.
        func reset(_ o: inout SpeciesOptions) {
            o.size = 0
            o.spread = 0
            o.spreads = [:]
            for k in species.knobs { if case .amount = k.kind { o.amounts[k.key] = nil } }
        }
    }

    /// A slider of the place itself: one of its knobs, with no spread under it.
    struct Turn {
        let key: String
        let title: String
        let tip: String
        let range: ClosedRange<Float>
        let step: Float
        let shows: (Float) -> String
        let get: (SceneOptions) -> Float
        let put: (inout SceneOptions, Float) -> Void
    }

    /// A choice of the place itself: one of its knobs that is one of a few words, by their names in a menu.
    struct Pick {
        let key: String
        let title: String
        let tip: String
        let items: [String]
        let get: (SceneOptions) -> Int
        let put: (inout SceneOptions, Int) -> Void
    }

    enum PlaceRow {
        case turn(Turn)
        case pick(Pick)
    }

    /// The knobs of a scene's own place, in a block of their own over the animals': none for most scenes.
    struct Setting {
        let kind: SceneKind
        let rows: [PlaceRow]
        var title: String { kind.place.title }
        var turns: [Turn] { rows.compactMap { if case .turn(let t) = $0 { return t } else { return nil } } }
        var picks: [Pick] { rows.compactMap { if case .pick(let p) = $0 { return p } else { return nil } } }
    }

    /// Those scenes that have any, in the order of the tabs.
    static var settings: [Setting] {
        SceneKind.shown.compactMap { kind in
            let knobs = kind.place.knobs
            guard !knobs.isEmpty else { return nil }
            return Setting(kind: kind, rows: knobs.map { k in
                switch k.kind {
                case .number(let range, _, let step, _):
                    return .turn(Turn(key: k.key, title: k.title, tip: k.about, range: range, step: step, shows: k.shows,
                                      get: { $0.value(of: k) }, put: { $0.set($1, for: k) }))
                case .choice(let all):
                    return .pick(Pick(key: k.key, title: k.title, tip: k.about, items: all.map(\.title),
                                      get: { o in k.words.firstIndex(of: o.word(of: k)) ?? 0 },
                                      put: { o, i in o.set(k.words[min(max(i, 0), k.words.count - 1)], for: k) }))
                }
            })
        }
    }

    static let count = "How many"
    static let spread = "Spread"
    static let spreads = SceneOptions.spreads
    static let spreadStep: Float = 0.001
    static let spreadTip = "With more than one: how far they are from one another in this, either way. "
        + "The first stays as set above; no two things are spread the same way round."
    static let reset = "Sizes to 0%"

    static var blocks: [Block] { Creatures.all.map { block($0.species) } }

    /// `tools`: with the knobs that are for the tools alone.
    static func block(_ s: Species, tools: Bool = false) -> Block {
        func percent(_ format: String) -> (Float) -> String { { String(format: format, $0 * 100) } }
        var own: [Row] = [], next: [Row] = []
        for k in s.knobs where tools || !k.tool {
            let stem = k.storedKey ?? SceneOptions.key(s, k.key)
            switch k.kind {
            case .level(let r, let usual):
                own.append(.slider(Slider(key: stem, spreadKey: stem + "Spread", title: k.title, tip: k.about, range: r,
                                          step: k.step ?? 0.01, shows: { String(format: "%.2f", $0) },
                                          get: { $0.amounts[k.key] ?? usual }, put: { $0.amounts[k.key] = $1 },
                                          spreadShows: { String(format: "±%.2f", $0) },
                                          spread: { $0.spreads[k.key] ?? 0 }, putSpread: { $0.spreads[k.key] = $1 })))
            case .amount(let r):
                next.append(.slider(Slider(key: stem, spreadKey: stem + "Spread", title: k.title, tip: k.about, range: r,
                                           step: k.step ?? 0.01, shows: percent("%+.0f%%"),
                                           get: { $0.amounts[k.key] ?? 0 }, put: { $0.amounts[k.key] = $1 },
                                           spreadShows: percent("±%.1f%%"),
                                           spread: { $0.spreads[k.key] ?? 0 }, putSpread: { $0.spreads[k.key] = $1 })))
            case .choice(let words) where !words.isEmpty:
                own.append(.choice(Choice(key: stem, title: k.title, tip: k.about,
                                          items: words.map { $0.prefix(1).uppercased() + $0.dropFirst() },
                                          get: { o in o.choices[k.key].flatMap(words.firstIndex) ?? 0 },
                                          put: { o, i in o.choices[k.key] = words[min(max(i, 0), words.count - 1)] })))
            case .choice:
                break
            }
        }
        let size = Slider(key: SceneOptions.key(s, "size"), spreadKey: SceneOptions.key(s, "spread"), title: s.title + " size",
                          tip: nil, range: SceneOptions.sizes, step: 0.001, shows: percent("%+.1f%%"),
                          get: { $0.size }, put: { $0.size = $1 },
                          spreadShows: percent("±%.1f%%"), spread: { $0.spread }, putSpread: { $0.spread = $1 })
        return Block(species: s, rows: own + [.slider(size)] + next)
    }
}
