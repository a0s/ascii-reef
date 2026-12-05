import Foundation
import Glibc

struct Failure: Error, CustomStringConvertible {
    var description: String
    init(_ message: String) { description = message }
}

private struct UserSettings: Decodable {
    var mouse_dismiss: Bool?
    var show_hud: Bool?
}

struct Options {
    var scene = "random"
    var seed: UInt64?
    var width = 1280, height = 720
    var fullscreen = false, saver = false, mute = false, hud = true
    var mouseDismiss = false
    var fish: Bool?, crab = true, outlined = false, count = 1
    var charSize: Float = 1, lowest: Float = 0, fishScale: Float = 1, crabScale: Float = 1, spread: Float = 0
    var volume = 60, frames: Int?, snapshot: String?, text = false, fixedStart = false
    var time: Float = 0

    static let help = """
    ascii-reef [--scene reef|aquarium|random] [--fullscreen | --screensaver]
      --screensaver       Fullscreen on every display. Enter, Escape or SIGTERM exits.
      --size WxH          Window size, or image dimensions for --text (1280x720).
      --mute              Silence the ambient loop. --volume 0...100 (60).
      --no-hud            Hide status line. --char-size 0.05...2 scales cells.
      --dismiss-on-mouse  Exit the screensaver on mouse movement or click.
      --fish | --no-fish  Override scene default. --fish-count 1...5
      --no-crab           Hide crab. --outlined uses outlined legs.
      --lowest 0...1      Fish depth. --fish-scale and --crab-scale 0.05...3
      --spread 0...0.5    Vary school sizes.
      --seed N            Repeat random choices. --fixed-start uses original staging.
      --frames N          Exit after presenting N frames.
      --snapshot FILE     Save one GPU-rendered PNG and exit.
      --text              Print one ASCII frame without opening a window.
      --time SECONDS      Advance simulation before capture (0...21600).
    """

    init(_ arguments: [String]) throws {
        let environment = ProcessInfo.processInfo.environment
        let configRoot = environment["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 }
            ?? (NSHomeDirectory() + "/.config")
        let configPath = configRoot + "/ascii-reef/config.json"
        if FileManager.default.fileExists(atPath: configPath) {
            do {
                let settings = try JSONDecoder().decode(UserSettings.self, from: Data(contentsOf: URL(fileURLWithPath: configPath)))
                mouseDismiss = settings.mouse_dismiss ?? false
                hud = settings.show_hud ?? true
            } catch {
                fputs("ascii-reef: ignoring invalid config at \(configPath): \(error)\n", stderr)
            }
        }
        var args = arguments.dropFirst().makeIterator()
        while let arg = args.next() {
            func value() throws -> String {
                guard let s = args.next(), !s.isEmpty else { throw Failure("missing value for \(arg)") }
                return s
            }
            func integer(_ range: ClosedRange<Int>) throws -> Int {
                guard let v = Int(try value()), range.contains(v) else { throw Failure("invalid \(arg), expected \(range)") }
                return v
            }
            func number(_ range: ClosedRange<Float>) throws -> Float {
                guard let v = Float(try value()), range.contains(v) else { throw Failure("invalid \(arg), expected \(range)") }
                return v
            }
            switch arg {
            case "-h", "--help": print(Self.help); exit(0)
            case "--scene":
                scene = try value()
                guard ["random", "reef", "aquarium"].contains(scene) else { throw Failure("unknown scene: \(scene)") }
            case "--seed":
                guard let v = UInt64(try value()) else { throw Failure("invalid seed") }
                seed = v
            case "--size":
                let p = try value().components(separatedBy: "x")
                guard p.count == 2, let w = Int(p[0]), let h = Int(p[1]),
                      (32...16384).contains(w), (32...16384).contains(h) else { throw Failure("invalid --size WxH") }
                width = w; height = h
            case "--screensaver": saver = true
            case "--dismiss-on-mouse": mouseDismiss = true
            case "--fullscreen": fullscreen = true
            case "--mute": mute = true
            case "--volume": volume = try integer(0...100)
            case "--no-hud": hud = false
            case "--char-size": charSize = try number(0.05...2)
            case "--fish": fish = true
            case "--no-fish": fish = false
            case "--no-crab": crab = false
            case "--outlined": outlined = true
            case "--fish-count": count = try integer(1...5)
            case "--lowest": lowest = try number(0...1)
            case "--fish-scale": fishScale = try number(0.05...3)
            case "--crab-scale": crabScale = try number(0.05...3)
            case "--spread": spread = try number(0...0.5)
            case "--frames": frames = try integer(1...Int.max)
            case "--time": time = try number(0...21600)
            case "--fixed-start": fixedStart = true
            case "--snapshot": snapshot = try value()
            case "--text": text = true
            default: throw Failure("unknown option \(arg), see --help")
            }
        }
        if snapshot != nil && (text || saver) { throw Failure("--snapshot needs one graphical view") }
    }
}

struct Layout {
    let width: Int, height: Int, base: Int, cell: Int, cols: Int, rows: Int

