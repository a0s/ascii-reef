// `check metrics-diff BASE NEW [TOLERANCES]`: each measure of two reports of `check metrics`, and whether the new one
// is within what the table below allows.
import Foundation

/// How far a measure may move, first match wins. A pattern is the measure's name, `*` standing for anything.
///   same          not at all
///   zero          it must be 0
///   ceiling L a r at most L where it was at most L: a hard limit; where it was over L already, upto a r
///   upto a r      at most a + r × |base| over what it was; any less is better
///   band a r      at most a + r × |base| either way
///   ignore        not compared
/// A file of lines in this form, given after the two reports, comes before the table.
let metricTolerances = """
    timing.*                    ignore
    nan.count                   zero
    *.animals                   same
    overlap.*.max               upto 0.045 0.6
    overlap.*.p99               ceiling 0.02 0.01 0.6
    overlap.*.over02            ceiling 0 0.035 0.15
    jelly.belowFloor.max        ceiling 0.12 0.01 0.35
    crab.belowFloor.max         ceiling 0.04 0.01 0.5
    *.belowFloor.max            ceiling 0.01 0.01 0.35
    *.belowFloor.share          upto 0.01 0.3
    *.inClam.max                ceiling 0.01 0.02 0.5
    *.inClam.share              upto 0.005 0.2
    *.pastGlass.max             upto 0.05 0.35
    *.pastGlass.share           upto 0.01 0.35
    *.outsideRoom.max           upto 0.3 0.35
    *.outsideRoom.share         upto 0.01 0.2
    *.stuck.episodes            upto 80 1.5
    *.stuck.seconds             upto 100 1.5
    *.speed.p50                 band 0.005 0.15
    *.speed.p95                 band 0.01 0.15
    *.speed.p100                upto 5 4
    crab.jitter.p99             upto 0.012 0.5
    *.jitter.p99                upto 0.0005 0.5
    *.inView.share              band 0.1 0
    *.travelling.share          band 0.03 0.1
    silt.raisedPerMin           band 5 0.25
    silt.peak                   band 20 0.25
    fish.moodChanges.per10min   band 1 0.2
    fish.alarmsWhilePeering     band 5 0.5
    fish.boltWithin1s.share     band 0.15 0
    fish.turnRate.p99           band 0.05 0.15
    crab.bursts.perMin          band 0.2 0.15
    crab.pauses.perMin          band 0.2 0.15
    crab.walking.share          band 0.02 0.15
    crab.forward.p95            upto 0.02 0.1
    crab.alarms.perMin          band 0.05 0.3
    crab.*Cues.perMin           band 1 0.2
    crab.*Cues.perMetre         band 2 0.2
    jelly.beatHz.*              band 0.01 0.1
    jelly.pulledIn.p95          band 0.02 0.1
    jelly.beatTravel.*          band 0.02 0.15
    jelly.axisY.p05             band 0.02 0.05
    jelly.height.p05            band 0.05 0.2
    *.height.p50                band 0.1 0.1
    *.low.share                 upto 0.02 0.5
    *.lowStay.*                 upto 30 1
    *                           band 0.01 0.1
    """

private enum Allowance {
    case same, zero, ignore
    case ceiling(Double, Double, Double)
    case upto(Double, Double)
    case band(Double, Double)

    init?(_ words: [Substring]) {
        func n(_ i: Int) -> Double? { i < words.count ? Double(words[i]) : nil }
        switch words.first {
        case "same": self = .same
        case "zero": self = .zero
        case "ignore": self = .ignore
        case "ceiling": guard let l = n(1), let a = n(2), let r = n(3) else { return nil }; self = .ceiling(l, a, r)
        case "upto": guard let a = n(1), let r = n(2) else { return nil }; self = .upto(a, r)
        case "band": guard let a = n(1), let r = n(2) else { return nil }; self = .band(a, r)
        default: return nil
        }
    }

