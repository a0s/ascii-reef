import Foundation
#if canImport(simd)
import simd
#endif

/// Something that pushes the arms of the anemone aside as it moves.
protocol Mover: AnyObject {
    var pos: V3 { get }
    var vel: V3 { get }
    func pushOut(_ p: V3, margin: Float) -> V3?
}

/// Where a kind of animal lives: in open water, or on the floor.
enum Realm {
    /// swims anywhere there is water
    case water
    /// needs a floor to stand on: it is not in a scene without one
    case floor
}

/// How a kind of animal is described to the options, the settings file and the menus.
struct Species {
    /// "seahorse": lower-case letters and digits, 3...16; the stem of its options' keys
    let key: String
    /// "seahorse", as in a sentence
    let name: String
    /// "seahorses"
    let names: String
    /// One sentence for a tooltip and the settings file: "The seahorse: it holds on to the grass with its tail."
    let about: String
    /// whether it swims or walks
    let realm: Realm
    /// the scenes it is in until the user says otherwise (may be empty)
    let home: [SceneKind]
    /// across its body in world units, on the reef, before any option
    let size: Float
    /// across its body before any option in a scene where it is not `size` × how large animals are there next to the
    /// reef: a crab of the tank is as large as one of the reef, where a fish is smaller
    let sizes: [SceneKind: Float]
    /// how many there can be at most, 1...9
    let most: Int
    /// how many parts one animal draws with, 1...64: a part gets a rim of its own where it lies on another
    let parts: Int
    /// how hard it is to push aside when it is in another's way: a fish is 1, a crab 3, a jellyfish 0.4
    let heft: Float
    /// what about it the user can turn
    let knobs: [Knob]
    /// how many of it a scene has until the user says otherwise, and how far from one size, where that is not one
    let crowds: [SceneKind: Crowd]

    init(key: String, name: String, names: String, about: String, realm: Realm, home: [SceneKind] = [], size: Float,
         sizes: [SceneKind: Float] = [:], most: Int = 5, parts: Int = 8, heft: Float = 1, knobs: [Knob] = [],
         crowds: [SceneKind: Crowd] = [:]) {
        self.key = key
        self.name = name
        self.names = names
        self.about = about
        self.realm = realm
        self.home = home
        self.size = size
        self.sizes = sizes
        self.most = most
        self.parts = parts
        self.heft = heft
        self.knobs = knobs
        self.crowds = crowds
    }

    /// its name with a capital, for a menu
    var title: String { name.prefix(1).uppercased() + name.dropFirst() }

    /// What a scene has of it until the user says otherwise: in each of its homes, its crowd there, or one of one size.
    func defaults(in kind: SceneKind) -> SpeciesOptions {
        var o = SpeciesOptions()
        o.on = home.contains(kind)
        if let c = crowds[kind] {
            o.count = c.count
            o.spread = c.spread
        }
        return o
    }

    /// How many there are of a kind, and how far they are from one size, 0...1 either way.
    struct Crowd {
        let count: Int
        let spread: Float
    }

    /// One thing about a species the user can turn. Nested, because the options windows have sliders of that name.
    struct Knob {
        enum Kind {
            /// Next to the usual: 0 is the usual, and the range must hold 0. The animal is given 1 + the value, after the spread.
            case amount(ClosedRange<Float>)
            /// A value of its own, `usual` until the user says otherwise. The animal is given it as it is, the spread
            /// added to it and the sum kept in the range.
            case level(ClosedRange<Float>, usual: Float)
            /// one of these words; the first is the default
            case choice([String])
        }

        /// "tail": lower-case letters, 3...12
        let key: String
        /// "Tail"
        let title: String
        /// one sentence about what it does
        let about: String
        let kind: Kind
        /// For the species that came with the project, whose keys are older than this scheme: the key it is stored
        /// under in place of the one `SceneOptions.key` makes. Refused for any other species.
        let storedKey: String?
        /// For the same: a choice of two words stored as a flag, false for the first and true for the second.
        let storedAsFlag: Bool

        init(key: String, title: String, about: String, kind: Kind, storedKey: String? = nil, storedAsFlag: Bool = false) {
            self.key = key
            self.title = title
            self.about = about
            self.kind = kind
            self.storedKey = storedKey
            self.storedAsFlag = storedAsFlag
        }
    }
}

/// The day outside. The engine never reads the system clock: whoever shows the scene sets this.
struct Clock: Equatable {
    /// 0..<24, local time
    var hour: Float = 12
    /// of the year, 1...366
    var day: Int = 172

    /// 0 in daylight, 1 at night, easing over dawn (6 to 7) and dusk (19 to 20)
    var night: Float {
        let h = hour - 24 * (hour / 24).rounded(.down)
        return 1 - smooth(6, 7, h) + smooth(19, 20, h)
    }
}

