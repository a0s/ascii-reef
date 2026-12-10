import Foundation

/// One species alone, to look at it close: on bare sand if it walks, in open water if it swims, nobody else there,
/// and a key for each thing that can be turned about it. `make -C common creature NAME=<key>` shows it.
struct Stand {
    let species: Species
    private(set) var options: SpeciesOptions
    private let block: Panel.Block

    init?(key: String) {
        guard let s = Creatures.all.map({ $0.species }).first(where: { $0.key == key }) else { return nil }
        species = s
        block = Panel.block(s, tools: true)
        var o = SpeciesOptions()
        o.on = true
        options = o
    }

    /// the scene it is shown in
    var kind: SceneKind { species.realm == .floor ? .stage : .water }

    /// The scene's options: this species as set, and no other.
    var cast: SceneOptions {
        var o = SceneOptions()
        o.set(options, for: species)
        return o
    }

    /// two keys for each slider after the size, one for each choice
    private static let pairs: [(down: Character, up: Character)] = [("[", "]"), (",", "."), (";", "'"), ("<", ">"), ("{", "}")]
    private static let flips: [Character] = ["o", "p", "k", "l", "u"]

    private var sliders: [Panel.Slider] {
        block.rows.compactMap { if case .slider(let s) = $0, s.key != SceneOptions.key(species, "size") { return s }; return nil }
    }
    private var choices: [Panel.Choice] { block.rows.compactMap { if case .choice(let c) = $0 { return c }; return nil } }

    /// What a key does to it; false for a key it has no use for.
    mutating func press(_ key: Character) -> Bool {
        if let n = key.wholeNumberValue, (1...9).contains(n) {
            options.count = min(n, block.counts.upperBound)
        } else if key == "-" || key == "=" {
            options.size = min(max(options.size + (key == "-" ? -0.05 : 0.05), SceneOptions.sizes.lowerBound), SceneOptions.sizes.upperBound)
        } else if let i = Stand.pairs.firstIndex(where: { $0.down == key || $0.up == key }), i < sliders.count {
            let s = sliders[i], by = (s.range.upperBound - s.range.lowerBound) / 20
            s.put(&options, min(max(s.get(options) + (key == Stand.pairs[i].down ? -by : by), s.range.lowerBound), s.range.upperBound))
        } else if let i = Stand.flips.firstIndex(of: key), i < choices.count {
            let c = choices[i]
            c.put(&options, (c.get(options) + 1) % max(c.items.count, 1))
        } else {
            return false
        }
        options = options.allowed(for: species)
        return true
    }

    /// The keys and what each is set to now, for the status line.
    var help: String {
        var parts = ["[1-9] \(options.count)", "[-=] size \(String(format: "%+.0f%%", options.size * 100))"]
        for (s, keys) in zip(sliders, Stand.pairs) { parts.append("[\(keys.down)\(keys.up)] \(s.title) \(s.shows(s.get(options)))") }
        for (c, key) in zip(choices, Stand.flips) { parts.append("[\(key)] \(c.title): \(c.items[min(c.get(options), c.items.count - 1)])") }
        return parts.joined(separator: "  ")
    }
}
