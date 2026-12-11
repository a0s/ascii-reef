// ASCII Reef in a browser.
//
// The engine and the kit from ../common, compiled to WebAssembly as they are. This file stands where the
// Metal view stands: it sizes the grid with `Layout`, steps and renders a scene the way AsciiReefView does,
// and hands the three layers of a frame (cells, glow, backdrop) to the page, whose WebGL shader composes
// them as common/Kit/Compose.swift says.

final class Tank {
    let layout: Layout
    let scene: ReefScene
    var cast: SceneOptions
    let frame: UnsafeMutablePointer<UInt8>
    var layer: Int { layout.cols * layout.rows * 4 }

    init?(kind: SceneKind, width: Int, height: Int, scale: Double, charSize: Double, seed: UInt64, hidden: Set<Scenery>) {
        guard let l = Layout(width: width, height: height, scale: scale, charSize: charSize) else { return nil }
        layout = l
        cast = kind.defaults
        cast.hidden = hidden
        scene = ReefScene(cols: l.cols, rows: l.rows, cellAspect: l.cellAspect, seed: seed, kind: kind,
                          density: l.density, scattered: true, hidden: hidden)
        scene.showHUD = false
        frame = .allocate(capacity: l.cols * l.rows * 12)
    }

    deinit { frame.deallocate() }

    func step(_ dt: Float) {
        cast.apply(to: scene)
        scene.advance(dt)
        scene.render()
        let n = layer
        scene.cells.withUnsafeBufferPointer { frame.update(from: $0.baseAddress!, count: n) }
        scene.glow.withUnsafeBufferPointer { (frame + n).update(from: $0.baseAddress!, count: n) }
        scene.backdrop.withUnsafeBufferPointer { (frame + 2 * n).update(from: $0.baseAddress!, count: n) }
    }
}

var tanks: [Int32: Tank] = [:]
var lastTank: Int32 = 0

/// the order the page knows the scenes by
let kinds: [SceneKind] = [.reef, .aquarium, .forest, .stage, .water, .surface]

/// A scene for a canvas of `width` × `height` pixels; `hidden` has a bit for each of `Scenery.allCases`.
/// Returns its number, or 0 when the canvas is too small.
@_expose(wasm, "reef_open")
@_cdecl("reef_open")
public func reefOpen(_ kind: Int32, _ width: Int32, _ height: Int32, _ scale: Float, _ charSize: Float,
                     _ seedHigh: UInt32, _ seedLow: UInt32, _ hidden: UInt32) -> Int32 {
    let all = Scenery.allCases
    let left = Set(all.indices.filter { hidden & (1 << UInt32($0)) != 0 }.map { all[$0] })
    let seed = max((UInt64(seedHigh) << 32 | UInt64(seedLow)) >> 1, 1)
    guard kinds.indices.contains(Int(kind)),
          let tank = Tank(kind: kinds[Int(kind)], width: Int(width), height: Int(height), scale: Double(scale),
                          charSize: Double(charSize), seed: seed, hidden: left) else { return 0 }
    lastTank += 1
    tanks[lastTank] = tank
    return lastTank
}

@_expose(wasm, "reef_close")
@_cdecl("reef_close")
public func reefClose(_ id: Int32) { tanks[id] = nil }

/// The next frame, `dt` seconds on. Returns where its layers are: cells, glow, backdrop, each cols × rows × 4 bytes.
@_expose(wasm, "reef_step")
@_cdecl("reef_step")
public func reefStep(_ id: Int32, _ dt: Float) -> UnsafeMutablePointer<UInt8>? {
    guard let tank = tanks[id] else { return nil }
    tank.step(min(max(dt, 0), 0.1))
    return tank.frame
}

/// 0 cols, 1 rows, 2 cell width, 3 cell height, 4 and 5 the grid's corner, 6 characters on screen
@_expose(wasm, "reef_grid")
@_cdecl("reef_grid")
public func reefGrid(_ id: Int32, _ what: Int32) -> Int32 {
    guard let tank = tanks[id] else { return 0 }
    let l = tank.layout
    switch what {
    case 0: return Int32(l.cols)
    case 1: return Int32(l.rows)
    case 2: return Int32(l.cellW)
    case 3: return Int32(l.cellH)
    case 4: return Int32(l.originX)
    case 5: return Int32(l.originY)
    default: return Int32(tank.scene.charCount)
    }
}

/// the water's colours: 0...2 the top, 3...5 the deep
@_expose(wasm, "reef_water")
@_cdecl("reef_water")
public func reefWater(_ id: Int32, _ channel: Int32) -> Float {
    guard let tank = tanks[id] else { return 0 }
    let (top, deep) = tank.scene.water
    switch channel {
    case 0: return top.x
    case 1: return top.y
    case 2: return top.z
    case 3: return deep.x
    case 4: return deep.y
    default: return deep.z
    }
}

/// The options the page sets by number: what every scene has, in the order of `SceneOptions.fields`, then the knobs
/// of each scene's own place, which only a scene of that kind takes, under `<scene>.<key>`.
let pageFields: [(kind: SceneKind?, key: String, field: Field<SceneOptions>)] = {
    let shared = SceneOptions.fields
    var all = shared.map { (SceneKind?.none, $0.key, $0) }
    for kind in SceneKind.shown {
        for f in SceneOptions.fields(for: kind).dropFirst(shared.count) { all.append((kind, kind.rawValue + "." + f.key, f)) }
    }
    return all
}()

/// The field of that number, if the scene of this tank has it.
func pageField(_ tank: Tank, _ field: Int32) -> Field<SceneOptions>? {
    guard pageFields.indices.contains(Int(field)) else { return nil }
    let f = pageFields[Int(field)]
    return f.kind == nil || f.kind == tank.scene.kind ? f.field : nil
}

