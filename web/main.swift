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
        // the close-ups have one creature each
        if kind == .stage { cast.fish = false; cast.jelly = false }
        if kind == .water { cast.fish = false; cast.crab = false }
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
let kinds: [SceneKind] = [.reef, .aquarium, .forest, .stage, .water]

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

/// One of the scene's options, by its place in `SceneOptions.fields`; a flag is on when `value` is not 0.
@_expose(wasm, "reef_set")
@_cdecl("reef_set")
public func reefSet(_ id: Int32, _ field: Int32, _ value: Float) {
    guard let tank = tanks[id], SceneOptions.fields.indices.contains(Int(field)) else { return }
    let f = SceneOptions.fields[Int(field)]
    switch f.kind {
    case .flag: f.put(&tank.cast, .flag(value != 0))
    case .whole, .wholes: f.put(&tank.cast, .whole(Int(value.rounded())))
    case .number: f.put(&tank.cast, .number(Double(value)))
    default: break
    }
}

@_expose(wasm, "reef_get")
@_cdecl("reef_get")
public func reefGet(_ id: Int32, _ field: Int32) -> Float {
    guard let tank = tanks[id], SceneOptions.fields.indices.contains(Int(field)) else { return 0 }
    switch SceneOptions.fields[Int(field)].get(tank.cast) {
    case .flag(let on): return on ? 1 : 0
    case .whole(let n): return Float(n)
    case .number(let x): return Float(x)
    default: return 0
    }
}

let keyList: UnsafeMutablePointer<UInt8> = {
    let text = Array(SceneOptions.fields.map(\.key).joined(separator: " ").utf8) + [0]
    let p = UnsafeMutablePointer<UInt8>.allocate(capacity: text.count)
    p.update(from: text, count: text.count)
    return p
}()

/// The keys of `SceneOptions.fields` in order, with a space between them and a zero at the end.
@_expose(wasm, "reef_keys")
@_cdecl("reef_keys")
public func reefKeys() -> UnsafeMutablePointer<UInt8> { keyList }