    /// nil: not compared
    func passes(_ base: String, _ new: String) -> Bool? {
        if case .ignore = self { return nil }
        guard let b = Double(base), let n = Double(new) else { return base == new }
        switch self {
        case .ignore: return nil
        case .same: return b == n
        case .zero: return n == 0
        case .ceiling(let limit, let a, let r): return b <= limit ? n <= limit : n <= b + a + r * abs(b)
        case .upto(let a, let r): return n <= b + a + r * abs(b)
        case .band(let a, let r): return abs(n - b) <= a + r * abs(b)
        }
    }
}

private func glob(_ pattern: Substring, _ s: Substring) -> Bool {
    guard let star = pattern.firstIndex(of: "*") else { return pattern == s }
    let head = pattern[..<star], rest = pattern[pattern.index(after: star)...]
    guard s.hasPrefix(head) else { return false }
    var from = s.index(s.startIndex, offsetBy: head.count)
    while true {
        if glob(rest, s[from...]) { return true }
        if from == s.endIndex { return false }
        from = s.index(after: from)
    }
}

private func readMetrics(_ path: String) -> (values: [(key: String, value: String)], run: String)? {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
    var values: [(String, String)] = []
    var run = ""
    for line in text.split(separator: "\n") {
        if line.hasPrefix("# run:") { run = String(line) }
        if line.hasPrefix("#") { continue }
        guard let space = line.lastIndex(of: " ") else { continue }
        values.append((String(line[..<space]), String(line[line.index(after: space)...])))
    }
    return (values, run)
}

/// Prints every measure with its verdict; 0 if all pass, 1 if any fails, 2 if a file cannot be read.
func diffMetrics(_ basePath: String, _ newPath: String, tolerances: String?) -> Int32 {
    guard let base = readMetrics(basePath), let new = readMetrics(newPath) else {
        FileHandle.standardError.write("metrics-diff: cannot read \(basePath) or \(newPath)\n".data(using: .utf8)!)
        return 2
    }
    var rules: [(Substring, Allowance)] = []
    var extra = ""
    if let path = tolerances {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
            FileHandle.standardError.write("metrics-diff: cannot read \(path)\n".data(using: .utf8)!)
            return 2
        }
        extra = text
    }
    for line in (extra + "\n" + metricTolerances).split(separator: "\n") {
        let words = line.split(separator: " ")
        guard let pattern = words.first, !pattern.hasPrefix("#") else { continue }
        guard let rule = Allowance(Array(words.dropFirst())) else {
            FileHandle.standardError.write("metrics-diff: cannot read the tolerance \"\(line)\"\n".data(using: .utf8)!)
            return 2
        }
        rules.append((pattern, rule))
    }
    if base.run != new.run { print("# the two were not run alike: \(base.run) | \(new.run)") }
    let was = Dictionary(base.values, uniquingKeysWith: { a, _ in a })
    let now = Dictionary(new.values, uniquingKeysWith: { a, _ in a })
    var keys = base.values.map(\.key)
    keys += new.values.map(\.key).filter { was[$0] == nil }
    var failed = 0, compared = 0
    for key in keys {
        // the scene and the options, then the measure
        let measure = key.split(separator: " ").last ?? ""
        let rule = rules.first { glob($0.0, measure) }?.1 ?? .band(0.01, 0.1)
        let b = was[key] ?? "absent", n = now[key] ?? "absent"
        guard let ok = rule.passes(b, n) else { continue }
        compared += 1
        if !ok { failed += 1 }
        var change = ""
        if let x = Double(b), let y = Double(n) {
            change = String(format: "%+.4f", y - x)
            if x != 0 { change += String(format: " (%+.0f%%)", (y - x) / abs(x) * 100) }
        }
        let name = key.padding(toLength: max(key.count, 48), withPad: " ", startingAt: 0)
        print("\(ok ? "PASS" : "FAIL") \(name) \(b.padding(toLength: 10, withPad: " ", startingAt: 0)) "
              + "\(n.padding(toLength: 10, withPad: " ", startingAt: 0)) \(change)")
    }
    print("metrics-diff: \(compared) measures, \(failed) failed")
    return failed > 0 ? 1 : 0
}
