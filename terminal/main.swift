// ASCII Reef in a terminal.
//
// The scene is the screen saver's own engine, compiled from ../common as it is. This file stands where
// the Metal view stands: it sizes the grid to the terminal, steps and renders the scene the way
// AsciiReefView does, and draws every cell as common/Kit/Compose.swift says a frame is composed:
//
//   background = the water (top to deep, with its vignette) + backdrop + glow
//   cell       = the glyph, in its own colour, over that background
//
// The options are the screen saver's, read from the settings file; the command line goes over them.
// A terminal with 24-bit colour draws a glyph in a foreground colour over a background colour: the same
// blend the shader makes with its glyph atlas. Only the cells that changed are sent.

import Foundation

// MARK: - options

struct Opts {
    var scene: String?            // a SceneChoice: one of SceneKind.shown, or random
    var fps: Int?
    var hud: Bool?
    var settings = SettingsFile.defaultPath()
    var checkSettings = false
    var seed: UInt64?
    var fish: Int?                // 0 leaves it out
    var crabs: Int?
    var jellies: Int?
    var lowest: Float?
    /// OLED drift, in characters
    var drift: Float?
    var outlined = false
    var hide: Set<Scenery> = []
    var aspect: Float?
    var colors256 = false
    /// a cell is sent again only when its colour moved more than this many levels (of 255) from what is on screen
    var tolerance = 3
    /// as a screen saver: the D-pad changes the scene, any other key or the trackball ends it
    var saver = false
    /// where to note when the D-pad was last pressed (for the idle watcher, so a D-pad press does not wake it)
    var dpadNote: String?
    // headless
    var dump = false
    var ansi = false
    var frames = 1
    var at: Float = 8
    var cols = 0
    var rows = 0
    var bench: Float = 0
    var printOptions = false
    /// one animal alone, by its key
    var creature: String?
    /// `--set` and `--<animal> N`, over the settings file
    var extra = SceneFlags()
}

let usage = """
asciireef - the ASCII Reef screen saver, in a terminal

  asciireef [--settings FILE] [--scene \(SceneChoice.allCases.map(\.rawValue).joined(separator: "|"))] [--fps 30|60|0] [--no-hud] [--seed N]
            [--drift 0|0.5..10] [--fish 0-9] [--crabs 0-9] [--jellies 0-9] [--lowest 0..1] [--outlined]
            [--hide anemone,fans,stones,grass,clam,kelp] [--aspect H/W] [--256] [--tolerance 0-32]
            [--saver [--dpad-note FILE]]

  keys:  D-pad/arrows: left/right the scene before/after, up/down the same scene laid out anew
         space/n next scene   r start over   h status line   f fish   c crab   j jellyfish
         o crab's legs outlined/strokes   1-9 the first, second... animal   q or Esc quit
  --saver: the D-pad changes the scene; any other key, a click or the trackball ends it

  headless:
  asciireef --dump [--ansi] [--scene S] [--cols C --rows R] [--at SECONDS] [--frames N] [--seed N]
  asciireef --bench SECONDS [--scene S] [--cols C --rows R]
  asciireef --check-settings [--settings FILE]
  asciireef --print-options [options]   each scene's options as the settings and these flags make them
  asciireef --creature KEY   one animal alone, close up, with keys for what can be turned about it

  \(SceneFlags.help.replacingOccurrences(of: "\n", with: "\n  "))

The options not given here come from the settings file, the screen saver's own:
  \(SettingsFile.defaultPath())
--check-settings says what in it cannot be read, and writes it out whole when there is none.

The scene is ASCII Reef's own engine (common/); this program only puts it on a terminal.
Needs a terminal with 24-bit colour (or --256).
"""

