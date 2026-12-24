import AppKit
import ScreenSaver

/// What the user can change in "Options…".
///
/// Kept in a small property list of our own, not in ScreenSaverDefaults. The
/// saver runs inside the sandboxed legacyScreenSaver, and on macOS 26 the
/// preferences it gets there come up empty whatever was written to them, so
/// "Play ambient music" was never seen as off. A file in Application Support
/// is something both the options window and the saver itself can read back.
enum Settings {
    static let module = "com.a0s.AsciiReef"

    private typealias Values = Preferences

    /// Whatever `source` has a value for replaces what is in `values`.
    private static func take(_ values: inout Values, _ source: (String) -> Any?) {
        // one choice of legs used to hold for both scenes
        if let v = Stored(source("outline")), case .flag(let b) = v {
            var tank = values.options(for: .aquarium)
            tank.change(Crab.species) { $0.choices["outline"] = b ? "outlined" : "strokes" }
            values.set(tank, for: .aquarium)
        }
        values.take { scene, key in source(scene.map { $0.plistKey(key) } ?? key) }
    }

    private static func saved(_ values: Values) -> [String: Any] {
        var all: [String: Any] = [:]
        for f in Preferences.fields { all[f.key] = f.get(values).any }
        for kind in SceneKind.shown {
            for (key, value) in values.options(for: kind).saved(in: kind) { all[kind.plistKey(key)] = value }
        }
        return all
    }

    /// `~/Library/Application Support/com.a0s.AsciiReef/settings.plist`.
    /// Inside the sandbox "~" is the host's container,
    /// `~/Library/Containers/com.apple.ScreenSaver.Engine.legacyScreenSaver/Data`,
    /// the one place the saver is allowed to write to.
    static let file: URL = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return support.appendingPathComponent(module).appendingPathComponent("settings.plist")
    }()

    /// Tells one version of the file from the next without opening it. An
    /// atomic write puts a new file in place of the old one, hence the inode.
    private struct Stamp: Equatable {
        var inode: UInt64
        var seconds: Int
        var nanoseconds: Int
        var size: Int64
    }

    private static func stamp() -> Stamp? {
        var s = stat()
        guard stat(file.path, &s) == 0 else { return nil }
        return Stamp(inode: UInt64(s.st_ino), seconds: s.st_mtimespec.tv_sec,
                     nanoseconds: s.st_mtimespec.tv_nsec, size: Int64(s.st_size))
    }

    /// What was read last, and the state of the file at that moment.
    private static var cached: (stamp: Stamp?, values: Values)?

    /// What 1.0.2 and earlier saved, for as long as there is no file yet.
    /// Where the system preferences do work, an upgrade should not turn the
    /// music back on.
    private static let legacy: Values = {
        var values = Values()
        if let old = ScreenSaverDefaults(forModuleWithName: module) {
            take(&values) { old.object(forKey: $0) }
        }
        return values
    }()

    /// The options window and the saver can be different processes, and the
    /// host process is kept between runs, so the file is looked at every
    /// time. That is one `stat`: the view asks on every frame while it is
    /// deciding about the music, and the file is read again only after it
    /// has changed.
    private static func current() -> Values {
        let now = stamp()
        if let c = cached, c.stamp == now { return c.values }
        var values = Values()
        if now == nil {
            values = legacy
        } else if let data = try? Data(contentsOf: file),
                  let saved = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any] {
            take(&values) { saved[$0] }
        }
        cached = (now, values)
        return values
    }

    private static func save(_ values: Values) {
        // the sliders report every step of a drag
        guard values != current() else { return }
        let plist = saved(values)
        if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
            try? FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        // If the write failed, the choice still holds while this process lives.
        cached = (stamp(), values)
    }

    static var music: Bool {
        get { current().music }
        set { var v = current(); v.music = newValue; save(v) }
    }

    static var volume: Float {
        get { min(max(current().volume, 0), 1) }
        set { var v = current(); v.volume = newValue; save(v) }
    }

    static var holiday: Holiday {
        get { current().holiday }
        set { var v = current(); v.holiday = newValue; save(v) }
    }

    static var isFestiveNow: Bool { Clock.now(holiday: holiday).festive }

    static var hud: Bool {
        get { current().hud }
        set { var v = current(); v.hud = newValue; save(v) }
    }

    static var scene: SceneChoice {
        get { current().scene }
        set { var v = current(); v.scene = newValue; save(v) }
    }

    static let charSizes = Preferences.charSizes

    static var charSize: Float {
        get { min(max(current().charSize, charSizes.lowerBound), charSizes.upperBound) }
        set { var v = current(); v.charSize = newValue; save(v) }
    }

    static let rates = Preferences.rates

    static var fps: Int {
        get { rates.contains(current().fps) ? current().fps : 30 }
        set { var v = current(); v.fps = newValue; save(v) }
    }

    static var oledDrift: Float {
        get { Preferences.drift.snap(current().oledDrift) }
        set { var v = current(); v.oledDrift = Preferences.drift.snap(newValue); save(v) }
    }

    static func options(for kind: SceneKind) -> SceneOptions { current().options(for: kind) }

    static func set(_ options: SceneOptions, for kind: SceneKind) {
        var v = current()
        v.set(options, for: kind)
        save(v)
    }
}
