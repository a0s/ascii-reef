import Foundation

/// What starts the screen saver when nothing is touched, and so what the window says about it.
enum IdleHost: Equatable {
    /// the ascii-reef-idle service, which reads "Start after"
    case gnome
    /// Omarchy's idle service with the reef in place of its own saver; times in seconds from the last touch
    case omarchy(screensaver: Int, lock: Int, config: String)
    /// nothing of ours starts it, and there is no settings window to point at
    case other

    static func detect(env: [String: String] = ProcessInfo.processInfo.environment,
                       contents: (String) -> Data? = { FileManager.default.contents(atPath: $0) },
                       exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> IdleHost {
        func value(_ key: String) -> String? { env[key].flatMap { $0.isEmpty ? nil : $0 } }
        if (value("XDG_CURRENT_DESKTOP") ?? "").lowercased().split(separator: ":").contains("gnome") { return .gnome }

        let omarchy = value("OMARCHY_PATH") ?? "/usr/share/omarchy"
        let config = (value("XDG_CONFIG_HOME") ?? (value("HOME") ?? NSHomeDirectory()) + "/.config") + "/omarchy/shell.json"
        guard exists(omarchy), let mine = json(contents(config)),
              (mine["plugins"] as? [[String: Any]] ?? []).contains(where: { $0["id"] as? String == "ascii-reef.idle" })
        else { return .other }
        var times = (screensaver: 150, lock: 300)
        for idle in [json(contents(omarchy + "/config/omarchy/shell.json"))?["idle"], mine["idle"]] {
            guard let idle = idle as? [String: Any] else { continue }
            if let s = (idle["screensaver"] as? NSNumber)?.intValue { times.screensaver = s }
            if let l = (idle["lock"] as? NSNumber)?.intValue { times.lock = l }
        }
        return .omarchy(screensaver: times.screensaver, lock: times.lock, config: config)
    }

    private static func json(_ data: Data?) -> [String: Any]? {
        data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }

    /// one line for `--idle-host`, which the tests read
    var description: String {
        switch self {
        case .gnome: return "gnome"
        case let .omarchy(s, l, config): return "omarchy screensaver=\(s) lock=\(l) config=\(config)"
        case .other: return "other"
        }
    }
}