func parseOpts() -> Opts {
    var o = Opts()
    var args = Array(CommandLine.arguments.dropFirst())
    func fail(_ m: String) -> Never {
        fputs("asciireef: \(m)\n\n\(usage)\n", stderr)
        exit(2)
    }
    while !args.isEmpty {
        let a = args.removeFirst()
        func value() -> String {
            guard !args.isEmpty else { fail("\(a) needs a value") }
            return args.removeFirst()
        }
        func int(_ lo: Int, _ hi: Int) -> Int {
            let v = value()
            guard let n = Int(v), n >= lo, n <= hi else { fail("\(a) takes \(lo)...\(hi), not \(v)") }
            return n
        }
        switch a {
        case "-h", "--help": print(usage); exit(0)
        case "--scene":
            var name = value()
            if name == "kelp" { name = "forest" }
            guard SceneChoice(rawValue: name) != nil else { fail("unknown scene \(name)") }
            o.scene = name
        case "--fps":
            let n = int(0, 60)
            guard n == 0 || n >= 5 else { fail("--fps takes 0 (unlimited) or 5...60, not \(n)") }
            o.fps = n
        case "--settings": o.settings = value()
        case "--check-settings": o.checkSettings = true
        case "--no-hud": o.hud = false
        case "--hud": o.hud = true
        case "--seed": guard let s = UInt64(value()) else { fail("--seed takes a number") }; o.seed = s
        case "--fish": o.fish = int(0, Fish.species.most)
        case "--crabs", "--crab": o.crabs = int(0, Crab.species.most)
        case "--jellies", "--jelly": o.jellies = int(0, Jellyfish.species.most)
        case "--lowest": guard let v = Float(value()) else { fail("--lowest takes 0...1") }; o.lowest = min(max(v, 0), 1)
        case "--drift":
            let v = value()
            guard let d = Float(v), !d.isNaN else { fail("--drift takes 0 (off) or 0.5...10 characters, not \(v)") }
            o.drift = Preferences.drift.snap(min(max(d, -1), 11))
        case "--outlined": o.outlined = true
        case "--hide":
            for name in value().split(separator: ",") {
                guard let s = Scenery(rawValue: String(name)) else { fail("unknown scenery \(name)") }
                o.hide.insert(s)
            }
        case "--aspect": guard let v = Float(value()), v > 0.5, v < 4 else { fail("--aspect takes a cell height/width, ~2") }; o.aspect = v
        case "--256": o.colors256 = true
        case "--saver": o.saver = true
        case "--dpad-note": o.dpadNote = value()
        case "--tolerance": o.tolerance = int(0, 32)
        case "--dump": o.dump = true
        case "--ansi": o.ansi = true
        case "--frames": o.frames = int(1, 10000)
        case "--at": guard let v = Float(value()), v >= 0 else { fail("--at takes seconds") }; o.at = v
        case "--cols": o.cols = int(8, 2000)
        case "--rows": o.rows = int(4, 1000)
        case "--bench": guard let v = Float(value()), v > 0 else { fail("--bench takes seconds") }; o.bench = v
        case "--print-options": o.printOptions = true
        case "--creature": o.creature = value()
        default:
            do {
                if try !o.extra.take(a, &args) { fail("unknown option \(a)") }
            } catch { fail("\(error)") }
        }
    }
    return o
}

// MARK: - who is in each scene

/// The scene's options from the settings, with what the command line says over them.
func sceneOptions(_ kind: SceneKind, _ o: Opts, _ prefs: Preferences) -> SceneOptions {
    var c = prefs.options(for: kind)
    if o.outlined { c.change(Crab.species) { $0.choices["outline"] = "outlined" } }
    for (s, n) in [(Fish.species, o.fish), (Crab.species, o.crabs), (Jellyfish.species, o.jellies)] {
        guard let n else { continue }
        c.change(s) { $0.on = n > 0; $0.count = max(n, 1) }
    }
    if let l = o.lowest { c.change(Fish.species) { $0.amounts["lowest"] = l } }
    c.hidden.formUnion(o.hide)
    return c
}

func sceneKind(_ name: String) -> SceneKind {
    SceneChoice(rawValue: name)?.kind ?? SceneKind.shown.randomElement() ?? .reef
}

// MARK: - the terminal

func now() -> Double {
    var ts = timespec()
    clock_gettime(CLOCK_MONOTONIC, &ts)
    return Double(ts.tv_sec) + Double(ts.tv_nsec) * 1e-9
}

func writeAll(_ p: UnsafePointer<UInt8>, _ n: Int) {
    var off = 0, stalls = 0
    while off < n {
        let w = write(1, p + off, n - off)
        if w > 0 { off += w; stalls = 0 } else {
            stalls += 1
            if stalls > 1000 { return }
            usleep(1000)
        }
    }
}

func say(_ s: String) {
    var s = s
    s.withUTF8 { writeAll($0.baseAddress!, $0.count) }
}

var gotResize: Int32 = 0
var gotQuit: Int32 = 0

enum Key: Equatable {
    case char(UInt8)
    case up, down, left, right
    case esc
    case mouse(Mouse)
    /// a function key or sequence we do not use
    case other

    var isArrow: Bool { self == .up || self == .down || self == .left || self == .right }
}

/// A mouse report: where the pointer is (in cells, from 1), and whether it is a movement rather than a button.
struct Mouse: Equatable {
    let motion: Bool
    let x: Int
    let y: Int
}