/// What another animal looks like from outside.
struct Body {
    /// its `Species.key`
    let species: String
    /// the same for the whole life of the animal, and no other has it
    let id: Int
    let pos: V3
    let vel: V3
    /// a unit vector: where its front points
    let facing: V3
    /// across its body, as its species means it
    let size: Float
    /// how thick its trunk is, from the line through its middle
    let radius: Float
    /// half its length along `facing`, the rounded ends not counted: 0 for something round
    let reach: Float
    /// how hard it is to push aside
    let heft: Float
    /// whether it walks on the floor
    let onFloor: Bool
    /// 0 calm ... 1 threatening, as a crab with its claws up
    let alarm: Float
    /// a word its species uses for what it is doing now; "" if it says nothing
    let mood: String
    /// for its exact shape: `mover.pushOut(point, margin:)`
    let mover: Mover
}

/// Where an animal may be, asked for a body of a given radius, whatever the place is.
struct Room {
    /// whether there is a floor to stand on
    let hasFloor: Bool
    /// the depths (z) animals swim at; the eye looks towards lower z
    let depth: ClosedRange<Float>
    /// the depths a walker has on the floor
    let floorDepth: ClosedRange<Float>
    /// where the eye is, at rest
    let eye: V3
    private let seabed: Seabed
    private let top: Float
    private let halfW: Float
    private let wall: Float?
    private let deep: Float?
    private let groundHalfW: Float
    private let groundEyeZ: Float

    init(_ place: Habitat) {
        let b = place.bounds, g = place.ground
        hasFloor = place.walkable
        depth = b.wall != nil ? (b.zLo - 0.35)...(b.zHi + 0.3) : (b.zLo - 1.6)...(b.zHi + 0.3)
        floorDepth = g.zBack...g.zFront
        eye = b.eye
        seabed = place.seabed
        top = b.top
        halfW = b.halfW
        wall = b.wall
        deep = b.deep
        groundHalfW = g.halfW
        groundEyeZ = g.eye.z
    }

    /// how much of the width at the scene's middle the picture has at this depth
    private func near(_ z: Float) -> Float { max(eye.z - z, 1) / eye.z }

    /// The height of the sand here; where the floor is out of sight, the lowest height still in the picture.
    func floor(_ x: Float, _ z: Float) -> Float {
        let sand = seabed.height(x, z)
        guard let d = deep else { return sand }
        return max(sand, eye.y - d * near(z))
    }

    /// The highest a point may be at this depth: the top of the picture, or the water's surface in a tank.
    func ceiling(_ z: Float) -> Float {
        if wall != nil { return top }
        return eye.y + (top - eye.y) * near(z)
    }

    /// How far to either side the picture, or the glass, goes at this depth.
    func halfWidth(_ z: Float) -> Float { wall ?? halfW * near(z) }

    /// The nearest point to `p` where a ball of this radius is wholly in the room.
    func fit(_ p: V3, radius: Float) -> V3 {
        let radius = Room.measure(radius)
        let zLo = depth.lowerBound + radius, zHi = depth.upperBound - radius
        let z = zLo <= zHi ? clampf(p.z, zLo, zHi) : (depth.lowerBound + depth.upperBound) / 2
        let w = max(halfWidth(z) - radius, 0)
        let x = clampf(p.x, -w, w)
        let low = floor(x, z) + radius
        let high = ceiling(z) - radius
        return V3(x, p.y.isNaN ? low : max(min(p.y, high), low), z)
    }

    /// The point on the sand nearest to `p` where a walker of this radius is still in the picture.
    func stand(_ p: V3, radius: Float = 0) -> V3 {
        let radius = Room.measure(radius)
        let z = clampf(p.z, floorDepth.lowerBound, floorDepth.upperBound)
        let w = max(groundHalfW * max(groundEyeZ - z, 1e-3) / groundEyeZ - radius, 0)
        let x = clampf(p.x, -w, w)
        return V3(x, seabed.height(x, z), z)
    }

    /// a radius that is not a number, below nothing or out of all measure is none
    private static func measure(_ r: Float) -> Float { r >= 0 && r < 100 ? r : 0 }

    /// Anywhere a ball of this radius may be.
    func somewhere(radius: Float, _ dice: inout RNG) -> V3 {
        let z = dice.range(depth.lowerBound, depth.upperBound)
        let x = dice.range(-1, 1) * halfWidth(z)
        let low = floor(x, z)
        let y = dice.range(low, max(ceiling(z), low))
        return fit(V3(x, y, z), radius: radius)
    }

    /// Anywhere on the sand a walker may stand.
    func somewhereOnFloor(_ dice: inout RNG) -> V3 {
        let z = dice.range(floorDepth.lowerBound, floorDepth.upperBound)
        return stand(V3(dice.range(-1, 1) * groundHalfW, 0, z))
    }
}

/// Where in the sand silt is to be raised, and what could be heard; the scene takes them once every animal has had its
/// step.
final class Stirred {
    fileprivate(set) var list: [(at: V3, force: Float, dig: Bool)] = []
    fileprivate(set) var sounds: [(kind: String, at: V3, force: Float)] = []

