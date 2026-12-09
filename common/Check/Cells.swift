// Cell files: "cols rows\n", then per cell 12 bytes: mat, who (1 + index in Creatures.all, 0 not a creature, 255 no owner), cell r g b glyph, glow r g b, backdrop r g b.
import Foundation

private let recordSize = 12

private func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(2)
}

private func frameBytes(_ scene: ReefScene) -> [UInt8] {
    var out = Array("\(scene.cols) \(scene.rows)\n".utf8)
    out.reserveCapacity(out.count + scene.cols * scene.rows * recordSize)
    for i in 0..<scene.cols * scene.rows {
        let mat = scene.buf.mat[i]
        var who: UInt8 = 0
        if mat == Mat.creature {
            who = scene.speciesIndex(ofCell: i).map { UInt8(clamping: $0 + 1) } ?? 255
        }
        out.append(mat)
        out.append(who)
        out += scene.cells[i * 4 ..< i * 4 + 4]
        out += scene.glow[i * 4 ..< i * 4 + 3]
        out += scene.backdrop[i * 4 ..< i * 4 + 3]
    }
    return out
}

func writeCells(_ dir: String) {
    do {
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    } catch {
        fail("cannot make \(dir): \(error)")
    }
    var written = 0
    func draw(_ kind: SceneKind, seed: UInt64, scattered: Bool, set: (name: String, options: SceneOptions, hidden: Set<Scenery>)) {
        guard let layout = Layout(width: 1280, height: 800, charSize: 1.0) else { fatalError("no layout") }
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                              density: layout.density, scattered: scattered, hidden: set.hidden)
        scene.showHUD = false
        set.options.apply(to: scene)
        for step in 1...900 {
            scene.advance(1 / 30)
            guard [60, 300, 900].contains(step) else { continue }
            scene.render()
            let name = "\(kind.rawValue)-seed\(seed)-sc\(scattered ? 1 : 0)-\(set.name)-step\(step).cells"
            do {
                try Data(frameBytes(scene)).write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
            } catch {
                fail("cannot write \(name): \(error)")
            }
            written += 1
        }
    }
    for kind in SceneKind.allCases {
        for set in optionSets(of: kind) where set.name == "defaults" || set.name == "full" {
            draw(kind, seed: 7, scattered: false, set: set)
        }
    }
    for kind in SceneKind.allCases {
        for set in optionSets(of: kind) where set.name == "defaults" {
            draw(kind, seed: 1234, scattered: true, set: set)
        }
    }
    print("wrote \(written) frames to \(dir)")
}

private struct CellFile {
    let cols: Int
    let rows: Int
    let data: [UInt8]
    let base: Int

    func byte(_ cell: Int, _ offset: Int) -> UInt8 { data[base + cell * recordSize + offset] }

    func maxDiff(_ other: CellFile, _ cell: Int, _ offset: Int) -> Int {
        (0..<3).map { abs(Int(byte(cell, offset + $0)) - Int(other.byte(cell, offset + $0))) }.max() ?? 0
    }
}

private func readCells(_ path: String) -> CellFile? {
    guard let raw = FileManager.default.contents(atPath: path) else { return nil }
    let data = [UInt8](raw)
    guard let nl = data.firstIndex(of: 10) else { return nil }
    let size = String(decoding: data[..<nl], as: UTF8.self).split(separator: " ").compactMap { Int($0) }
    guard size.count == 2, size[0] > 0, size[1] > 0, data.count - nl - 1 == size[0] * size[1] * recordSize else { return nil }
    return CellFile(cols: size[0], rows: size[1], data: data, base: nl + 1)
}

private struct CellClass: Hashable, Comparable {
    let name: String
    let group: Int
    let sub: Int

    static func < (a: CellClass, b: CellClass) -> Bool { (a.group, a.sub) < (b.group, b.sub) }
}

private let listedMats: [(mat: UInt8, name: String)] = [
    (Mat.empty, "empty"), (Mat.direct, "direct"), (Mat.sand, "sand"), (Mat.wall, "wall"), (Mat.stone, "stone"),
    (Mat.arm, "arm"), (Mat.clam, "clam"), (Mat.weed, "weed"), (Mat.kelp, "kelp"), (Mat.fan, "fan"),
]

private func cellClass(mat: UInt8, who: UInt8) -> CellClass {
    if mat == Mat.creature {
        if who > 0 && Int(who) <= Creatures.all.count {
            return CellClass(name: Creatures.all[Int(who) - 1].species.key, group: 1, sub: Int(who))
        }
        return CellClass(name: "creature?", group: 2, sub: 0)
    }
    if let i = listedMats.firstIndex(where: { $0.mat == mat }) {
        return CellClass(name: listedMats[i].name, group: 0, sub: i)
    }
    return CellClass(name: "mat\(mat)", group: 3, sub: Int(mat))
}

private struct Tally {
    var cells = 0
    var changed = 0
    var glyph = 0
    var colour = 0
    var colourMax = 0
    var backdrop = 0
    var backdropMax = 0
    var glow = 0
    var glowMax = 0