/// Tells the mouse moving from the movement reports a terminal makes up by itself. When the screen saver's window
/// appears under the pointer, when the window manager makes it full screen, and when a window that covered it goes
/// away, the cell under a pointer that did not move changes, and a terminal can report that as movement (alacritty
/// does, once each time). So the reports in the first second and in the half second after a resize, or else the
/// first report, only say where the pointer is; a movement counts when it takes the pointer two cells or more from
/// there (one cell can be the pointer resting on a cell's edge).
struct PointerWatch {
    var quietUntil: Double
    var seen: (x: Int, y: Int)? = nil

    mutating func resized(at t: Double) {
        quietUntil = max(quietUntil, t + 0.5)
        seen = nil
    }

    mutating func moved(_ m: Mouse, at t: Double) -> Bool {
        guard t >= quietUntil, let s = seen else { seen = (m.x, m.y); return false }
        return abs(m.x - s.x) + abs(m.y - s.y) >= 2
    }
}

/// Note the moment of a D-pad press (CLOCK_MONOTONIC seconds, as Python's time.monotonic()), so the idle
/// watcher can tell a press that changed the scene from one that should wake the screen.
func noteDpad(_ path: String?) {
    guard let path = path else { return }
    let tmp = path + ".tmp"
    // a new file of our own, never one a link points to: the note may be in a folder others can write to
    unlink(tmp)
    let fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
    guard fd >= 0 else { return }
    var line = String(format: "%.3f\n", now())
    line.withUTF8 { _ = write(fd, $0.baseAddress, $0.count) }
    close(fd)
    rename(tmp, path)
}

final class Term {
    private var saved = termios()
    private var raw = false

    func enter(mouse: Bool = false) {
        if tcgetattr(0, &saved) == 0 {
            var t = saved
            t.c_lflag &= ~tcflag_t(ICANON | ECHO)
            withUnsafeMutableBytes(of: &t.c_cc) { cc in
                cc[Int(VMIN)] = 0
                cc[Int(VTIME)] = 0
            }
            raw = tcsetattr(0, TCSANOW, &t) == 0
        }
        // own screen, no cursor, no wrapping at the right edge
        say("\u{1b}[?1049h\u{1b}[?25l\u{1b}[?7l\u{1b}[0m\u{1b}[2J")
        // every mouse move and click reported (SGR form): the trackball ends a screen saver
        if mouse { say("\u{1b}[?1003h\u{1b}[?1006h") }
    }

    /// Whether the terminal's own background was set to the scene's edges (OSC 11), to be reset on leaving.
    var tinted = false

    /// The terminal's own background, for its padding and the pixels left over around the grid: the colour of the
    /// scene's edges, so the reef reaches the edge of the window with no frame of another colour around it.
    func tint(_ c: UInt32) {
        let hex: [UInt8] = Array("0123456789abcdef".utf8)
        var s: [UInt8] = Array("\u{1b}]11;#".utf8)
        for shift in stride(from: 20, through: 0, by: -4) { s.append(hex[Int((c >> UInt32(shift)) & 15)]) }
        s += [27, 92]
        s.withUnsafeBufferPointer { writeAll($0.baseAddress!, $0.count) }
        tinted = true
    }

    func leave() {
        if tinted { say("\u{1b}]111\u{1b}\\") }    // the terminal's own background back
        say("\u{1b}[?1003l\u{1b}[?1006l\u{1b}[0m\u{1b}[2J\u{1b}[?7h\u{1b}[?25h\u{1b}[?1049l")
        if raw { tcsetattr(0, TCSANOW, &saved); raw = false }
    }

    func size() -> (cols: Int, rows: Int, xpix: Int, ypix: Int)? {
        var ws = winsize()
        guard ioctl(1, UInt(TIOCGWINSZ), &ws) == 0, ws.ws_col > 0, ws.ws_row > 0 else { return nil }
        return (Int(ws.ws_col), Int(ws.ws_row), Int(ws.ws_xpixel), Int(ws.ws_ypixel))
    }

    /// What came in since the last call: keys, the arrows (the uConsole's D-pad), mouse reports, a lone Esc.
    func keys() -> [Key] {
        var got = [UInt8]()
        var b = [UInt8](repeating: 0, count: 256)
        while true {
            let n = read(0, &b, b.count)
            if n <= 0 { break }
            got += b[0..<n]
        }
        return Term.parse(got)
    }

