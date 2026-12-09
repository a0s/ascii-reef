/// The options of the fish, the crab and the jellyfish by the names the options windows, the terminal and the site
/// have for them, until the options windows are made from the species.
extension SceneOptions {
    init(fish: Bool, crab: Bool) {
        self.init()
        self.fish = fish
        self.crab = crab
    }

    init(fish: Bool, crab: Bool, jelly: Bool, jellyCount: Int = 1, jellySpread: Float = 0) {
        self.init(fish: fish, crab: crab)
        self.jelly = jelly
        self.jellyCount = jellyCount
        self.jellySpread = jellySpread
    }

    private func of<T>(_ s: Species, _ at: KeyPath<SpeciesOptions, T>) -> T { options(for: s)[keyPath: at] }

    private mutating func of<T>(_ s: Species, _ at: WritableKeyPath<SpeciesOptions, T>, _ value: T) {
        var o = options(for: s)
        o[keyPath: at] = value
        set(o, for: s)
    }

    private func knob(_ s: Species, _ key: String) -> Float { options(for: s).amounts[key] ?? 0 }
    private func knobSpread(_ s: Species, _ key: String) -> Float { options(for: s).spreads[key] ?? 0 }

    private mutating func knob(_ s: Species, _ key: String, _ value: Float) {
        var o = options(for: s)
        o.amounts[key] = value
        set(o, for: s)
    }

    private mutating func knobSpread(_ s: Species, _ key: String, _ value: Float) {
        var o = options(for: s)
        o.spreads[key] = value
        set(o, for: s)
    }

    /// a choice of two words, as the flag it is kept as: true for the second
    private func flag(_ s: Species, _ key: String) -> Bool {
        guard case .choice(let words)? = s.knobs.first(where: { $0.key == key })?.kind, words.count == 2 else { return false }
        return options(for: s).choices[key] == words[1]
    }

    private mutating func flag(_ s: Species, _ key: String, _ value: Bool) {
        guard case .choice(let words)? = s.knobs.first(where: { $0.key == key })?.kind, words.count == 2 else { return }
        var o = options(for: s)
        o.choices[key] = words[value ? 1 : 0]
        set(o, for: s)
    }

    var fish: Bool {
        get { of(Fish.species, \.on) }
        set { of(Fish.species, \.on, newValue) }
    }
    var fishCount: Int {
        get { of(Fish.species, \.count) }
        set { of(Fish.species, \.count, newValue) }
    }
    var fishSize: Float {
        get { of(Fish.species, \.size) }
        set { of(Fish.species, \.size, newValue) }
    }
    var fishSpread: Float {
        get { of(Fish.species, \.spread) }
        set { of(Fish.species, \.spread, newValue) }
    }
    /// The lowest level the fish swims at, as a share of the highest: 0 lets it go all the way down, 1 keeps it at the top.
    var lowest: Float {
        get { knob(Fish.species, "lowest") }
        set { knob(Fish.species, "lowest", newValue) }
    }
    var lowestSpread: Float {
        get { knobSpread(Fish.species, "lowest") }
        set { knobSpread(Fish.species, "lowest", newValue) }
    }

    var crab: Bool {
        get { of(Crab.species, \.on) }
        set { of(Crab.species, \.on, newValue) }
    }
    var crabCount: Int {
        get { of(Crab.species, \.count) }
        set { of(Crab.species, \.count, newValue) }
    }
    var crabSize: Float {
        get { of(Crab.species, \.size) }
        set { of(Crab.species, \.size, newValue) }
    }
    var crabSpread: Float {
        get { of(Crab.species, \.spread) }
        set { of(Crab.species, \.spread, newValue) }
    }
    /// The crab's legs drawn with an outline and a filling, not as strokes.
    var outline: Bool {
        get { flag(Crab.species, "outline") }
        set { flag(Crab.species, "outline", newValue) }
    }

    var jelly: Bool {
        get { of(Jellyfish.species, \.on) }
        set { of(Jellyfish.species, \.on, newValue) }
    }
    var jellyCount: Int {
        get { of(Jellyfish.species, \.count) }
        set { of(Jellyfish.species, \.count, newValue) }
    }
    var jellySize: Float {
        get { of(Jellyfish.species, \.size) }
        set { of(Jellyfish.species, \.size, newValue) }
    }
    var jellySpread: Float {
        get { of(Jellyfish.species, \.spread) }
        set { of(Jellyfish.species, \.spread, newValue) }
    }
    var tentacles: Float {
        get { knob(Jellyfish.species, "tentacles") }
        set { knob(Jellyfish.species, "tentacles", newValue) }
    }
    var tentaclesSpread: Float {
        get { knobSpread(Jellyfish.species, "tentacles") }
        set { knobSpread(Jellyfish.species, "tentacles", newValue) }
    }
    var arms: Float {
        get { knob(Jellyfish.species, "arms") }
        set { knob(Jellyfish.species, "arms", newValue) }
    }
    var armsSpread: Float {
        get { knobSpread(Jellyfish.species, "arms") }
        set { knobSpread(Jellyfish.species, "arms", newValue) }
    }
    var weight: Float {
        get { knob(Jellyfish.species, "weight") }
        set { knob(Jellyfish.species, "weight", newValue) }
    }
    var weightSpread: Float {
        get { knobSpread(Jellyfish.species, "weight") }
        set { knobSpread(Jellyfish.species, "weight", newValue) }
    }
}