    /// Hands over each place stirred since the last time, and forgets them.
    func drain(_ each: (_ at: V3, _ force: Float, _ dig: Bool) -> Void) {
        for s in list { each(s.at, s.force, s.dig) }
        list.removeAll(keepingCapacity: true)
    }

    /// And each sound.
    func hear(_ each: (_ kind: String, _ at: V3, _ force: Float) -> Void) {
        for s in sounds { each(s.kind, s.at, s.force) }
        sounds.removeAll(keepingCapacity: true)
    }
}

/// Everything an animal is told about the scene on each step.
struct World {
    /// seconds since the scene began
    let time: Float
    let clock: Clock
    let scene: SceneKind
    let room: Room
    /// which way the water as a whole is going, and how fast
    let current: V3
    /// every animal in the water now, the three built in among them, the same order on every step: where each is
    /// now, those that have had their step in this tick among them
    let bodies: [Body]
    /// the way the light comes from: a unit vector towards it
    let light: V3
    private let stirred: Stirred

    init(time: Float, clock: Clock, scene: SceneKind, room: Room, current: V3, bodies: [Body], light: V3, stirred: Stirred) {
        self.time = time
        self.clock = clock
        self.scene = scene
        self.room = room
        self.current = current
        self.bodies = bodies
        self.light = light
        self.stirred = stirred
    }

    /// Raises silt from the sand under this place, 0...1 how much, and where it is dug into, grains too and a hollow
    /// that slowly fills in again; nothing where there is no bare sand.
    func stir(at p: V3, force: Float, dig: Bool = false) {
        guard p.x.isFinite, p.z.isFinite, !force.isNaN, stirred.list.count < 64 else { return }
        stirred.list.append((p, clampf(force, 0, 1), dig))
    }

    /// Something that could be heard, for the sound put to a recording: a word for what, where and how hard, 0...1.
    func sound(_ kind: String, at p: V3, force: Float) {
        guard p.x.isFinite, p.y.isFinite, p.z.isFinite, !force.isNaN, stirred.sounds.count < 64 else { return }
        stirred.sounds.append((String(kind.prefix(16)), p, clampf(force, 0, 1)))
    }

    /// every animal but this one
    func others(than id: Int) -> [Body] { bodies.filter { $0.id != id } }

    /// The nearest other animal to `p` that passes `test`.
    func nearest(to p: V3, not id: Int, where test: (Body) -> Bool = { _ in true }) -> Body? {
        var best: Body?
        var bestD = Float.greatestFiniteMagnitude
        for b in bodies where b.id != id && test(b) {
            let d = simd_length_squared(b.pos - p)
            if d < bestD {
                bestD = d
                best = b
            }
        }
        return best
    }
}

/// What an animal is given when it is made.
struct Birth {
    /// which one of its kind, from 0
    let index: Int
    /// its `Body.id`
    let id: Int
    /// its own dice, the same for the same scene every time: use them for everything random
    var dice: RNG
    /// across its body, as it will be set
    let size: Float
    /// the scene as it is when the animal is made
    let world: World
    /// those of its kind already made, in order
    let kin: [Creature]
    /// whether the scene was asked to begin with everyone anywhere they might be, not where it puts each
    let scattered: Bool
}

/// An animal: one class for each species, in common/Creatures. One is made for each that may be shown and lives as
/// long as the scene; what it did before is its own to keep.
protocol Creature: Mover {
    static var species: Species { get }
    init(_ birth: Birth)
    var pos: V3 { get set }
    var vel: V3 { get }
    /// a unit vector: where its front points
    var facing: V3 { get }
    /// across its body, as the options and the spread set it; setting it may rebuild what depends on it
    var size: Float { get set }
    /// how thick its trunk is, from the line through its middle; 0.5 × size unless it says otherwise
    var radius: Float { get }
    /// half its length along `facing`, the rounded ends not counted; 0 unless it says otherwise
    var reach: Float { get }
    /// 0 calm ... 1 threatening
    var alarm: Float { get }
    /// a word for what it is doing now, for others to read
    var mood: String { get }
    /// An amount knob, 1 the usual; or a level knob, as it is.
    func set(_ knob: String, to value: Float)
    /// A choice knob: one of its words.
    func set(_ knob: String, to word: String)
    /// 1/60 s of its life.
    func step(dt: Float, world: World)
    /// Its kind has just been switched on: every one of them, in the water or not, is told once.
    func wake(world: World)
    /// Moved out of something it ran into, or back into the room.
    func shove(_ by: V3)
    /// Draws it, as `pen.cam` sees it.
    func draw(_ pen: Pen, world: World)
    /// The character and colour of one of its cells, once everything is drawn.
    func cell(_ patch: Patch) -> (glyph: UInt8, color: V3)
}

extension Creature {
    var radius: Float { 0.5 * size }
    var reach: Float { 0 }
    var alarm: Float { 0 }
    var mood: String { "" }
    func set(_ knob: String, to value: Float) {}
    func set(_ knob: String, to word: String) {}
    func wake(world: World) {}
    func shove(_ by: V3) { pos += by }
}
