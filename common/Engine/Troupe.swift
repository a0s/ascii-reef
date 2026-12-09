import Foundation

/// The animals of one added species in a scene, and what the options have set for them.
final class Troupe {
    /// the object ids of the added species begin here
    static let firstOid: UInt16 = 2000
    /// and their `Body.id`s here
    static let firstId = 1000

    let species: Species
    let animals: [Creature]
    let firstOid: UInt16
    let firstId: Int
    /// whether the place can hold them: a walker needs a floor
    let fits: Bool
    var shown = false
    var count = 1 { didSet { count = min(max(count, 1), animals.count) } }
    /// next to the size the place gives them, 1 as it is
    var scale: Float = 1 { didSet { if scale != oldValue { refresh() } } }
    /// how far they are from one size, 0...1 either way
    var spread: Float = 0 { didSet { if spread != oldValue { refresh() } } }
    /// the amount knobs as the options have them, 0 the usual, and how far the animals are from one another in each
    private(set) var amounts: [String: Float] = [:]
    private(set) var amountSpreads: [String: Float] = [:]
    private(set) var choices: [String: String] = [:]

    /// the size of one on the reef, made to fit this place
    private let usual: Float
    private let sizeAt: [Float]
    private var knobAt: [String: [Float]] = [:]
    /// what each animal was last given
    private var sizes: [Float]
    private var given: [[String: Float]]
    private var told: [[String: String]]

    /// who is in the water now
    var active: ArraySlice<Creature> { shown && fits ? animals.prefix(count) : [] }

    init(_ type: Creature.Type, place: Habitat, seed: UInt64, firstOid: UInt16, firstId: Int, world: World) {
        let s = type.species
        species = s
        self.firstOid = firstOid
        self.firstId = firstId
        fits = s.realm != .floor || place.walkable
        usual = s.size * place.scale
        let most = min(max(s.most, 1), 9)
        let stem = Troupe.hash(s.key)
        sizeAt = Troupe.order("size")
        let born = usual
        animals = (0..<most).map { i in
            let dice = RNG(seed ^ stem ^ (UInt64(i + 1) &* 0x9E37_79B9_7F4A_7C15))
            let oid = firstOid + UInt16(i * min(max(s.parts, 1), 32))
            return type.init(Birth(index: i, id: firstId + i, oid: oid, dice: dice, size: born, world: world))
        }
        sizes = [Float](repeating: born, count: most)
        given = [[String: Float]](repeating: [:], count: most)
        told = [[String: String]](repeating: [:], count: most)
        for k in s.knobs {
            var at = Troupe.order(k.key)
            // the largest is not also the one that has the most of this
            if at.firstIndex(of: 1) == sizeAt.firstIndex(of: 1) {
                let first = at.remove(at: 1)
                at.append(first)
            }
            knobAt[k.key] = at
        }
        refresh()
    }

    /// how many object ids each animal has
    var parts: Int { min(max(species.parts, 1), 32) }

    func set(_ knob: String, amount: Float, spread: Float) {
        guard amounts[knob, default: 0] != amount || amountSpreads[knob, default: 0] != spread else { return }
        amounts[knob] = amount
        amountSpreads[knob] = spread
        refresh()
    }

    func set(_ knob: String, choice: String) {
        guard choices[knob] != choice else { return }
        choices[knob] = choice
        refresh()
    }

    /// Gives each animal what the options make of it, where that is not what it has.
    private func refresh() {
        for (i, a) in animals.enumerated() {
            let size = usual * scale * (1 + spread * sizeAt[i])
            if size != sizes[i] {
                sizes[i] = size
                a.size = size
            }
            for k in species.knobs {
                switch k.kind {
                case .amount:
                    let at = knobAt[k.key]?[i] ?? 0
                    let v = (1 + amounts[k.key, default: 0]) * (1 + amountSpreads[k.key, default: 0] * at)
                    if given[i][k.key] != v {
                        given[i][k.key] = v
                        a.set(k.key, to: v)
                    }
                case .choice(let words):
                    let w = choices[k.key] ?? words.first ?? ""
                    if told[i][k.key] != w {
                        told[i][k.key] = w
                        a.set(k.key, to: w)
                    }
                }
            }
        }
    }

    /// How far each of a kind is from the middle, as a share of the spread: the first in the middle, the others in an
    /// order of their own for each thing that is spread.
    private static func order(_ key: String) -> [Float] {
        var all: [Float] = [1, -1, 0.5, -0.5, 0.75, -0.75, 0.25, -0.25]
        var dice = RNG(hash(key))
        for i in stride(from: all.count - 1, to: 0, by: -1) { all.swapAt(i, dice.int(i + 1)) }
        return [0] + all
    }

    static func hash(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return h
    }
}

extension Habitat {
    /// how large animals are here next to the reef
    var scale: Float { fishSize / 1.2 }
}
