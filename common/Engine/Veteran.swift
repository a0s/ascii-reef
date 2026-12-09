import Foundation

// The debt of the species that came with the project: what they still get that an added species does not, so that
// every picture stays as it was. It goes when the generic rules take over, a deliberate step that changes the
// pictures. No added species conforms to it.

/// What the scene shares with the veterans alone.
final class Commons {
    /// the place itself, where an added species has its `Room`
    unowned let place: Habitat
    /// Raises silt at once, grains too where `dug`, where `World.stir` waits for the end of the tick
    var raise: (_ at: V3, _ force: Float, _ dug: Bool) -> Void = { _, _, _ in }
    /// Something that could be heard, for the sound put to a recording: what, where and how hard
    var heard: (_ what: String, _ at: V3, _ force: Float) -> Void = { _, _, _ in }

    init(place: Habitat) { self.place = place }
}

protocol Veteran: Creature {
    /// Made with the scene's commons, where an added species has only its `Birth`.
    init(_ birth: Birth, commons: Commons)
    /// Its own pass among its kind and with the other veterans, once its kind has stepped. The keeping apart of
    /// the scene leaves every pair of two veterans to these.
    static func makeRoom(_ troupe: Troupe, world: World)
    /// whether the sea fans go along with the water it drags past
    static var dragsFans: Bool { get }
}

extension Veteran {
    init(_ birth: Birth) { preconditionFailure("\(Self.self) is made with the scene's commons") }
    static func makeRoom(_ troupe: Troupe, world: World) {}
    static var dragsFans: Bool { false }
}

extension Creatures {
    /// those that came with the project, in the order of `all`
    static var veterans: [Creature.Type] { all.filter { $0 is Veteran.Type } }
    /// and those added since
    static var added: [Creature.Type] { all.filter { !($0 is Veteran.Type) } }
}
