// What must not change while the options windows, the flags and the site are made from the species: the settings
// file, the keys of the macOS property list and the keys the site finds options by, as they were before.
import Foundation

/// The settings file of the defaults and of a full set, the property list's keys and the site's option keys.
func goldenTexts() -> [(name: String, text: String)] {
    var full = Preferences()
    full.scene = .aquarium
    full.music = false
    full.volume = 0.3
    full.hud = true
    full.charSize = 0.8
    full.fps = 60
    full.idleMinutes = 5
    for kind in SceneKind.shown {
        if let o = optionSets(of: kind).first(where: { $0.name == "full" })?.options { full.set(o, for: kind) }
    }
    let plist = Preferences.fields.map(\.key) + SceneKind.shown.flatMap { kind in SceneOptions.fields.map { kind.plistKey($0.key) } }
    return [("settings-default.toml", SettingsFile.render(Preferences())),
            ("settings-full.toml", SettingsFile.render(full)),
            ("plist-keys.txt", plist.joined(separator: "\n") + "\n"),
            ("site-keys.txt", SceneOptions.fields.map(\.key).joined(separator: " ") + "\n")]
}

/// `build/check golden DIR` writes them; the check reads them from `Check/golden`.
func writeGolden(_ dir: String) {
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, text) in goldenTexts() { FileManager.default.createFile(atPath: dir + "/" + name, contents: Data(text.utf8)) }
}

/// Each is as its golden copy has it, to the character.
func checkGolden() {
    for (name, text) in goldenTexts() {
        let path = "Check/golden/" + name
        guard let data = FileManager.default.contents(atPath: path) else {
            expect(false, "no golden copy at \(path)")
            continue
        }
        let want = String(decoding: data, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false)
        let got = text.split(separator: "\n", omittingEmptySubsequences: false)
        let at = zip(want, got).enumerated().first { $0.element.0 != $0.element.1 }?.offset
            ?? (want.count == got.count ? nil : min(want.count, got.count))
        expect(at == nil, "\(name) is not its golden copy from line \((at ?? 0) + 1): \(at.map { $0 < got.count ? String(got[$0]) : "(ends)" } ?? "")")
    }
}