    static func parse(_ got: [UInt8]) -> [Key] {
        var out = [Key]()
        var i = 0
        while i < got.count {
            let c = got[i]
            guard c == 27 else { out.append(.char(c)); i += 1; continue }
            // Esc alone (nothing after it in this read) is the Esc key
            guard i + 1 < got.count else { out.append(.esc); i += 1; continue }
            let intro = got[i + 1]
            if intro == 91 || intro == 79 {               // CSI "Esc [" or SS3 "Esc O"
                if intro == 91, i + 2 < got.count, got[i + 2] == 77 {
                    // X10 mouse report: Esc [ M b x y, each plus 32
                    if i + 5 < got.count {
                        let b = Int(got[i + 3]) - 32
                        out.append(.mouse(Mouse(motion: b & 32 != 0, x: Int(got[i + 4]) - 32, y: Int(got[i + 5]) - 32)))
                    } else {
                        out.append(.other)
                    }
                    i += 6
                    continue
                }
                let sgrMouse = intro == 91 && i + 2 < got.count && got[i + 2] == 60   // Esc [ < ... M/m
                var j = i + 2
                while j < got.count, !(got[j] >= 64 && got[j] <= 126) { j += 1 }
                let final = j < got.count ? got[j] : 0
                if sgrMouse {
                    // Esc [ < b ; x ; y, then M for a press or a movement, m for a release
                    let f = got[(i + 3)..<j].split(separator: 59).map { Int(String(decoding: $0, as: UTF8.self)) ?? 0 }
                    let b = f.count > 0 ? f[0] : 0
                    out.append(.mouse(Mouse(motion: final == 77 && b & 32 != 0,
                                            x: f.count > 1 ? f[1] : 0, y: f.count > 2 ? f[2] : 0)))
                } else {
                    switch final {
                    case 65: out.append(.up)                // A
                    case 66: out.append(.down)              // B
                    case 67: out.append(.right)             // C
                    case 68: out.append(.left)              // D
                    default: out.append(.other)             // other function keys
                    }
                }
                i = j + 1
                continue
            }
            out.append(.esc)                              // Esc, then an ordinary key
            i += 1
        }
        return out
    }
}

// MARK: - drawing cells

/// The nearest of xterm's 256 colours, for terminals without 24-bit colour.
let xterm256: [UInt8] = {
    let levels: [Int] = [0, 95, 135, 175, 215, 255]
    func nearestLevel(_ v: Int) -> Int {
        var best = 0
        for k in 1..<6 where abs(levels[k] - v) < abs(levels[best] - v) { best = k }
        return best
    }
    var lut = [UInt8](repeating: 0, count: 32 * 32 * 32)
    for r5 in 0..<32 { for g5 in 0..<32 { for b5 in 0..<32 {
        let r = r5 * 255 / 31, g = g5 * 255 / 31, b = b5 * 255 / 31
        let (ri, gi, bi) = (nearestLevel(r), nearestLevel(g), nearestLevel(b))
        let cube = 16 + 36 * ri + 6 * gi + bi
        let cd = (levels[ri] - r) * (levels[ri] - r) + (levels[gi] - g) * (levels[gi] - g) + (levels[bi] - b) * (levels[bi] - b)
        let avg = (r + g + b) / 3
        let gk = min(max((avg - 8 + 5) / 10, 0), 23)
        let gv = 8 + 10 * gk
        let gd = (gv - r) * (gv - r) + (gv - g) * (gv - g) + (gv - b) * (gv - b)
        lut[(r5 << 10) | (g5 << 5) | b5] = UInt8(gd < cd ? 232 + gk : cube)
    }}}
    return lut
}()

/// Three ASCII digits (or fewer) for 0...255.
let decimal: [[UInt8]] = (0...255).map { Array(String($0).utf8) }

final class Painter {
    let cols: Int, rows: Int
    private let water: [V3]
    private var onG: [UInt8], onF: [UInt32], onB: [UInt32]
    private var fresh = true
    private let use256: Bool
    private let tol: UInt32
    private let cap: Int
    let out: UnsafeMutablePointer<UInt8>
    private(set) var n = 0

    init(cols: Int, rows: Int, water: (top: V3, deep: V3), use256: Bool, tolerance: Int = 0) {
        self.cols = cols
        self.rows = rows
        self.use256 = use256
        tol = UInt32(tolerance)
        var w = [V3](repeating: .zero, count: cols * rows)
        for r in 0..<rows {
            for c in 0..<cols {
                w[r * cols + c] = Compose.water(top: water.top, deep: water.deep,
                                                u: (Float(c) + 0.5) / Float(cols), v: (Float(r) + 0.5) / Float(rows))
            }
        }
        self.water = w
        onG = [UInt8](repeating: 0, count: cols * rows)
        onF = [UInt32](repeating: 0, count: cols * rows)
        onB = onF
        cap = cols * rows * 48 + 4096
        out = .allocate(capacity: cap)
    }

    deinit { out.deallocate() }

