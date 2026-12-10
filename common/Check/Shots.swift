// Pictures of one animal for whoever made it, and what it costs: drawn on the processor with a font of our own, so
// they can be made with no window server and no font of the system's.
import Foundation

/// What the pictures are taken of: when, at what hour, from which seed, and whether the animal is alone.
struct ShotOptions {
    /// seconds into the scene, one picture of each scene for each
    var at: [Float] = [12]
    /// the hour on the scene's clock at its start, going on with the scene; nil for the scene's own noon
    var hour: Float?
    var seed: UInt64 = 7
    /// every other animal left out of the scenes of its home too
    var alone = false

    /// `--at 8,8.5,9 --hour 6 --seed 3 --alone`; nil with a word it does not know
    init?(_ words: [String]) {
        var rest = words[...]
        while let w = rest.popFirst() {
            switch w {
            case "--alone": alone = true
            case "--at":
                let times = rest.popFirst().map { $0.split(separator: ",").compactMap { Float($0) } } ?? []
                guard !times.isEmpty, times.allSatisfy({ $0 >= 0 && $0 <= 3600 }) else { return nil }
                at = times.sorted()
            case "--hour":
                guard let h = rest.popFirst().flatMap(Float.init), h >= 0, h < 24 else { return nil }
                hour = h
            case "--seed":
                guard let n = rest.popFirst().flatMap(UInt64.init) else { return nil }
                seed = n
            default: return nil
            }
        }
    }

    /// what goes after the scene's name in a file's: nothing for the usual pictures
    func suffix(_ t: Float) -> String {
        var s = ""
        if at != [12] { s += "-at" + String(format: "%g", t) }
        if let h = hour { s += "-hour" + String(format: "%g", h) }
        if seed != 7 { s += "-seed\(seed)" }
        if alone { s += "-alone" }
        return s
    }
}

/// `build/check shots KEY DIR [OPTIONS]`: one picture for each scene of its home with a few of it there, and one of it
/// alone close up, into DIR as PNG files: at seed 7, 12 s in, at noon, unless the options say otherwise. Returns the
/// exit status.
func writeShots(_ key: String, _ dir: String, _ shot: ShotOptions) -> Int32 {
    Creatures.with(key == Probe.species.key ? [Probe.self] : []) {
        guard let s = Creatures.all.map({ $0.species }).first(where: { $0.key == key }), let stand = Stand(key: key) else {
            print("no animal is called \(key): \(Creatures.all.map { $0.species.key }.joined(separator: ", "))")
            return 2
        }
        let width = 1512, height = 982
        guard let layout = Layout(width: width, height: height) else { return 1 }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let atlas = Raster.Atlas.fixed(cellW: layout.cellW, cellH: layout.cellH)
        func shoot(_ kind: SceneKind, _ cast: SceneOptions, _ name: String) -> Bool {
            let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: shot.seed, kind: kind,
                                  density: layout.density, scattered: true, hidden: cast.hidden)
            scene.showHUD = false
            cast.apply(to: scene)
            var steps = 0, ok = true
            for t in shot.at {
                for _ in steps..<Int((t * 30).rounded()) {
                    if let h = shot.hour { scene.clock.hour = (h + scene.time / 3600).truncatingRemainder(dividingBy: 24) }
                    scene.advance(1 / 30)
                }
                steps = max(steps, Int((t * 30).rounded()))
                scene.render()
                let raster = Raster(width: width, height: height, layout: layout, atlas: atlas, hudAtlas: atlas)
                raster.draw(scene)
                let path = dir + "/" + name + shot.suffix(t) + ".png"
                guard FileManager.default.createFile(atPath: path, contents: Data(PNG.bytes(width: width, height: height, pixels: raster.pixels)))
                else { ok = false; continue }
                print(path)
            }
            return ok
        }
        var ok = true
        for kind in SceneKind.shown where s.home.contains(kind) && (s.realm != .floor || kind.hasFloor) {
            var cast = kind.defaults
            var o = cast.options(for: s)
            if shot.alone {
                cast = SceneOptions()
                cast.hidden = kind.defaults.hidden
            }
            o.on = true
            o.count = min(3, max(s.most, 1))
            cast.set(o, for: s)
            ok = shoot(kind, cast, kind.rawValue) && ok
        }
        return shoot(stand.kind, stand.cast, "closeup") && ok ? 0 : 1
    }
}

/// An animal added to the list costs little: in the reef, each of three of it takes no more than twice the time each
/// of three jellyfish does, measured in the same run, frame by frame. Returns the share of each, by its key.
@discardableResult
func checkCost() -> [String: Double] {
    guard let layout = Layout(width: 1512, height: 982) else { return [:] }
    /// how long a frame takes with `n` of it in the reef and nobody else, the median of many
    func frame(_ s: Species?, _ n: Int) -> Double {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: .reef,
                              density: layout.density, scattered: true)
        var o = SceneOptions()
        if let s = s {
            var so = SpeciesOptions()
            so.on = true
            so.count = n
            o.set(so, for: s)
        }
        o.apply(to: scene)
        for _ in 0..<30 { scene.advance(1 / 30); scene.render() }
        var times: [Double] = []
        for _ in 0..<90 {
            let began = ProcessInfo.processInfo.systemUptime
            scene.advance(1 / 30)
            scene.render()
            times.append(ProcessInfo.processInfo.systemUptime - began)
        }
        return times.sorted()[times.count / 2]
    }
    var shares: [String: Double] = [:]
    for type in Creatures.added {
        let s = type.species, n = min(3, max(s.most, 1))
        // measured twice when it looks too dear: another check may be running on the machine at the same time
        var share = Double.infinity
        for _ in 0..<2 where share > 2 {
            let none = frame(nil, 0), jelly = (frame(Jellyfish.species, 3) - none) / 3
            share = (frame(s, n) - none) / Double(n) / max(jelly, 1e-6)
        }
        expect(share <= 2, "each \(s.name) costs \(String(format: "%.1f", share)) times what a jellyfish does")
        shares[s.key] = share
    }
    return shares
}
