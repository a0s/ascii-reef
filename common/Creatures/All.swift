/// Every species in the scenes. A new one is a file in this folder and a line in `listed`.
enum Creatures {
    private static let listed: [Creature.Type] = [Fish.self, Crab.self, Jellyfish.self]
    private static var trial: [Creature.Type] = []

    static var all: [Creature.Type] { trial.isEmpty ? listed : listed + trial }

    /// For the checks: `body` run with these species after the others, and the list as it was once it is done.
    static func with<T>(_ extra: [Creature.Type], _ body: () throws -> T) rethrows -> T {
        let before = trial
        trial += extra
        defer { trial = before }
        return try body()
    }
}