    /// Next frame draws every cell, whatever was there.
    func invalidate() { fresh = true }

    /// The average background of the cells along the edges, as on screen: the colour for the terminal's own
    /// background, which shows in its padding and in the pixels left over around the grid.
    func edge() -> UInt32 {
        var r = 0, g = 0, b = 0, n = 0
        @inline(__always) func add(_ i: Int) {
            let c = onB[i]; r += Int(c >> 16); g += Int((c >> 8) & 255); b += Int(c & 255); n += 1
        }
        for c in 0..<cols { add(c); if rows > 1 { add((rows - 1) * cols + c) } }
        if rows > 2 { for row in 1..<(rows - 1) { add(row * cols); if cols > 1 { add(row * cols + cols - 1) } } }
        if n == 0 { return 0 }
        return UInt32((r + n / 2) / n) << 16 | UInt32((g + n / 2) / n) << 8 | UInt32((b + n / 2) / n)
    }

    @inline(__always) private func put(_ b: UInt8) { out[n] = b; n += 1 }
    @inline(__always) private func put(_ bytes: [UInt8]) { for b in bytes { out[n] = b; n += 1 } }
    @inline(__always) private func put(_ s: StaticString) {
        s.withUTF8Buffer { for b in $0 { out[n] = b; n += 1 } }
    }
    @inline(__always) private func num(_ v: Int) {
        if v < 256 { put(decimal[v]); return }
        put(Array(String(v).utf8))
    }
    @inline(__always) private func rgb(_ c: UInt32) {
        num(Int(c >> 16)); put(59); num(Int((c >> 8) & 255)); put(59); num(Int(c & 255))
    }
    @inline(__always) private func idx(_ c: UInt32) -> Int {
        Int(xterm256[Int(((c >> 19) & 31) << 10 | ((c >> 11) & 31) << 5 | ((c >> 3) & 31))])
    }
    private func pen(fg: UInt32?, bg: UInt32?) {
        put("\u{1b}[")
        if let f = fg {
            if use256 { put("38;5;"); num(idx(f)) } else { put("38;2;"); rgb(f) }
            if bg != nil { put(59) }
        }
        if let b = bg {
            if use256 { put("48;5;"); num(idx(b)) } else { put("48;2;"); rgb(b) }
        }
        put(109) // m
    }

    @inline(__always) private func to8(_ x: Float) -> UInt32 { UInt32(clamp01(x) * 255 + 0.5) }

    /// whether two colours are within the tolerance of each other in every channel
    @inline(__always) private func near(_ a: UInt32, _ b: UInt32) -> Bool {
        if a == b { return true }
        if tol == 0 { return false }
        @inline(__always) func d(_ s: UInt32) -> UInt32 { let x = (a >> s) & 255, y = (b >> s) & 255; return x > y ? x - y : y - x }
        return d(16) <= tol && d(8) <= tol && d(0) <= tol
    }

    /// One frame of `s`, as bytes in `out[0..<n]`. `hud`: the status line, when the scene left it to the renderer.
    func paint(_ s: ReefScene, hud: (row: Int, col: Int, text: [UInt8])?, rowBreaks: Bool = false) {
        n = 0
        let tint = ReefScene.hudTint
        let hudInk = (to8(tint.x) << 16) | (to8(tint.y) << 8) | to8(tint.z)
        if !rowBreaks { put("\u{1b}[?2026h") }  // one update, where the terminal can hold it
        var penF = UInt32.max, penB = UInt32.max
        var curR = -1, curC = -1
        s.cells.withUnsafeBufferPointer { cells in
        s.glow.withUnsafeBufferPointer { glow in
        s.backdrop.withUnsafeBufferPointer { back in
            for r in 0..<rows {
                if rowBreaks {
                    if r > 0 { put("\u{1b}[0m\n") }
                    penF = .max; penB = .max
                    curR = r; curC = 0
                }
                for c in 0..<cols {
                    let i = r * cols + c, j = i * 4
                    let gi = cells[j + 3]
                    var g: UInt8 = gi == 0 ? 32 : gi + 32
                    var f = (UInt32(cells[j]) << 16) | (UInt32(cells[j + 1]) << 8) | UInt32(cells[j + 2])
                    if let h = hud, r == h.row, c >= h.col, c - h.col < h.text.count {
                        g = h.text[c - h.col]
                        f = hudInk
                    }
                    let bg = Compose.background(water: water[i], back: (back[j], back[j + 1], back[j + 2]),
                                                halo: (glow[j], glow[j + 1], glow[j + 2]))
                    let b = (to8(bg.x) << 16) | (to8(bg.y) << 8) | to8(bg.z)
                    if g == 32 { f = 0 }
                    // what is on screen is near enough: leave it (the error stays within the tolerance)
                    if !fresh && !rowBreaks && onG[i] == g && (g == 32 || near(onF[i], f)) && near(onB[i], b) { continue }
                    onG[i] = g; onF[i] = f; onB[i] = b
                    if curR == r && c > curC {
                        put("\u{1b}["); num(c - curC); put(67)  // C: forward along the row
                        curC = c
                    } else if curR != r || curC != c {
                        put("\u{1b}["); num(r + 1); put(59); num(c + 1); put(72)  // H
                        curR = r; curC = c
                    }
                    let wantF = g != 32 && f != penF
                    if b != penB || wantF {
                        pen(fg: wantF ? f : nil, bg: b != penB ? b : nil)
                        if wantF { penF = f }
                        penB = b
                    }
                    put(g)
                    curC += 1
                }
            }
        }}}
        if rowBreaks { put("\u{1b}[0m\n") } else { put("\u{1b}[?2026l") }
        fresh = false
    }
}

