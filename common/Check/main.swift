// `make check` on every platform: that the scenes, their options and the settings
// file agree with one another, and that every scene draws.
import Foundation

var failures = 0
func expect(_ ok: Bool, _ what: @autoclosure () -> String) {
    if !ok { failures += 1; print("FAIL: \(what())") }
}

// one list of scenes, and everything else agrees with it
let shown = SceneKind.shown.map(\.rawValue)
expect(SceneChoice.allCases.map(\.rawValue) == shown + ["random"],
       "SceneChoice has \(SceneChoice.allCases.map(\.rawValue)); it should be the scenes \(shown) and random")
for thing in Scenery.allCases {
    expect(SceneKind.shown.contains(thing.scene), "\(thing) belongs to \(thing.scene), which is not a scene that is shown")
}
for kind in SceneKind.shown {
    expect(!kind.title.isEmpty && !kind.tab.isEmpty, "\(kind) has no title")
}
expect(Set(SceneKind.shown.map(\.plistPrefix)).count == SceneKind.shown.count, "two scenes share a property list prefix")

// every option has its own name, a sentence and a range
for keys in [SceneOptions.fields.map(\.key), Preferences.fields.map(\.key)] {
    expect(Set(keys).count == keys.count, "an option's key is used twice: \(keys)")
}
for f in SceneOptions.fields { expect(f.doc.count > 5, "\(f.key) says nothing about itself") }
for f in Preferences.fields { expect(f.doc.count > 5, "\(f.key) says nothing about itself") }

// the settings file: the defaults read back without a problem, and so does every value changed
let blank = SettingsFile.parse(SettingsFile.render(Preferences()))
expect(blank.problems.isEmpty && blank.values == Preferences(), "the default settings file does not read back: \(blank.problems)")
var changed = Preferences()
changed.scene = SceneChoice.allCases[1]
changed.volume = 0.35
changed.fps = Preferences.rates.last ?? 30
for (i, kind) in SceneKind.shown.enumerated() {
    var o = changed.options(for: kind)
    o.fish.toggle()
    o.fishCount = 2 + i
    o.tentacles = 0.5 + Float(i) / 4
    // the ends of a range read back too
    o.fishSize = -0.95
    o.crabSize = 2
    o.hidden = Set(Scenery.allCases.filter { $0.scene == kind }.prefix(1))
    changed.set(o, for: kind)
}
let back = SettingsFile.parse(SettingsFile.render(changed))
expect(back.problems.isEmpty && back.values == changed, "changed settings do not read back: \(back.problems)")
let text = SettingsFile.render(Preferences())
for kind in SceneKind.shown { expect(text.contains("[\(kind.rawValue)]"), "the settings file has no [\(kind.rawValue)]") }

// every scene draws, with its own defaults, at a few sizes of character
for kind in SceneKind.shown {
    for charSize in [0.5, 1.0] {
        guard let layout = Layout(width: 1280, height: 800, charSize: charSize) else {
            expect(false, "no layout for 1280x800"); continue
        }
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density, scattered: true)
        kind.defaults.apply(to: scene)
        for _ in 0..<60 { scene.advance(1 / 30) }
        scene.render()
        expect(scene.charCount > layout.cols * layout.rows / 50,
               "\(kind) at character size \(charSize) drew only \(scene.charCount) characters")
    }
}

if failures > 0 {
    print("\(failures) failed")
    exit(1)
}
print("common: \(SceneKind.shown.count) scenes, \(SceneOptions.fields.count) options each and \(Preferences.fields.count) "
      + "for all of them agree, the settings file reads back, every scene draws")
