import Foundation
import Glibc

struct Failure: Error, CustomStringConvertible {
    var description: String
    init(_ message: String) { description = message }
}

/// What the command line says. Whatever it leaves out comes from the settings
/// file, the one the settings window and the terminal version read.
struct Options {
    var settings = SettingsFile.defaultPath()
    var scene: SceneChoice?
    var seed: UInt64?
    var width = 1280, height = 720
    var fullscreen = false, saver = false, mute: Bool?, hud: Bool?
    var mouseDismiss = false
    /// a desktop screen saver: any key, a click or the mouse moving ends it
    var anyKey = false
    var fish: Bool?, crab: Bool?, outlined = false, count: Int?
    var charSize: Float?, drift: Float?, lowest: Float?, fishScale: Float?, crabScale: Float?, spread: Float?
    var volume: Int?, frames: Int?, snapshot: String?, text = false, fixedStart = false, printOptions = false
    /// `--set` and `--<animal> N`, over the settings file
    var extra = SceneFlags()
    var time: Float = 0

    static let help = """
    ascii-reef [--scene \(SceneChoice.allCases.map(\.rawValue).joined(separator: "|"))] [--fullscreen | --screensaver]
      --settings FILE     Read the options from FILE instead of \(SettingsFile.defaultPath()).
      --screensaver       Fullscreen on every display. Enter, Escape or SIGTERM exits.
      --size WxH          Window size, or image dimensions for --text (1280x720).
      --mute              Silence the ambient loop. --volume 0...100.
      --no-hud            Hide status line. --char-size 0.05...2 scales cells.
      --drift N           OLED drift: the eye flies slowly about N characters either way (0 off, 0.5...10).
      --dismiss-on-mouse  Exit the screensaver on mouse movement or click.
      --wake-on-input     Exit it on any key as well as the mouse (how ascii-reef-idle starts it).
      --fish | --no-fish  Override the scene's setting. --fish-count 1...9
      --no-crab           Hide crab. --outlined uses outlined legs.
      --lowest 0...1      Fish depth. --fish-scale and --crab-scale 0.05...3
      --spread 0...0.5    Vary school sizes.
      --seed N            Repeat random choices. --fixed-start uses original staging.
      --frames N          Exit after presenting N frames.
      --snapshot FILE     Save one GPU-rendered PNG and exit.
      --text              Print one ASCII frame without opening a window.
      --time SECONDS      Advance simulation before capture (0...21600).
      --print-options     Print each scene's options as the settings and these flags make them, and exit.
      \(SceneFlags.help.replacingOccurrences(of: "\n", with: "\n  "))
    """

    init(_ arguments: [String]) throws {
        var args = Array(arguments.dropFirst())
        while !args.isEmpty {
            let arg = args.removeFirst()
            func value() throws -> String {
                guard !args.isEmpty, !args[0].isEmpty else { throw Failure("missing value for \(arg)") }
                return args.removeFirst()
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
            case "--settings": settings = try value()
            case "--scene":
                let name = try value()
                guard let choice = SceneChoice(rawValue: name == "kelp" ? "forest" : name) else { throw Failure("unknown scene: \(name)") }
                scene = choice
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
            case "--wake-on-input": mouseDismiss = true; anyKey = true
            case "--fullscreen": fullscreen = true
            case "--mute": mute = true
            case "--volume": volume = try integer(0...100)
            case "--no-hud": hud = false
            case "--char-size": charSize = try number(Preferences.charSizes)
            case "--drift":
                guard let v = Float(try value()), !v.isNaN else { throw Failure("invalid \(arg), expected 0...10") }
                drift = Preferences.drift.snap(min(max(v, -1), 11))
            case "--fish": fish = true
            case "--no-fish": fish = false
            case "--no-crab": crab = false
            case "--outlined": outlined = true
            case "--fish-count": count = try integer(1...Fish.species.most)
            case "--lowest": lowest = try number(0...1)
            case "--fish-scale": fishScale = try number(0.05...3)
            case "--crab-scale": crabScale = try number(0.05...3)
            case "--spread": spread = try number(0...0.5)
            case "--frames": frames = try integer(1...Int.max)
            case "--time": time = try number(0...21600)
            case "--fixed-start": fixedStart = true
            case "--snapshot": snapshot = try value()
            case "--text": text = true
            case "--print-options": printOptions = true
            default:
                if try !extra.take(arg, &args) { throw Failure("unknown option \(arg), see --help") }
            }
        }
        if snapshot != nil && (text || saver) { throw Failure("--snapshot needs one graphical view") }
    }

    /// A scene's options from the settings, with what the command line says over them.
    func scene(_ kind: SceneKind, _ prefs: Preferences) -> SceneOptions {
        var o = prefs.options(for: kind)
        o.change(Fish.species) {
            if let v = fish { $0.on = v }
            if let v = count { $0.count = v }
            if let v = lowest { $0.amounts["lowest"] = v }
            if let v = fishScale { $0.size = v - 1 }
            if let v = spread { $0.spread = v }
        }
        o.change(Crab.species) {
            if let v = crab { $0.on = v }
            if outlined { $0.choices["outline"] = "outlined" }
            if let v = crabScale { $0.size = v - 1 }
        }
        return o
    }
}