    var differs: Bool { changed + glyph + colour + backdrop + glow > 0 }
    var touched: Bool { changed + glyph + colour > 0 }

    mutating func add(_ o: Tally) {
        cells += o.cells; changed += o.changed; glyph += o.glyph; colour += o.colour; backdrop += o.backdrop; glow += o.glow
        colourMax = max(colourMax, o.colourMax); backdropMax = max(backdropMax, o.backdropMax); glowMax = max(glowMax, o.glowMax)
    }
}

private func compare(_ a: CellFile, _ b: CellFile) -> [CellClass: Tally] {
    var tallies: [CellClass: Tally] = [:]
    for i in 0..<a.cols * a.rows {
        let cls = cellClass(mat: a.byte(i, 0), who: a.byte(i, 1))
        var t = tallies[cls, default: Tally()]
        t.cells += 1
        if a.byte(i, 0) != b.byte(i, 0) || a.byte(i, 1) != b.byte(i, 1) {
            t.changed += 1
        } else if a.byte(i, 5) != b.byte(i, 5) {
            t.glyph += 1
        } else if a.maxDiff(b, i, 2) > 0 {
            t.colour += 1
            t.colourMax = max(t.colourMax, a.maxDiff(b, i, 2))
        }
        let g = a.maxDiff(b, i, 6)
        if g > 0 {
            t.glow += 1
            t.glowMax = max(t.glowMax, g)
        }
        let k = a.maxDiff(b, i, 9)
        if k > 0 {
            t.backdrop += 1
            t.backdropMax = max(t.backdropMax, k)
        }
        tallies[cls] = t
    }
    return tallies
}

private func padded(_ s: String, _ width: Int, left: Bool) -> String {
    let fill = String(repeating: " ", count: max(width - s.count, 0))
    return left ? s + fill : fill + s
}

func compareCells(_ dirA: String, _ dirB: String) -> Int32 {
    func names(_ dir: String) -> [String]? {
        guard let all = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return nil }
        return all.filter { $0.hasSuffix(".cells") }.sorted()
    }
    guard let namesA = names(dirA) else { fail("cannot read \(dirA)") }
    guard let namesB = names(dirB) else { fail("cannot read \(dirB)") }
    let inA = Set(namesA), inB = Set(namesB)
    for n in namesA where !inB.contains(n) { print("only in \(dirA): \(n)") }
    for n in namesB where !inA.contains(n) { print("only in \(dirB): \(n)") }

    var status: Int32 = 0
    var compared = 0
    var differing = 0
    var total: [CellClass: Tally] = [:]
    for n in namesA where inB.contains(n) {
        guard let a = readCells(dirA + "/" + n), let b = readCells(dirB + "/" + n) else {
            FileHandle.standardError.write("cannot read \(n)\n".data(using: .utf8)!)
            status = 2
            continue
        }
        guard a.cols == b.cols && a.rows == b.rows else {
            FileHandle.standardError.write("\(n): \(a.cols) \(a.rows) in A, \(b.cols) \(b.rows) in B\n".data(using: .utf8)!)
            status = 2
            continue
        }
        compared += 1
        let tallies = compare(a, b)
        for (cls, t) in tallies { total[cls, default: Tally()].add(t) }
        let shown = tallies.keys.filter { tallies[$0]!.differs }.sorted()
        guard !shown.isEmpty else { continue }
        differing += 1
        let parts = shown.map { cls -> String in
            let t = tallies[cls]!
            return "\(cls.name) class:\(t.changed) glyph:\(t.glyph) colour:\(t.colour)(max \(t.colourMax)) "
                + "backdrop:\(t.backdrop)(max \(t.backdropMax)) glow:\(t.glow)(max \(t.glowMax))"
        }
        print("\(n): " + parts.joined(separator: " | "))
    }

    let header = ["class (in A)", "cells", "class", "glyph", "colour", "colour max", "backdrop", "backdrop max", "glow", "glow max"]
    var rows = [header]
    for cls in total.keys.sorted() where total[cls]!.differs {
        let t = total[cls]!
        rows.append([cls.name, "\(t.cells)", "\(t.changed)", "\(t.glyph)", "\(t.colour)", "\(t.colourMax)",
                     "\(t.backdrop)", "\(t.backdropMax)", "\(t.glow)", "\(t.glowMax)"])
    }
    if rows.count > 1 {
        if differing > 0 { print("") }
        let widths = header.indices.map { col in rows.map { $0[col].count }.max() ?? 0 }
        for row in rows {
            print(row.indices.map { padded(row[$0], widths[$0], left: $0 == 0) }.joined(separator: "  "))
        }
    }

    let touched = total.keys.sorted().filter { total[$0]!.touched }.map(\.name)
    let glowOnly = total.keys.sorted().filter { !total[$0]!.touched && total[$0]!.differs }.map(\.name)
    var last = "\(differing) of \(compared) frames differ; classes touched: \(touched.isEmpty ? "none" : touched.joined(separator: ", "))"
    if !glowOnly.isEmpty { last += "; glow only in: \(glowOnly.joined(separator: ", "))" }
    print(last)
    return status
}
