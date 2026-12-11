import Foundation

/// What every command line takes besides its own flags, in the settings file's own words: `--set [scene.]key=value`
/// for any setting, and `--<species> N` (0 leaves it out) and `--no-<species>` for every species.
struct SceneFlags {
    private var sets: [(scene: SceneKind?, key: String, value: Stored)] = []
    private var counts: [(key: String, count: Int)] = []

    /// The help lines.
    static var help: String {
        let keys = Creatures.all.map { $0.species.key }
        return "--set [scene.]key=value  any setting, as the settings file names it; with a scene in front, only there\n"
            + "--<animal> N, --no-<animal>  how many of one, 0 none; the animals: " + keys.joined(separator: ", ")
    }

    /// What is wrong with a flag of these.
    struct Problem: Error, CustomStringConvertible {
        let description: String
    }

    /// Takes `flag` and whatever value it needs from `rest`; false if it is none of these.
    mutating func take(_ flag: String, _ rest: inout [String]) throws -> Bool {
        func fail(_ text: String) -> Problem { Problem(description: text) }
        if flag == "--set" {
            guard !rest.isEmpty else { throw fail("--set needs key=value") }
            let pair = rest.removeFirst()
            guard let eq = pair.firstIndex(of: "=") else { throw fail("--set takes key=value, not \(pair)") }
            var key = String(pair[..<eq])
            var scene: SceneKind?
            if let dot = key.firstIndex(of: ".") {
                let name = String(key[..<dot])
                guard let kind = SceneKind.shown.first(where: { $0.rawValue == name }) else { throw fail("no scene is called \(name)") }
                scene = kind
                key = String(key[key.index(after: dot)...])
            }
            let field = SceneFlags.kind(of: key, in: scene)
            guard let kind = field else { throw fail("no setting is called \(key)") }
            guard let value = SceneFlags.value(String(pair[pair.index(after: eq)...]), as: kind) else {
                throw fail("\(key) cannot be \(pair[pair.index(after: eq)...])")
            }
            sets.append((scene, key, value))
            return true
        }
        let name = flag.hasPrefix("--no-") ? String(flag.dropFirst(5)) : flag.hasPrefix("--") ? String(flag.dropFirst(2)) : ""
        guard let s = Creatures.all.map({ $0.species }).first(where: { $0.key == name }) else { return false }
        if flag.hasPrefix("--no-") {
            counts.append((s.key, 0))
            return true
        }
        guard let v = rest.first, let n = Int(v), (0...max(s.most, 1)).contains(n) else { throw fail("\(flag) takes 0...\(s.most)") }
        rest.removeFirst()
        counts.append((s.key, n))
        return true
    }

    /// The settings with these over them.
    func apply(to p: inout Preferences) {
        var values = Dictionary(uniqueKeysWithValues: Preferences.fields.map { ($0.key, $0.get(p)) })
        for s in sets where s.scene == nil { if values[s.key] != nil { values[s.key] = s.value } }
        p.take { scene, key in scene == nil ? values[key]?.any : nil }
        for kind in SceneKind.shown {
            var o = p.options(for: kind)
            apply(to: &o, in: kind)
            p.set(o, for: kind)
        }
    }

    /// A scene's options with these over them.
    func apply(to o: inout SceneOptions, in kind: SceneKind) {
        for s in sets where s.scene == nil || s.scene == kind {
            SceneOptions.fields(for: kind).first { $0.key == s.key }?.put(&o, s.value)
        }
        for c in counts {
            guard let s = Creatures.all.map({ $0.species }).first(where: { $0.key == c.key }) else { continue }
            var so = o.options(for: s)
            so.on = c.count > 0
            so.count = max(c.count, 1)
            o.set(so, for: s)
        }
    }

    /// What a setting holds: one of `scene`, or with no scene named one of any scene or of the saver as a whole.
    private static func kind(of key: String, in scene: SceneKind?) -> Field<SceneOptions>.Kind? {
        let scenes = scene.map { [$0] } ?? SceneKind.shown
        for kind in scenes { if let f = SceneOptions.fields(for: kind).first(where: { $0.key == key }) { return f.kind } }
        guard scene == nil, let f = Preferences.fields.first(where: { $0.key == key }) else { return nil }
        switch f.kind {
        case .flag: return .flag
        case .whole(let r): return .whole(r)
        case .wholes(let all): return .wholes(all)
        case .number(let r): return .number(r)
        case .word(let all): return .word(all)
        case .words(let all): return .words(all)
        }
    }

    /// A value as typed, read as the setting holds it: on/off, a number, a word, or words with commas between.
    private static func value(_ text: String, as kind: Field<SceneOptions>.Kind) -> Stored? {
        let v: Stored?
        switch kind {
        case .flag:
            switch text.lowercased() {
            case "on", "true", "yes", "1": v = .flag(true)
            case "off", "false", "no", "0": v = .flag(false)
            default: v = nil
            }
        case .whole, .wholes: v = Int(text).map { .whole($0) }
        case .number: v = Double(text).flatMap { $0.isFinite ? .number($0) : nil }
        case .word: v = .word(text)
        case .words: v = .words(text.split(separator: ",").map(String.init))
        }
        guard let value = v else { return nil }
        let probe = Field<SceneOptions>(key: "", doc: "", kind: kind, get: { _ in value }) { _, _ in }
        return probe.accepts(value) ? value : nil
    }
}
