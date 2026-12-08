import Foundation

/// The ambient loop while the window is open, so the volume can be set by ear,
/// as the macOS options window does. Built only where libmpv is.
#if canImport(CMpv)
import CMpv

final class Ambient {
    private let player: OpaquePointer

    init?() {
        let here = URL(fileURLWithPath: "/proc/self/exe").resolvingSymlinksInPath().deletingLastPathComponent()
        let file = here.appendingPathComponent("ambient.m4a").path
        guard FileManager.default.isReadableFile(atPath: file), let p = mpv_create() else { return nil }
        player = p
        // the one file next to the program, nothing from the network and no scripts
        for (k, v) in [("config", "no"), ("vid", "no"), ("ytdl", "no"), ("load-scripts", "no"),
                       ("audio-display", "no"), ("loop-file", "inf"), ("pause", "yes")] {
            mpv_set_option_string(p, k, v)
        }
        guard mpv_initialize(p) >= 0 else { mpv_terminate_destroy(p); return nil }
        var args: [UnsafePointer<CChar>?] = [UnsafePointer(strdup("loadfile")), UnsafePointer(strdup(file)), nil]
        _ = args.withUnsafeMutableBufferPointer { mpv_command(p, $0.baseAddress) }
        for a in args { free(UnsafeMutablePointer(mutating: a)) }
    }

    func set(on: Bool, volume: Float) {
        mpv_set_property_string(player, "volume", String(Int((volume * 100).rounded())))
        mpv_set_property_string(player, "pause", on ? "no" : "yes")
    }

    deinit { mpv_terminate_destroy(player) }
}
#else
final class Ambient {
    init?() { return nil }
    func set(on: Bool, volume: Float) {}
}
#endif
