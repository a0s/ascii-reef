/// The scenes a screen saver shows, and what the front-ends need to know about
/// each: the one list every menu, tab, settings file and property list is built
/// from. A new scene is added here (and as a case of `SceneChoice`); `make check`
/// says what else does not match.
extension SceneKind {
    /// in the order every menu has them
    static let shown: [SceneKind] = [.reef, .aquarium, .forest]

    /// its name in a menu
    var title: String {
        switch self {
        case .reef: return "Reef"
        case .aquarium: return "Aquarium"
        case .forest: return "Kelp forest"
        default: return rawValue.capitalized
        }
    }

    /// its name on a tab, where room is short
    var tab: String { self == .forest ? "Kelp" : title }

    /// what its options' keys have in front of them in the macOS property list;
    /// the reef's came first and have nothing
    var plistPrefix: String {
        switch self {
        case .reef: return ""
        case .aquarium: return "tank"
        default: return rawValue
        }
    }

    /// whether there is a floor to walk on: without one there is no crab
    var hasFloor: Bool { self != .forest && self != .water }

    /// who is there until the user says otherwise
    var defaults: SceneOptions {
        var o: SceneOptions
        switch self {
        case .aquarium: o = SceneOptions(fish: false, crab: true)
        case .forest: o = SceneOptions(fish: false, crab: false, jelly: true, jellyCount: 3, jellySpread: 0.25)
        default: o = SceneOptions(fish: true, crab: true, jelly: true)
        }
        // the added species whose home this is
        for type in Creatures.all where type.species.home.contains(self) {
            var mine = SpeciesOptions()
            mine.on = true
            o.set(mine, for: type.species)
        }
        return o
    }
}

extension SceneChoice {
    /// the scene this choice is, or nil for any of them
    var kind: SceneKind? { SceneKind(rawValue: rawValue) }

    /// its name in a menu
    var title: String { kind?.title ?? "Random" }
}
