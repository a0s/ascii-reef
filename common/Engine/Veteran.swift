import Foundation

// The debt of the species that came with the project: what they still get that an added species does not, so that
// every picture stays as it was. It goes when the generic rules take over, a deliberate step that changes the
// pictures. No added species conforms to it.

/// What the scene shares with the veterans alone.
final class Commons {
    /// the place itself, where an added species has its `Room`
    unowned let place: Habitat
    /// the dice the place was made with: the place and the veterans with no dice of their own draw from them in turn
    var dice: RNG
    /// Raises silt at once from these dice, grains too where `dug`, where `World.stir` waits for the end of the tick
    var raise: (_ at: V3, _ force: Float, _ dug: Bool, _ dice: inout RNG) -> Void = { _, _, _, _ in }
    /// Something that could be heard, for the sound put to a recording: what, where and how hard
    var heard: (_ what: String, _ at: V3, _ force: Float) -> Void = { _, _, _ in }

    init(place: Habitat, dice: RNG) {
        self.place = place
        self.dice = dice
    }
}

protocol Veteran: Creature {
    /// Made with the scene's commons, where an added species has only its `Birth`.
    init(_ birth: Birth, commons: Commons)
    /// the object ids the one of this index draws with, as they were before there were troupes; the first is its
    /// `Birth.oid`
    static func oids(_ index: Int) -> [Range<Int>]
    /// where its `Body.id`s begin
    static var firstId: Int { get }
    /// its dice as it had them before there were troupes; nil for the ones a troupe makes
    static func dice(seed: UInt64, index: Int) -> RNG?
    /// across one in this place before any option, where an added species is `Species.size` × `Habitat.scale`
    static func usualSize(in place: Habitat) -> Float
    /// how far each is from the middle, as a share of the spread, of its size ("size") or of a knob; nil for the
    /// troupe's own order
    static func spreadOrder(_ what: String) -> [Float]?
    /// what a scene has of it until the user says otherwise, where an added species has `Species.defaults(in:)`
    static func defaults(in kind: SceneKind) -> SpeciesOptions
    /// whether it is in the water while the scene settles at its start
    static func shownWhileSettling(in kind: SceneKind) -> Bool
    /// once the scene has settled at its start, before the first frame
    static func settled(_ troupe: Troupe, in kind: SceneKind)
    /// Its own pass among its kind and with the other veterans, once its kind has stepped. The keeping apart of
    /// the scene leaves every pair of two veterans to these.
    static func makeRoom(_ troupe: Troupe, world: World)
    /// When the scene begins scattered, once every veteran is made: puts each of its kind anywhere, with the dice they
    /// all share.
    static func scatter(_ troupe: Troupe, _ dice: inout RNG)
    /// its turn at that, the lowest first; those of one turn go in the order of `Creatures.all`
    static var scatterTurn: Int { get }
    /// whether the sea fans go along with the water it drags past
    static var dragsFans: Bool { get }
    /// whether the sand is darker in a disk under where it stands
    static var shadesSand: Bool { get }
}

extension Veteran {
    init(_ birth: Birth) { preconditionFailure("\(Self.self) is made with the scene's commons") }
    static func dice(seed: UInt64, index: Int) -> RNG? { nil }
    static func usualSize(in place: Habitat) -> Float { species.size * place.scale }
    static func spreadOrder(_ what: String) -> [Float]? { nil }
    static func defaults(in kind: SceneKind) -> SpeciesOptions { species.defaults(in: kind) }
    static func shownWhileSettling(in kind: SceneKind) -> Bool { false }
    static func settled(_ troupe: Troupe, in kind: SceneKind) {}
    static func makeRoom(_ troupe: Troupe, world: World) {}
    static func scatter(_ troupe: Troupe, _ dice: inout RNG) {}
    static var scatterTurn: Int { 1 }
    static var dragsFans: Bool { false }
    static var shadesSand: Bool { false }
}

extension Creatures {
    /// those that came with the project, in the order of `all`
    static var veterans: [Creature.Type] { all.filter { $0 is Veteran.Type } }
    /// and those added since
    static var added: [Creature.Type] { all.filter { !($0 is Veteran.Type) } }
}