func hudOverlay(_ s: ReefScene, density: Float) -> (row: Int, col: Int, text: [UInt8])? {
    guard let line = s.hudLine else { return nil }
    let (row, col) = Layout.hudCell(density: density)
    // a blank cell either side, so the line does not run into whatever swims behind it
    return (min(row, s.rows - 1), max(col - 1, 0), Array((" " + line + " ").utf8))
}

// MARK: - modes

func runDump(_ o: Opts) -> Int32 {
    let cols = o.cols > 0 ? o.cols : 120, rows = o.rows > 0 ? o.rows : 40
    let aspect = o.aspect ?? 2
    let density = Layout.density(cols: cols, rows: rows, cellAspect: aspect)
    let kind = (o.scene ?? "random") == "random" ? SceneKind.reef : sceneKind(o.scene ?? "reef")
    let cast = sceneOptions(kind, o, prefs)
    let s = ReefScene(cols: cols, rows: rows, cellAspect: aspect, seed: o.seed ?? 7, kind: kind, density: density,
                      scattered: false, hidden: cast.hidden)
    s.showHUD = o.hud ?? prefs.hud
    s.drift = o.drift ?? prefs.oledDrift
    var t: Float = 0
    while t < o.at {
        cast.apply(to: s)
        s.advance(1 / 30)
        t += 1 / 30
    }
    let painter = Painter(cols: cols, rows: rows, water: s.water, use256: o.colors256)
    for f in 0..<o.frames {
        if f > 0 {
            for _ in 0..<15 { cast.apply(to: s); s.advance(1 / 30) }
        }
        cast.apply(to: s)
        s.render()
        print("--- \(kind.rawValue) \(cols)x\(rows) t=\(s.time) density=\(density) chars=\(s.charCount) ---")
        if o.ansi {
            painter.paint(s, hud: hudOverlay(s, density: density), rowBreaks: true)
            fflush(stdout)
            writeAll(painter.out, painter.n)
        } else {
            print(s.text(), terminator: "")
        }
    }
    return 0
}

func runBench(_ o: Opts) -> Int32 {
    let sizes: [(Int, Int)] = o.cols > 0 && o.rows > 0 ? [(o.cols, o.rows)] : [(110, 30), (160, 45), (213, 60)]
    let kinds: [SceneKind] = (o.scene ?? "random") == "random" ? SceneKind.shown : [sceneKind(o.scene ?? "reef")]
    let aspect = o.aspect ?? 2.1
    for kind in kinds {
        for (cols, rows) in sizes {
            let density = Layout.density(cols: cols, rows: rows, cellAspect: aspect)
            let cast = sceneOptions(kind, o, prefs)
            let s = ReefScene(cols: cols, rows: rows, cellAspect: aspect, seed: o.seed ?? 7, kind: kind, density: density,
                              scattered: true, hidden: cast.hidden)
            s.showHUD = o.hud ?? prefs.hud
            let painter = Painter(cols: cols, rows: rows, water: s.water, use256: o.colors256, tolerance: o.tolerance)
            for _ in 0..<30 { cast.apply(to: s); s.advance(1 / 30); s.render(); painter.paint(s, hud: nil) }
            var engine = 0.0, paint = 0.0, bytes = 0, frames = 0
            let end = now() + Double(o.bench)
            while now() < end {
                let t0 = now()
                cast.apply(to: s)
                s.advance(1 / 30)
                s.render()
                let t1 = now()
                painter.paint(s, hud: hudOverlay(s, density: density))
                let t2 = now()
                engine += t1 - t0; paint += t2 - t1; bytes += painter.n; frames += 1
            }
            let e = engine / Double(frames) * 1000, p = paint / Double(frames) * 1000
            let name = kind.rawValue + String(repeating: " ", count: max(0, 9 - kind.rawValue.count))
            print(name + String(format: "%dx%d  engine %.1f ms  paint %.1f ms  sent %d KB/frame  (%.0f fps of CPU)",
                                cols, rows, e, p, bytes / frames / 1024, 1000 / (e + p)))
        }
    }
    return 0
}