    init(_ width: Int, _ height: Int, scale: Float) {
        self.width = width
        self.height = height
        base = max(Int(min(Float(width) / 110, Float(height) / 120).rounded()), 4)
        cell = max(Int((Float(base) * scale).rounded()), 2)
        cols = max((width + cell - 1) / cell, 8)
        rows = max((height + 2 * cell - 1) / (2 * cell), 4)
    }

    func makeScene(_ options: Options, kind: SceneKind, seed: UInt64) -> ReefScene {
        let scene = ReefScene(cols: cols, rows: rows, cellAspect: 2, seed: seed, kind: kind,
                              density: Float(base) / Float(cell), scattered: !options.fixedStart)
        scene.showFish = options.fish ?? (kind == .reef)
        scene.showCrab = options.crab
        scene.showHUD = options.hud
        scene.crab.outlinedLegs = options.outlined
        scene.fishCount = options.count
        scene.lowest = options.lowest
        if options.fishScale != 1 { scene.fishScale = options.fishScale }
        if options.crabScale != 1 { scene.crabScale = options.crabScale }
        if options.spread != 0 { scene.fishSpread = options.spread }
        // Same 30 Hz stepping as Tools/render for repeatable comparisons.
        var elapsed: Float = 0
        while elapsed < options.time {
            scene.advance(1 / 30)
            elapsed += 1 / 30
        }
        return scene
    }
}

func sceneKind(_ option: String, seed: UInt64) -> SceneKind {
    if let kind = SceneKind(rawValue: option) { return kind }
    var dice = RNG(seed)
    return dice.int(2) == 0 ? .reef : .aquarium
}

final class Display {
    let name: String
    let handle: OpaquePointer
    let kind: SceneKind
    let seed: UInt64
    var scene: ReefScene?
    var lastWidth: Int32 = 0, lastHeight: Int32 = 0

    init(_ index: Int32, name: String, options: Options, seed: UInt64) throws {
        self.name = name
        self.seed = seed
        kind = sceneKind(options.scene, seed: seed)
        guard let view = viewer_open(Int32(options.width), Int32(options.height), options.fullscreen, index) else {
            throw Failure("could not open OpenGL ES 3 window for display \(index)")
        }
        handle = view
    }

    deinit { viewer_destroy(handle) }

