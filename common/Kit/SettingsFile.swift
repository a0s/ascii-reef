import Foundation

/// The settings as a text file people read and edit by hand: a small part of
/// TOML (`key = value`, `[section]`, `# comments`), with every setting written
/// out under a comment that says what it does and what it can be.
///
/// Reading never fails: what cannot be understood is left at its default and
/// reported, with its line. Writing puts the whole file down anew from the
/// values, so a broken file comes out whole again.
enum SettingsFile {
    struct Problem: CustomStringConvertible {
        let line: Int
        let text: String
        var description: String { "line \(line): \(text)" }
    }

    /// `$XDG_CONFIG_HOME/ascii-reef/settings.toml`, or `~/.config/ascii-reef/settings.toml`.
    static func defaultPath(_ environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        let root = environment["XDG_CONFIG_HOME"].flatMap { $0.hasPrefix("/") ? $0 : nil }
            ?? (environment["HOME"] ?? NSHomeDirectory()) + "/.config"
        return root + "/ascii-reef/settings.toml"
    }

    /// The settings in the file at `path`: nil when there is no file.
    static func load(_ path: String) -> (values: Preferences, problems: [Problem])? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        return parse(String(decoding: data, as: UTF8.self))
    }

    /// Writes the file anew, all at once: whoever reads it sees the old one or the new one.
    static func save(_ values: Preferences, to path: String) throws {
        let dir = (path as NSString).deletingLastPathComponent
        // a bare file name is in the current folder, which is there
        if !dir.isEmpty { try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true) }
        try Data(render(values).utf8).write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    static func parse(_ text: String) -> (values: Preferences, problems: [Problem]) {
        var values = Preferences()
        var problems: [Problem] = []
        var section: String?
        var seen: [String: [String: Stored]] = [:]
        let known = SceneKind.shown.map(\.rawValue)
        for (i, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let n = i + 1
            let line = strip(String(raw))
            if line.isEmpty { continue }
            if line.hasPrefix("[") {
                guard line.hasSuffix("]") else { problems.append(Problem(line: n, text: "a section needs a closing ]")); continue }
                let name = line.dropFirst().dropLast().trimmingCharacters(in: .whitespaces)
                section = known.contains(name) ? name : (name == "tank" ? "aquarium" : nil)
                if section == nil {
                    problems.append(Problem(line: n, text: "no scene is called \(name): \(known.joined(separator: ", "))"))
                    section = "?"
                }
                continue
            }
            guard let eq = line.firstIndex(of: "=") else {
                problems.append(Problem(line: n, text: "expected key = value")); continue
            }
            if section == "?" { continue }
            let key = line[..<eq].trimmingCharacters(in: .whitespaces)
            let rest = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            guard let value = Self.value(rest) else {
                problems.append(Problem(line: n, text: "cannot read the value of \(key): \(rest)")); continue
            }
            let accepted: Bool?
            let doc: String?
            if let kind = section.flatMap(SceneKind.init(rawValue:)) {
                let f = SceneOptions.fields(for: kind).first { $0.key == key }
                accepted = f.map { $0.accepts(value) }
                doc = f.map { describe($0.kind) }
            } else {
                let f = Preferences.fields.first { $0.key == key }
                accepted = f.map { $0.accepts(value) }
                doc = f.map { describe($0.kind) }
            }
            guard let ok = accepted, let what = doc else {
                problems.append(Problem(line: n, text: "unknown setting \(key)\(section.map { " in [\($0)]" } ?? "")"))
                continue
            }
            if !ok { problems.append(Problem(line: n, text: "\(key) takes \(what), not \(rest)")) }
            seen[section ?? "", default: [:]][key] = value
        }
        values.take { scene, key in seen[scene?.rawValue ?? ""]?[key]?.any }
        return (values, problems)
    }

    static func render(_ p: Preferences) -> String {
        var out = """
        # ASCII Reef settings.
        #
        # Each setting has a comment above it: what it does and what it can be.
        # A line that is missing, or that cannot be read, takes the default; the
        # settings window lists such lines, and so does `asciireef --check-settings`.
        # The settings window writes this file anew when it closes, comments and all.


        """
        let defaults = Preferences()
        for f in Preferences.fields { out += entry(f, f.get(p), f.get(defaults)) }
        for kind in SceneKind.shown {
            out += "\n# ---- the \(kind.title.lowercased()) " + String(repeating: "-", count: 50) + "\n"
            out += "[\(kind.rawValue)]\n\n"
            let o = p.options(for: kind), d = defaults.options(for: kind)
            for f in SceneOptions.fields(for: kind) { out += entry(f, f.get(o), f.get(d)) }
        }
        return out
    }

    private static func entry<R>(_ f: Field<R>, _ value: Stored, _ fallback: Stored) -> String {
        "# \(f.doc)\n# \(describe(f.kind)); default \(literal(fallback)).\n\(f.key) = \(literal(value))\n\n"
    }

    private static func describe<R>(_ kind: Field<R>.Kind) -> String {
        switch kind {
        case .flag: return "true or false"
        case .whole(let r): return "a whole number from \(r.lowerBound) to \(r.upperBound)"
        case .wholes(let all): return "one of " + all.map(String.init).joined(separator: ", ")
        case .number(let r): return "a number from \(trim(r.lowerBound)) to \(trim(r.upperBound))"
        case .word(let all): return "one of " + all.map { "\"\($0)\"" }.joined(separator: ", ")
        case .words(let all): return "a list of any of " + all.map { "\"\($0)\"" }.joined(separator: ", ")
        }
    }

    private static func trim(_ d: Double) -> String {
        let s = String(format: "%.3f", d)
        var t = Substring(s)
        while t.hasSuffix("0") { t = t.dropLast() }
        if t.hasSuffix(".") { t = t.dropLast() }
        return String(t)
    }

    private static func literal(_ v: Stored) -> String {
        switch v {
        case .flag(let b): return b ? "true" : "false"
        case .whole(let n): return String(n)
        case .number(let d): return trim(d)
        case .word(let w): return "\"\(w)\""
        case .words(let all): return "[" + all.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
        }
    }

    /// The line without its comment and the blanks round it; a # inside quotes stays.
    private static func strip(_ line: String) -> String {
        var quoted = false, end = line.endIndex
        for i in line.indices {
            if line[i] == "\"" { quoted.toggle() }
            if line[i] == "#" && !quoted { end = i; break }
        }
        return line[..<end].trimmingCharacters(in: .whitespaces)
    }

    private static func value(_ s: String) -> Stored? {
        if s == "true" { return .flag(true) }
        if s == "false" { return .flag(false) }
        if let n = Int(s) { return .whole(n) }
        if let d = Double(s), d.isFinite { return .number(d) }
        if s.count >= 2, s.hasPrefix("\""), s.hasSuffix("\"") { return .word(String(s.dropFirst().dropLast())) }
        if s.hasPrefix("["), s.hasSuffix("]") {
            let inner = s.dropFirst().dropLast().trimmingCharacters(in: .whitespaces)
            if inner.isEmpty { return .words([]) }
            var all: [String] = []
            for part in inner.split(separator: ",") {
                guard case .word(let w)? = value(part.trimmingCharacters(in: .whitespaces)) else { return nil }
                all.append(w)
            }
            return .words(all)
        }
        return nil
    }
}