func makeScene(_ layout: Layout, _ options: Options, _ prefs: Preferences, kind: SceneKind, seed: UInt64) -> ReefScene {
    let o = options.scene(kind, prefs)
    let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: seed, kind: kind,
                          density: layout.density, scattered: !options.fixedStart, hidden: o.hidden)
    o.apply(to: scene)
    scene.showHUD = options.hud ?? prefs.hud
    scene.drift = options.drift ?? prefs.oledDrift
    // Same 30 Hz stepping as macOS's reef-render for repeatable comparisons.
    var elapsed: Float = 0
    while elapsed < options.time {
        scene.advance(1 / 30)
        elapsed += 1 / 30
    }
    return scene
}

func sceneKind(_ choice: SceneChoice, seed: UInt64) -> SceneKind {
    if let kind = choice.kind { return kind }
    var dice = RNG(seed)
    return SceneKind.shown[dice.int(SceneKind.shown.count)]
}

final class Display {
    let name: String
    let handle: OpaquePointer
    let kind: SceneKind
    let seed: UInt64
    var scene: ReefScene?
    var lastWidth: Int32 = 0, lastHeight: Int32 = 0
    private var day = DayKeeper()

    init(_ index: Int32, name: String, options: Options, choice: SceneChoice, seed: UInt64) throws {
        self.name = name
        self.seed = seed
        kind = sceneKind(choice, seed: seed)
        guard let view = viewer_open(Int32(options.width), Int32(options.height), options.fullscreen, index) else {
            throw Failure("could not open OpenGL ES 3 window for display \(index)")
        }
        handle = view
    }

    deinit { viewer_destroy(handle) }

    /// frames a second its display shows, 60 when it does not say
    var refresh: Double {
        let hz = viewer_refresh(handle)
        return hz > 0 ? Double(hz) : 60
    }

    func draw(options: Options, prefs: Preferences, dt: Float, fps: Float, hz: Double) throws -> Bool {
        guard viewer_select(handle) else { throw Failure("could not activate display") }
        var w: Int32 = 0, h: Int32 = 0
        viewer_size(&w, &h)
        guard w >= 16 && h >= 16 else { return false }
        if scene == nil || w != lastWidth || h != lastHeight || (scene?.time ?? 0) > 21600 {
            guard let layout = Layout(width: Int(w), height: Int(h), charSize: Double(options.charSize ?? prefs.charSize)),
                  viewer_layout(w, h, Int32(layout.cols), Int32(layout.rows), Int32(layout.cellW), Int32(layout.base),
                                Int32(layout.originX), Int32(layout.originY), Int32(layout.hudX), Int32(layout.hudY),
                                Compose.glow) else {
                throw Failure("could not allocate glyph atlas or scene textures")
            }
            scene = makeScene(layout, options, prefs, kind: kind, seed: seed)
            lastWidth = w; lastHeight = h
            fputs("ascii-reef: \(name), \(kind.rawValue), \(w)x\(h), \(layout.cols)x\(layout.rows) cells\n", stderr)
        }
        guard let scene else { return false }
        scene.fps = fps
        scene.keepUp(with: hz)
        if options.snapshot == nil {
            day.keep(scene, at: Double(DispatchTime.now().uptimeNanoseconds) / 1e9, holiday: prefs.holiday)
            scene.advance(dt)
        }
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
    var prefs = Preferences()
    if let read = SettingsFile.load(options.settings) {
        prefs = read.values
        for p in read.problems { fputs("ascii-reef: \(options.settings), \(p)\n", stderr) }
    }
    options.extra.apply(to: &prefs)
    if options.printOptions {
        for kind in SceneKind.shown { print("[\(kind.rawValue)]\n" + options.scene(kind, prefs).listing(in: kind)) }
        return
    }
    let choice = options.scene ?? prefs.scene
    let seed = options.seed ?? UInt64.random(in: 1...UInt64.max >> 1)
    if options.text {
        guard let layout = Layout(width: options.width, height: options.height, charSize: Double(options.charSize ?? prefs.charSize))
        else { throw Failure("invalid --size") }
        let scene = makeScene(layout, options, prefs, kind: sceneKind(choice, seed: seed), seed: seed)
        scene.render()
        print(scene.text(), terminator: "")
        return
    }

    guard viewer_init(options.saver, options.mouseDismiss, options.anyKey) else { throw Failure("could not initialize SDL video") }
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
            return try Display(Int32(index), name: name, options: options, choice: choice, seed: displaySeed)
        }
    }
    try syncDisplays()
    if !(options.mute ?? !prefs.music) && options.snapshot == nil {
        let binary = URL(fileURLWithPath: "/proc/self/exe").resolvingSymlinksInPath()
        let path = binary.deletingLastPathComponent().appendingPathComponent("ambient.m4a").path
        let volume = options.volume ?? Int((prefs.volume * 100).rounded())
        if FileManager.default.isReadableFile(atPath: path) { viewer_music(path, Int32(volume)) }
        else { fputs("ascii-reef: missing ambient.m4a next to the executable\n", stderr) }
    }

    // unlimited: as fast as the fastest display shows
    func rate() -> Double { prefs.fps == 0 ? displays.map(\.refresh).max() ?? 60 : Double(prefs.fps) }
    var hz = rate()
    var frame = 1 / hz
    func now() -> Double { ProcessInfo.processInfo.systemUptime }
    var last = now() - frame, sampleStart = now(), fps: Float = 0
    var total = 0, sampled = 0
    while true {
        let event = viewer_events()
        if event == REEF_QUIT { break }
        if event == REEF_DISPLAYS_CHANGED && options.saver {
            try syncDisplays()
            hz = rate()
            frame = 1 / hz
        }
        let start = now()
        var shown = false
        for view in displays {
            if try view.draw(options: options, prefs: prefs, dt: Float(start - last), fps: fps, hz: hz) { shown = true }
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
        let remaining = start + frame - now()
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
