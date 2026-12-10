// The checks that each animal's dice are its own: what one does depends on nobody else's draws, only on where the
// others are.
import Foundation
#if canImport(simd)
import simd
#endif

private func diceScene(_ kind: SceneKind, seed: UInt64, scattered: Bool, hidden: Set<Scenery> = [],
                       _ options: (inout SceneOptions) -> Void) -> ReefScene {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                          density: layout.density, scattered: scattered, hidden: hidden, first: withoutAdded)
    var o = kind.defaults
    o.leaveOutAdded()
    options(&o)
    o.apply(to: scene)
    return scene
}

/// where each of these species' animals in the water is now, in order
private func places(_ scene: ReefScene, _ keys: [String]) -> [V3] {
    keys.flatMap { scene.troupe($0)?.active.map(\.pos) ?? [] }
}

/// The sea fans are scenery that only goes along with the fish: with them hidden, every fish and every jellyfish of
/// the reef is in the same place to the bit, from the start and on every tick of a minute, scattered or not. (A crab
/// goes round the foot of a fan, so there is none here.)
func checkFansChangeNobody() {
    for scattered in [false, true] {
        let set: (inout SceneOptions) -> Void = {
            $0.fish = true
            $0.fishCount = 3
            $0.crab = false
            $0.jelly = true
            $0.jellyCount = 3
        }
        let with = diceScene(.reef, seed: 7, scattered: scattered, set)
        let without = diceScene(.reef, seed: 7, scattered: scattered, hidden: [.fans], set)
        let keys = [Fish.species.key, Jellyfish.species.key]
        var first = -1
        for tick in 0...3600 {
            if tick > 0 {
                with.advance(1 / 60)
                without.advance(1 / 60)
            }
            if places(with, keys) != places(without, keys) {
                first = tick
                break
            }
        }
        expect(first < 0, "with the sea fans hidden\(scattered ? ", scattered," : "") the fish or the jellyfish went elsewhere after \(first) ticks")
    }
}

/// One more animal in the water changes what nobody else does until it comes near them. To a reef and an aquarium of
/// three fish and three crabs come a jellyfish, or a probe: every fish and every crab is in the same place to the bit,
/// tick by tick, as long as no newcomer has come within touch of one of them (its trunk within another's, with a
/// hundredth to spare), or within sight: lighter than a fish within 1.2 of its size, larger than a crab within 1.5. Of
/// eight seeds, one at least keeps them apart for a second or more. Returns the longest any did, in seconds, of a minute.
func checkNewcomersChangeNobody() -> Float {
    let keys = [Fish.species.key, Crab.species.key]
    var longest: Float = 0
    for kind in [SceneKind.reef, .aquarium] {
        for seed: UInt64 in [7, 1234, 1, 3, 5, 9, 11, 13] {
            let base: (inout SceneOptions) -> Void = {
                $0.fish = true
                $0.fishCount = 3
                $0.crab = true
                $0.crabCount = 3
                $0.jelly = false
            }
            let added = Creatures.added.map { $0.species }.filter { $0.key != Probe.species.key }
            for newcomer in ["jellyfish", "probe"] + added.map(\.key) {
                let alone = diceScene(kind, seed: seed, scattered: true, base)
                let joined = diceScene(kind, seed: seed, scattered: true) {
                    base(&$0)
                    if newcomer == "jellyfish" {
                        $0.jelly = true
                        $0.jellyCount = 1
                    } else {
                        var p = SpeciesOptions()
                        p.on = true
                        p.count = 1
                        $0.set(p, for: added.first { $0.key == newcomer } ?? Probe.species)
                    }
                }
                let came = newcomer == "jellyfish" ? Jellyfish.species.key : newcomer
                var touched = -1, parted = -1
                for tick in 0...3600 {
                    if tick > 0 {
                        alone.advance(1 / 60)
                        joined.advance(1 / 60)
                    }
                    if touched < 0 && near(joined, came) { touched = tick }
                    if places(alone, keys) != places(joined, keys) {
                        parted = tick
                        break
                    }
                }
                let what = "\(kind) seed \(seed) with \(newcomer)"
                expect(parted < 0 || (touched >= 0 && parted >= touched),
                       "\(what): a fish or a crab went elsewhere after \(parted) ticks, with nobody near it before \(touched)")
                longest = max(longest, Float(touched < 0 ? 3600 : touched) / 60)
                if arguments.contains("--verbose") { print("\(what): near after \(touched) ticks, apart after \(parted)") }
            }
        }
    }
    expect(longest >= 1, "every newcomer came near a fish or a crab within \(longest) s: nothing was shown")
    return longest
}