func runLive(_ o: Opts) -> Int32 {
    guard isatty(1) != 0 else {
        fputs("asciireef: the output is not a terminal (for a frame as text: asciireef --dump)\n", stderr)
        return 1
    }
    signal(SIGWINCH) { _ in gotResize = 1 }
    signal(SIGINT) { _ in gotQuit = 1 }
    signal(SIGTERM) { _ in gotQuit = 1 }
    signal(SIGHUP) { _ in gotQuit = 1 }
    signal(SIGQUIT) { _ in gotQuit = 1 }
    // stopped, it would leave the terminal as it set it up for itself: it is not stopped
    signal(SIGTSTP, SIG_IGN)
    let term = Term()
    term.enter(mouse: o.saver)
    defer { term.leave() }

    let kinds = SceneKind.shown
    var stand = o.creature.flatMap { Stand(key: $0) }
    var kind = stand?.kind ?? sceneKind(o.scene ?? prefs.scene.rawValue)
    var cast = stand?.cast ?? sceneOptions(kind, o, prefs)
    var hud = o.hud ?? prefs.hud
    var scene: ReefScene?
    var painter: Painter?
    var density: Float = 1
    var rebuild = true
    var seed = o.seed
    var last = 0.0
    var shownFps: Float = 0, counted = 0, countFrom = now()
    var due = now()
    var day = DayKeeper()
    var pointer = PointerWatch(quietUntil: now() + 1)
    var edgeAt = 0.0, edgeSent = UInt32.max
    // unlimited: as fast as the terminal takes the frames, which no screen shows faster than 120 a second
    let rate = o.fps ?? prefs.fps
    let frame = 1 / Double(rate == 0 ? 120 : rate)

    func step(_ by: Int) {
        guard stand == nil else { rebuild = true; return }
        kind = kinds[((kinds.firstIndex(of: kind) ?? 0) + by + kinds.count) % kinds.count]
        cast = sceneOptions(kind, o, prefs)
        rebuild = true
    }

    while gotQuit == 0 {
        let keys = term.keys()
        if gotResize != 0 { pointer.resized(at: now()) }   // reports that came with a resize belong to it
        for k in keys {
            // the D-pad: left/right the scene before/after, up/down the same scene laid out anew
            if k.isArrow {
                switch k {
                case .left: step(-1)
                case .right: step(1)
                default: rebuild = true
                }
                if o.saver { noteDpad(o.dpadNote) }
                continue
            }
            // as a screen saver, anything else ends it: a key, a click, the mouse moving, but not the movement a
            // terminal reports by itself as its window appears, changes size or comes out from under another window
            if o.saver {
                if case .mouse(let m) = k, m.motion, !pointer.moved(m, at: now()) { continue }
                gotQuit = 1
                break
            }
            if case .char(let c) = k, var st = stand, ![UInt8(ascii: "q"), UInt8(ascii: "r"), UInt8(ascii: "h")].contains(c),
               st.press(Character(UnicodeScalar(c))) {
                stand = st
                cast = st.cast
                continue
            }
            switch k {
            case .esc, .char(UInt8(ascii: "q")), .char(UInt8(ascii: "Q")), .char(3): gotQuit = 1
            case .char(UInt8(ascii: " ")), .char(UInt8(ascii: "n")): step(1)
            case .char(UInt8(ascii: "r")): rebuild = true
            case .char(UInt8(ascii: "h")): hud.toggle(); painter?.invalidate()
            case .char(UInt8(ascii: "f")): cast.change(Fish.species) { $0.on.toggle() }
            case .char(UInt8(ascii: "c")): cast.change(Crab.species) { $0.on.toggle() }
            case .char(UInt8(ascii: "j")): cast.change(Jellyfish.species) { $0.on.toggle() }
            case .char(UInt8(ascii: "o")):
                cast.change(Crab.species) { $0.choices["outline"] = $0.choices["outline"] == "outlined" ? "strokes" : "outlined" }
            case .char(let c) where c >= UInt8(ascii: "1") && c <= UInt8(ascii: "9"):
                let all = Creatures.all.map({ $0.species }), i = Int(c - UInt8(ascii: "1"))
                if i < all.count {
                    var so = cast.options(for: all[i])
                    so.on.toggle()
                    cast.set(so, for: all[i])
                }
            default: break
            }
        }
        if gotQuit != 0 { break }
        if gotResize != 0 {
            gotResize = 0
            rebuild = true
            pointer.resized(at: now())
        }
        if rebuild || (scene?.time ?? 0) > 6 * 3600 {
            guard let sz = term.size() else { usleep(100_000); continue }
            let aspect = o.aspect ?? (sz.xpix > 0 && sz.ypix > 0
                ? Float(sz.ypix) / Float(sz.rows) / (Float(sz.xpix) / Float(sz.cols)) : 2)
            density = Layout.density(cols: sz.cols, rows: sz.rows, cellAspect: aspect)
            let s = ReefScene(cols: sz.cols, rows: sz.rows, cellAspect: aspect,
                              seed: seed ?? UInt64.random(in: 1...(UInt64.max >> 1)), kind: kind, density: density,
                              scattered: true, hidden: cast.hidden)
            seed = nil  // a given seed is for the first scene; starting over is a new one
            scene = s
            painter = Painter(cols: s.cols, rows: s.rows, water: s.water, use256: o.colors256, tolerance: o.tolerance)
            say("\u{1b}[0m\u{1b}[2J")
            rebuild = false
            last = 0
        }
        guard let s = scene, let p = painter else { break }

        let t = now()
        let dt = last == 0 ? 1.0 / 30.0 : t - last
        last = t
        s.showHUD = hud || stand != nil
        s.drift = stand == nil ? o.drift ?? prefs.oledDrift : 0
        s.fps = shownFps
        s.keepUp(with: 1 / frame)
        if let st = stand { s.hudText = st.help + "  [r] start over  [q] quit" }
        cast.apply(to: s)
        day.keep(s, at: t, holiday: prefs.holiday)
        s.advance(Float(dt))
        s.render()
        p.paint(s, hud: hud || stand != nil ? hudOverlay(s, density: density) : nil)
        writeAll(p.out, p.n)
        if t - edgeAt >= 0.5 {
            edgeAt = t
            let e = p.edge()
            @inline(__always) func d(_ s: UInt32) -> UInt32 {
                let x = (e >> s) & 255, y = (edgeSent >> s) & 255; return x > y ? x - y : y - x
            }
            if edgeSent == .max || d(16) > 2 || d(8) > 2 || d(0) > 2 { term.tint(e); edgeSent = e }
        }

        counted += 1
        if t - countFrom >= 1 {
            shownFps = Float(Double(counted) / (t - countFrom))
            counted = 0
            countFrom = t
        }
        due += frame
        let after = now()
        if due > after {
            usleep(UInt32((due - after) * 1_000_000))
        } else if after - due > 0.25 {
            due = after  // fell behind: do not try to catch up
        }
    }
    return 0
}