/// One of the scene's options, by its place in `pageFields`; a flag is on when `value` is not 0.
@_expose(wasm, "reef_set")
@_cdecl("reef_set")
public func reefSet(_ id: Int32, _ field: Int32, _ value: Float) {
    guard let tank = tanks[id], let f = pageField(tank, field) else { return }
    switch f.kind {
    case .flag: f.put(&tank.cast, .flag(value != 0))
    case .whole, .wholes: f.put(&tank.cast, .whole(Int(value.rounded())))
    case .number: f.put(&tank.cast, .number(Double(value)))
    case .word(let all) where all.indices.contains(Int(value)): f.put(&tank.cast, .word(all[Int(value)]))
    default: break
    }
}

@_expose(wasm, "reef_get")
@_cdecl("reef_get")
public func reefGet(_ id: Int32, _ field: Int32) -> Float {
    guard let tank = tanks[id], let f = pageField(tank, field) else { return 0 }
    switch f.get(tank.cast) {
    case .flag(let on): return on ? 1 : 0
    case .whole(let n): return Float(n)
    case .number(let x): return Float(x)
    case .word(let w):
        if case .word(let all) = f.kind { return Float(all.firstIndex(of: w) ?? 0) }
        return 0
    default: return 0
    }
}

let keyList: UnsafeMutablePointer<UInt8> = {
    let text = Array(pageFields.map(\.key).joined(separator: " ").utf8) + [0]
    let p = UnsafeMutablePointer<UInt8>.allocate(capacity: text.count)
    p.update(from: text, count: text.count)
    return p
}()

/// The keys of `pageFields` in order, with a space between them and a zero at the end.
@_expose(wasm, "reef_keys")
@_cdecl("reef_keys")
public func reefKeys() -> UnsafeMutablePointer<UInt8> { keyList }

/// a word as JSON has it
func text(_ s: String) -> String {
    var out = "\""
    for c in s {
        if c == "\"" || c == "\\" { out.append("\\") }
        out.append(c)
    }
    return out + "\""
}

/// Every species as the options windows lay it out, for the page to make a group of options for those it has none
/// for: `[{key, count, title, most, walks, rows: [{key, spread, title, min, max, step, percent} | {key, title, items}]}]`,
/// a choice set by the place of its word.
let speciesList: UnsafeMutablePointer<UInt8> = {
    let blocks = Panel.blocks.map { b -> String in
        let rows = b.rows.map { row -> String in
            switch row {
            case .slider(let s):
                return "{\"key\":\(text(s.key)),\"spread\":\(text(s.spreadKey)),\"title\":\(text(s.title)),"
                    + "\"min\":\(s.range.lowerBound),\"max\":\(s.range.upperBound),\"step\":\(s.step),"
                    + "\"percent\":\(s.shows(1).hasSuffix("%"))}"
            case .choice(let c):
                return "{\"key\":\(text(c.key)),\"title\":\(text(c.title)),\"items\":[\(c.items.map(text).joined(separator: ","))]}"
            }
        }
        return "{\"key\":\(text(b.key)),\"count\":\(text(b.countKey)),\"title\":\(text(b.title)),\"most\":\(b.counts.upperBound),"
            + "\"walks\":\(b.species.realm == .floor),\"rows\":[\(rows.joined(separator: ","))]}"
    }
    let bytes = Array(("[" + blocks.joined(separator: ",") + "]").utf8) + [0]
    let p = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
    p.update(from: bytes, count: bytes.count)
    return p
}()

@_expose(wasm, "reef_species")
@_cdecl("reef_species")
public func reefSpecies() -> UnsafeMutablePointer<UInt8> { speciesList }

/// The knobs of each scene's own place, for the page to show while that scene is on:
/// `[{scene, title, rows: [{key, title, min, max, step, unit}]}]`, `unit` being degrees, percent or nothing; a knob
/// that is a choice has `items`, its words' names in order, in place of the four.
let placeList: UnsafeMutablePointer<UInt8> = {
    let places = SceneKind.shown.filter { !$0.place.knobs.isEmpty }.map { kind -> String in
        let rows = kind.place.knobs.map { k -> String in
            let head = "{\"key\":\(text(kind.rawValue + "." + k.key)),\"title\":\(text(k.title)),"
            switch k.kind {
            case .number(let range, _, let step, let unit):
                let name: String
                switch unit {
                case .degrees: name = "degrees"
                case .percent: name = "percent"
                case .plain: name = ""
                }
                return head + "\"min\":\(range.lowerBound),\"max\":\(range.upperBound),\"step\":\(step),\"unit\":\(text(name))}"
            case .choice(let all):
                return head + "\"items\":[\(all.map { text($0.title) }.joined(separator: ","))]}"
            }
        }
        return "{\"scene\":\(text(kind.rawValue)),\"title\":\(text(kind.place.title)),\"rows\":[\(rows.joined(separator: ","))]}"
    }
    let bytes = Array(("[" + places.joined(separator: ",") + "]").utf8) + [0]
    let p = UnsafeMutablePointer<UInt8>.allocate(capacity: bytes.count)
    p.update(from: bytes, count: bytes.count)
    return p
}()

@_expose(wasm, "reef_places")
@_cdecl("reef_places")
public func reefPlaces() -> UnsafeMutablePointer<UInt8> { placeList }

/// The day outside, as the page has it: the hour, 0..<24 in local time, and the day of the year, 1...366.
@_expose(wasm, "reef_clock")
@_cdecl("reef_clock")
public func reefClock(_ id: Int32, _ hour: Float, _ day: Int32) {
    guard let tank = tanks[id], hour.isFinite else { return }
    tank.scene.clock = Clock(hour: min(max(hour, 0), 23.999), day: Int(min(max(day, 1), 366)))
}