/// whether an animal of this species is within touch of a fish or a crab
private func near(_ scene: ReefScene, _ key: String) -> Bool {
    let others = [Fish.species.key, Crab.species.key].flatMap { scene.troupe($0)?.active.map { $0 } ?? [] }
    for a in scene.troupe(key)?.active ?? [] {
        for b in others {
            let fa = norm(a.facing, V3(1, 0, 0)) * a.reach, fb = norm(b.facing, V3(1, 0, 0)) * b.reach
            let (pa, pb) = closest(a.pos + fa, a.pos - fa, b.pos + fb, b.pos - fb)
            let gap = simd_length(pb - pa)
            // a fish sees one lighter than it a little way off, and turns aside
            let seen = b is Fish && type(of: a).species.heft < Fish.species.heft
            if gap < a.radius + b.radius + 0.01 + (seen ? 1.2 * b.size : 0) { return true }
            // and a crab keeps an eye on a larger one that swims close by
            if b is Crab && a.size > b.size && simd_length(a.pos - b.pos) < 1.51 { return true }
        }
    }
    return false
}

/// Where they begin when the scene is not scattered does not come from their dice: every fish and every jellyfish,
/// and the first crab, begin in the same place whatever dice they were given, the first fish where the place puts it.
/// The other crabs are put down anywhere, clear of those before them, and those places do come from the dice. The first
/// of an added species begins where the place puts its realm.
func checkStarts() {
    for kind in SceneKind.shown {
        let scene = diceScene(kind, seed: 7, scattered: false) { _ in }
        let world = World(time: 0, clock: Clock(), scene: kind, room: scene.room, current: .zero, bodies: [], light: V3(0, 1, 0),
                          stirred: Stirred())
        func starts(_ type: Creature.Type, seed: UInt64) -> [V3] {
            Troupe(type, place: scene.place, seed: seed, firstOid: Troupe.firstOid,
                   firstId: Troupe.firstId, scattered: false) { world }.animals.map(\.pos)
        }
        for type in [Fish.self, Crab.self, Jellyfish.self] as [Creature.Type] {
            let a = starts(type, seed: 7), b = starts(type, seed: 8)
            let same = type is Crab.Type ? a.prefix(1) == b.prefix(1) : a == b
            expect(same, "\(kind): the \(type.species.names) begin elsewhere with other dice: \(a) and \(b)")
        }
        let fish = starts(Fish.self, seed: 7)
        expect(fish.first == scene.room.landmarks(.start(.water)).first?.at, "\(kind): the first fish begins at \(String(describing: fish.first)), not where the place puts it")
        for type in Creatures.added where type.species.realm != .floor || scene.room.hasFloor {
            let s = type.species
            guard let at = scene.room.landmarks(.start(s.realm)).first?.at, let first = starts(type, seed: 7).first else { continue }
            let r = Troupe(type, place: scene.place, seed: 7, firstOid: Troupe.firstOid, firstId: Troupe.firstId,
                           scattered: false) { world }.animals[0].radius
            let to = s.realm == .floor ? scene.room.stand(at) : scene.room.fit(at, radius: r)
            expect(simd_length(first - to) < 1e-3, "\(kind): the first \(s.name) begins at \(first), not where the place puts it")
        }
    }
}