    func draw(options: Options, dt: Float, fps: Float) throws -> Bool {
        guard viewer_select(handle) else { throw Failure("could not activate display") }
        var w: Int32 = 0, h: Int32 = 0
        viewer_size(&w, &h)
        guard w >= 16 && h >= 16 else { return false }
        if scene == nil || w != lastWidth || h != lastHeight || (scene?.time ?? 0) > 21600 {
            let layout = Layout(Int(w), Int(h), scale: options.charSize)
            guard viewer_layout(w, h, Int32(layout.cols), Int32(layout.rows), Int32(layout.cell), Int32(layout.base)) else {
                throw Failure("could not allocate glyph atlas or scene textures")
            }
            scene = layout.makeScene(options, kind: kind, seed: seed)
            lastWidth = w; lastHeight = h
            fputs("ascii-reef: \(name), \(kind.rawValue), \(w)x\(h), \(layout.cols)x\(layout.rows) cells\n", stderr)
        }
        guard let scene else { return false }
        scene.fps = fps
        if options.snapshot == nil { scene.advance(dt) }
        scene.render()
        let (top, deep) = scene.water, tint = ReefScene.hudTint
        guard viewer_frame(scene.cells, scene.glow, scene.backdrop,
                           [top.x, top.y, top.z, deep.x, deep.y, deep.z],
                           scene.hudLine, [tint.x, tint.y, tint.z], options.snapshot) else {
            throw Failure("could not present frame or write snapshot")
        }
        return true
    }
}

func run(_ options: Options) throws {
    let seed = options.seed ?? UInt64.random(in: 1...UInt64.max >> 1)
    if options.text {
        let layout = Layout(options.width, options.height, scale: options.charSize)
        let scene = layout.makeScene(options, kind: sceneKind(options.scene, seed: seed), seed: seed)
        scene.render()
        print(scene.text(), terminator: "")
        return
    }

    guard viewer_init(options.saver, options.mouseDismiss) else { throw Failure("could not initialize SDL video") }
    defer { viewer_close() }
    var displays: [Display] = []
    defer { displays.removeAll() } // destroy GL contexts before SDL_Quit
    var nextScene: UInt64 = 0
    func syncDisplays() throws {
        let n = options.saver ? viewer_displays() : 1
        guard n >= 0 else { throw Failure("could not enumerate displays") }
        let names = (0..<n).map { viewer_display_name($0).map(String.init(cString:)) ?? "" }
        let counts = Dictionary(grouping: names, by: { $0 }).mapValues(\.count)
        let old = Dictionary(grouping: displays, by: \.name)
        // SDL2 display indexes can change on unplug. Keep unambiguous outputs
        // alive; two monitors with the same reported name must be remapped.
        displays = try names.enumerated().map { index, name in
            if !name.isEmpty, counts[name] == 1, let matching = old[name], matching.count == 1 {
                return matching[0]
            }
            let displaySeed = seed &+ (nextScene &* 0x9e37_79b9_7f4a_7c15)
            nextScene &+= 1
            return try Display(Int32(index), name: name, options: options, seed: displaySeed)
        }
    }
    try syncDisplays()
    if !options.mute && options.snapshot == nil {
        let binary = URL(fileURLWithPath: "/proc/self/exe").resolvingSymlinksInPath()
        let path = binary.deletingLastPathComponent().appendingPathComponent("ambient.m4a").path
        if FileManager.default.isReadableFile(atPath: path) { viewer_music(path, Int32(options.volume)) }
        else { fputs("ascii-reef: missing ambient.m4a next to the executable\n", stderr) }
    }

    func now() -> Double { ProcessInfo.processInfo.systemUptime }
    var last = now() - 1 / 30, sampleStart = now(), fps: Float = 0
    var total = 0, sampled = 0
    while true {
        let event = viewer_events()
        if event == REEF_QUIT { break }
        if event == REEF_DISPLAYS_CHANGED && options.saver { try syncDisplays() }
        let start = now()
        var shown = false
        for view in displays {
            if try view.draw(options: options, dt: Float(start - last), fps: fps) { shown = true }
        }
        last = start
        if shown {
            total += 1; sampled += 1
            if options.snapshot != nil || total == options.frames { break }
        }
        if start - sampleStart >= 0.5 {
            fps = Float(Double(sampled) / (start - sampleStart))
            sampleStart = start; sampled = 0
        }
        let remaining = start + 1 / 30 - now()
        if remaining > 0 { Thread.sleep(forTimeInterval: remaining) }
    }
}

@_cdecl("reef_main")
public func reefMain(_ argc: Int32, _ argv: UnsafePointer<UnsafePointer<CChar>?>) -> Int32 {
    let arguments = UnsafeBufferPointer(start: argv, count: Int(argc)).compactMap { $0.map(String.init(cString:)) }
    do {
        try run(Options(arguments))
        return 0
    } catch {
        fputs("ascii-reef: \(error)\n", stderr)
        return 1
    }
}