let opts = parseOpts()

/// The settings file, read once: what it cannot make out is said on stderr, and the defaults hold for it.
let prefs: Preferences = {
    var p = Preferences()
    if let read = SettingsFile.load(opts.settings) {
        if !opts.checkSettings {
            for p in read.problems { fputs("asciireef: \(opts.settings), \(p)\n", stderr) }
        }
        p = read.values
    }
    opts.extra.apply(to: &p)
    return p
}()

/// What in the settings file cannot be read; with nothing wrong, the file is written out whole, every
/// setting under its comment, so a missing file or one with settings left out gets them all.
func runCheckSettings(_ o: Opts) -> Int32 {
    let read = SettingsFile.load(o.settings)
    let problems = read?.problems ?? []
    for p in problems { print("\(o.settings), \(p)") }
    guard problems.isEmpty else { return 1 }
    do {
        try SettingsFile.save(read?.values ?? Preferences(), to: o.settings)
        print("\(o.settings): fine, written out in full")
        return 0
    } catch {
        fputs("asciireef: cannot write \(o.settings): \(error)\n", stderr)
        return 1
    }
}

if let key = opts.creature, Stand(key: key) == nil {
    fputs("asciireef: no animal is called \(key): \(Creatures.all.map { $0.species.key }.joined(separator: ", "))\n", stderr)
    exit(2)
} else if opts.printOptions {
    for kind in SceneKind.shown { print("[\(kind.rawValue)]\n" + sceneOptions(kind, opts, prefs).listing(in: kind)) }
    exit(0)
} else if opts.checkSettings {
    exit(runCheckSettings(opts))
} else if opts.bench > 0 {
    exit(runBench(opts))
} else if opts.dump {
    exit(runDump(opts))
} else {
    exit(runLive(opts))
}
