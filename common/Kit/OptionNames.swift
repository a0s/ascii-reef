/// The jellyfish's options by the names the options windows, the terminal and the site have for them, until the
/// options windows are made from the species.
extension SceneOptions {
    init(fish: Bool, crab: Bool, jelly: Bool, jellyCount: Int = 1, jellySpread: Float = 0) {
        self.init(fish: fish, crab: crab)
        self.jelly = jelly
        self.jellyCount = jellyCount
        self.jellySpread = jellySpread
    }

    private func jellyfish<T>(_ at: KeyPath<SpeciesOptions, T>) -> T { options(for: Jellyfish.species)[keyPath: at] }

    private mutating func jellyfish<T>(_ at: WritableKeyPath<SpeciesOptions, T>, _ value: T) {
        var o = options(for: Jellyfish.species)
        o[keyPath: at] = value
        set(o, for: Jellyfish.species)
    }

    private func knob(_ key: String) -> Float { options(for: Jellyfish.species).amounts[key] ?? 0 }
    private func knobSpread(_ key: String) -> Float { options(for: Jellyfish.species).spreads[key] ?? 0 }

    private mutating func knob(_ key: String, _ value: Float) {
        var o = options(for: Jellyfish.species)
        o.amounts[key] = value
        set(o, for: Jellyfish.species)
    }

    private mutating func knobSpread(_ key: String, _ value: Float) {
        var o = options(for: Jellyfish.species)
        o.spreads[key] = value
        set(o, for: Jellyfish.species)
    }

    var jelly: Bool {
        get { jellyfish(\.on) }
        set { jellyfish(\.on, newValue) }
    }
    var jellyCount: Int {
        get { jellyfish(\.count) }
        set { jellyfish(\.count, newValue) }
    }
    var jellySize: Float {
        get { jellyfish(\.size) }
        set { jellyfish(\.size, newValue) }
    }
    var jellySpread: Float {
        get { jellyfish(\.spread) }
        set { jellyfish(\.spread, newValue) }
    }
    var tentacles: Float {
        get { knob("tentacles") }
        set { knob("tentacles", newValue) }
    }
    var tentaclesSpread: Float {
        get { knobSpread("tentacles") }
        set { knobSpread("tentacles", newValue) }
    }
    var arms: Float {
        get { knob("arms") }
        set { knob("arms", newValue) }
    }
    var armsSpread: Float {
        get { knobSpread("arms") }
        set { knobSpread("arms", newValue) }
    }
    var weight: Float {
        get { knob("weight") }
        set { knob("weight", newValue) }
    }
    var weightSpread: Float {
        get { knobSpread("weight") }
        set { knobSpread("weight", newValue) }
    }
}
