import CGtk
import Foundation

/// A slider with its value beside it. A spread sits under the knob it belongs to, indented behind an arrow.
final class Knob {
    let row: Widget
    private let scale: Widget
    private let shown: Widget
    private let format: (Float) -> String
    private let step: Double
    var onChange: (() -> Void)?

    init(_ title: String, _ range: ClosedRange<Double>, step: Double, under: Bool = false, format: @escaping (Float) -> String) {
        self.format = format
        self.step = step
        scale = gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, range.lowerBound, range.upperBound, step)!
        gtk_scale_set_draw_value(cast(scale), 0)
        gtk_widget_set_hexpand(scale, 1)
        shown = label("", small: true)
        gtk_label_set_xalign(cast(shown), 1)
        gtk_widget_set_size_request(shown, 54, -1)
        let lead = under ? label("   ↳ " + title, small: true, dim: true) : label(title)
        gtk_widget_set_size_request(lead, 96, -1)
        row = box(false, spacing: 8, [lead, scale, shown])
        on(scale, "value-changed") { [unowned self] in
            gtk_label_set_text(cast(self.shown), self.format(self.value))
            self.onChange?()
        }
    }

    var value: Float {
        get { Float((gtk_range_get_value(cast(scale)) / step).rounded() * step) }
        set {
            gtk_range_set_value(cast(scale), Double(newValue))
            gtk_label_set_text(cast(shown), format(newValue))
        }
    }

    var isEnabled: Bool {
        get { gtk_widget_get_sensitive(row) != 0 }
        set { enable(row, newValue) }
    }
}

/// The options in a column, as on a Mac: what holds for the saver as a whole,
/// then what the scene on show has of its own. Every change is kept at once.
final class Controls {
    private(set) var view: Widget!
    private let preview: Preview
    private var prefs: Preferences
    private let save: (Preferences) -> Void
    /// while the controls are being set from the settings, their signals change nothing
    private var loading = false
    var onDone: (() -> Void)?

    private let musicBox = check("Play ambient music")
    private let volume = Knob("Volume", 0...1, step: 0.01) { String(format: "%.0f%%", $0 * 100) }
    private let hudBox = check("Show the status line")
    private let charSize = Knob("Character size", Double(Preferences.charSizes.lowerBound)...Double(Preferences.charSizes.upperBound),
                                step: 0.05) { String(format: "%.0f%%", $0 * 100) }
    private let rateMenu = dropDown(Preferences.rates.map { "\($0) fps" })
    private let sceneMenu = dropDown(SceneChoice.allCases.map(\.title))
    /// how long nothing is touched before the idle service starts it
    private static let waits = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 0]
    private let waitMenu = dropDown(Controls.waits.map { $0 == 0 ? "Never" : "\($0) min" })
    /// what starts the saver when nothing is touched: "Start after" is shown only where it is ours
    private let idleHost = IdleHost.detect()
    /// GNOME's own screen blank, in seconds (0: never), where GNOME is
    private let gnomeBlank = Controls.gnomeIdleDelay()
    private let blankNote = label("", small: true, dim: true)
    /// the window's own music: on or off, and how loud
    var music: ((Bool, Float) -> Void)?
    private let tabs: [Widget] = SceneKind.shown.map { gtk_toggle_button_new_with_label($0.tab)! }
    private let fishBox = check("Fish")
    private let countMenu = dropDown((1...5).map(String.init))
    private static func spreadKnob(_ format: String = "±%.1f%%", times: Float = 100) -> Knob {
        Knob("Spread", 0...0.5, step: 0.001, under: true) { String(format: format, $0 * times) }
    }
    private let lowest = Knob("Fish's lowest", 0...1, step: 0.01) { String(format: "%.2f", $0) }
    private let lowestSpread = Controls.spreadKnob("±%.2f", times: 1)
    private let fishSize = Knob("Fish size", -0.95...2, step: 0.001) { String(format: "%+.1f%%", $0 * 100) }
    private let fishSpread = Controls.spreadKnob()
    private let crabBox = check("Crab")
    private let crabMenu = dropDown((1...5).map(String.init))
    private let legsMenu = dropDown(["Outlined", "Strokes"])
    private let crabSize = Knob("Crab size", -0.95...2, step: 0.001) { String(format: "%+.1f%%", $0 * 100) }
    private let crabSpread = Controls.spreadKnob()
    private let jellyBox = check("Jellyfish")
    private let jellyMenu = dropDown((1...5).map(String.init))
    private let jellySize = Knob("Jellyfish size", -0.95...2, step: 0.001) { String(format: "%+.1f%%", $0 * 100) }
    private let jellySpread = Controls.spreadKnob()
    private let tentacles = Knob("Tentacles", -0.9...3, step: 0.01) { String(format: "%+.0f%%", $0 * 100) }
    private let tentaclesSpread = Controls.spreadKnob()
    private let arms = Knob("Mouth arms", -0.9...2, step: 0.01) { String(format: "%+.0f%%", $0 * 100) }
    private let armsSpread = Controls.spreadKnob()
    private let weight = Knob("Weight", -0.8...1, step: 0.05) { String(format: "%+.0f%%", $0 * 100) }
    private let weightSpread = Controls.spreadKnob()
    private let scenery: [(Scenery, Widget)] = Scenery.allCases.map { ($0, check($0.title)) }
    private var crabRows: [Widget] = []

    private var kind: SceneKind {
        SceneKind.shown[tabs.firstIndex { gtk_toggle_button_get_active(cast($0)) != 0 } ?? 0]
    }

    init(preview: Preview, prefs: Preferences, problems: [String], save: @escaping (Preferences) -> Void) {
        self.preview = preview
        self.prefs = prefs
        self.save = save

        tip(rateMenu, "How many times a second the picture is drawn. At 60 everything moves more smoothly, for twice the work.")
        tip(sceneMenu, "What the screen saver shows: the reef with the anemone, the aquarium, "
            + "the kelp forest with its jellyfish, or one of the three picked each time it starts.")
        tip(waitMenu, "How long nothing is touched before the screen saver starts (the ascii-reef-idle service, make install-gnome). "
            + "Never: it does not start by itself.")
        tip(legsMenu, "How the crab's legs are drawn: with an outline and a filling, like its claws, or as strokes that run along them.")
        tip(charSize.row, "The size of the characters. Smaller characters draw the scene on a finer grid, "
            + "with more columns and rows, and take more work; larger ones a coarser grid.")
        tip(lowest.row, "How far down the fish swims, as a share of its highest level: 0.00 lets it go all the way down, 1.00 keeps it at the top.")
        tip(tentacles.row, "How long the tentacles round the edge of a jellyfish's bell are, next to a moon jellyfish's own short ones.")
        tip(arms.row, "How large the four frilled arms that hang from the middle of a jellyfish are.")
        tip(weight.row, "How much heavier than the water a jellyfish is. A lighter one hangs in the water between beats "
            + "and swims gently; a heavier one sinks sooner and has to beat harder and more often.")
        for k in [lowestSpread, fishSpread, crabSpread, jellySpread, tentaclesSpread, armsSpread, weightSpread] {
            tip(k.row, "With more than one: how far they are from one another in this, either way. "
                + "The first stays as set above; no two things are spread the same way round.")
        }
        for (_, c) in scenery { tip(c, "Shown in the scene, or left out of it. The scene starts over when this changes.") }

        func row(_ title: String, _ control: Widget) -> Widget {
            let l = label(title)
            gtk_widget_set_size_request(l, 96, -1)
            gtk_widget_set_hexpand(control, 1)
            return box(false, spacing: 8, [l, control])
        }
        func head(_ check: Widget, _ menu: Widget) -> Widget {
            box(false, spacing: 8, [check, spacer(), label("How many"), menu])
        }
        let heading = label("ASCII Reef")
        gtk_widget_add_css_class(heading, "title-2")

        let tabRow = box(false, spacing: 0, tabs)
        gtk_widget_add_css_class(tabRow, "linked")
        for t in tabs.dropFirst() { gtk_toggle_button_set_group(cast(t), cast(tabs[0])) }
        gtk_toggle_button_set_active(cast(tabs[0]), 1)
        for t in tabs { gtk_widget_set_hexpand(t, 1) }

        let legsRow = row("Crab's legs", legsMenu)
        let crabHead = head(crabBox, crabMenu)
        crabRows = [crabHead, legsRow, crabSize.row, crabSpread.row]
        let inner = box(true, spacing: 7, [
            head(fishBox, countMenu), lowest.row, lowestSpread.row, fishSize.row, fishSpread.row, separator(),
            head(jellyBox, jellyMenu), jellySize.row, jellySpread.row, tentacles.row, tentaclesSpread.row,
            arms.row, armsSpread.row, weight.row, weightSpread.row, separator(),
            crabHead, legsRow, crabSize.row, crabSpread.row, separator(),
            box(false, spacing: 0, [button("Sizes to 0%") { [unowned self] in self.resetSizes() }, spacer()]), separator(),
            label("Scenery", dim: true),
        ] + scenery.map(\.1))
        gtk_widget_set_margin_start(inner, 10)
        gtk_widget_set_margin_end(inner, 14)
        gtk_widget_set_margin_top(inner, 10)
        gtk_widget_set_margin_bottom(inner, 10)
        let scroll = gtk_scrolled_window_new()!
        gtk_scrolled_window_set_policy(cast(scroll), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC)
        gtk_scrolled_window_set_child(cast(scroll), inner)
        gtk_widget_set_vexpand(scroll, 1)
        let card = gtk_frame_new(nil)!
        gtk_frame_set_child(cast(card), scroll)

        let done = button("Done") { [unowned self] in self.onDone?() }
        gtk_widget_add_css_class(done, "suggested-action")
        let buttons = box(false, spacing: 8, [button("Start over") { [unowned self] in self.preview.restart() }, spacer(), done])

        var column: [Widget] = [heading]
        if !problems.isEmpty {
            let note = label("Some lines of the settings file could not be read. They are at their defaults here, "
                             + "and the file is written anew, whole, when this window closes:\n"
                             + problems.prefix(6).joined(separator: "\n") + (problems.count > 6 ? "\n…" : ""), small: true)
            gtk_label_set_wrap(cast(note), 1)
            gtk_widget_add_css_class(note, "warning")
            column.append(note)
        }
        let show = button("Show it now") { [unowned self] in self.showSaver() }
        tip(show, "Starts the screen saver on every display; any key or the mouse ends it.")
        column += [musicBox, volume.row, hudBox, charSize.row, row("Frame rate", rateMenu), row("Screen saver", sceneMenu)]
        switch idleHost {
        case .gnome:
            column.append(row("Start after", waitMenu))
            if gnomeBlank != nil {
                gtk_label_set_wrap(cast(blankNote), 1)
                column.append(blankNote)
            }
        case let .omarchy(screensaver, lock, config):
            column.append(linkLabel("Omarchy starts the reef after \(Controls.duration(screensaver)) of idle and locks the screen "
                                    + "at \(Controls.duration(lock)): <a href=\"omarchy\">change it in Omarchy</a>") {
                Controls.run("omarchy-launch-editor", [config])
            })
        case .other:
            break
        }
        column += [box(false, spacing: 0, [show, spacer()]), separator(), row("Shown here", tabRow), card, buttons]
        view = box(true, spacing: 10, column)
        gtk_widget_set_size_request(view, 300, -1)
        for m in [(gtk_widget_set_margin_start, 16), (gtk_widget_set_margin_end, 16), (gtk_widget_set_margin_top, 14),
                  (gtk_widget_set_margin_bottom, 14)] as [((Widget?, Int32) -> Void, Int32)] {
            m.0(view, m.1)
        }

        for c in [musicBox, hudBox, fishBox, crabBox, jellyBox] + scenery.map(\.1) {
            on(c, "toggled") { [unowned self] in self.changed() }
        }
        for d in [rateMenu, waitMenu, countMenu, crabMenu, legsMenu, jellyMenu] {
            on(d, "notify::selected", notify: true) { [unowned self] in self.changed() }
        }
        on(sceneMenu, "notify::selected", notify: true) { [unowned self] in
            guard !self.loading else { return }
            self.prefs.scene = SceneChoice.allCases[min(max(selected(self.sceneMenu), 0), SceneChoice.allCases.count - 1)]
            self.save(self.prefs)
            self.load()
        }
        for t in tabs {
            on(t, "toggled") { [unowned self] in
                guard !self.loading, gtk_toggle_button_get_active(cast(t)) != 0 else { return }
                self.loadScene()
            }
        }
        for k in [volume, charSize, lowest, lowestSpread, fishSize, fishSpread, crabSize, crabSpread, jellySize, jellySpread,
                  tentacles, tentaclesSpread, arms, armsSpread, weight, weightSpread] {
            k.onChange = { [unowned self] in self.changed() }
        }
        load()
    }

    /// What the controls show, from the settings. The scene on show is the one
    /// the saver is set to, and stays as it is when that is "Random".
    private func load() {
        loading = true
        defer { loading = false }
        setChecked(musicBox, prefs.music)
        volume.value = prefs.volume
        setChecked(hudBox, prefs.hud)
        charSize.value = prefs.charSize
        select(rateMenu, Preferences.rates.firstIndex(of: prefs.fps) ?? 0)
        select(sceneMenu, SceneChoice.allCases.firstIndex(of: prefs.scene) ?? 3)
        select(waitMenu, prefs.idleMinutes == 0 ? Controls.waits.count - 1
               : Controls.waits.firstIndex { $0 >= prefs.idleMinutes } ?? Controls.waits.count - 2)
        noteBlank()
        if prefs.scene != .random {
            gtk_toggle_button_set_active(cast(tabs[prefs.scene.kind.flatMap(SceneKind.shown.firstIndex) ?? 0]), 1)
        }
        loadScene()
    }

    private func loadScene() {
        let wasLoading = loading
        loading = true
        defer { loading = wasLoading }
        let o = prefs.options(for: kind)
        preview.kind = kind
        setChecked(fishBox, o.fish)
        setChecked(crabBox, o.crab)
        setChecked(jellyBox, o.jelly)
        select(countMenu, o.fishCount - 1)
        select(crabMenu, o.crabCount - 1)
        select(jellyMenu, o.jellyCount - 1)
        select(legsMenu, o.outline ? 0 : 1)
        lowest.value = o.lowest
        lowestSpread.value = o.lowestSpread
        fishSize.value = o.fishSize
        fishSpread.value = o.fishSpread
        crabSize.value = o.crabSize
        crabSpread.value = o.crabSpread
        jellySize.value = o.jellySize
        jellySpread.value = o.jellySpread
        tentacles.value = o.tentacles
        tentaclesSpread.value = o.tentaclesSpread
        arms.value = o.arms
        armsSpread.value = o.armsSpread
        weight.value = o.weight
        weightSpread.value = o.weightSpread
        for (thing, c) in scenery {
            show(c, thing.scene == kind)
            setChecked(c, !o.hidden.contains(thing))
        }
        enableAll()
    }

    private func enableAll() {
        let o = prefs.options(for: kind)
        volume.isEnabled = prefs.music
        for k in [lowest, fishSize] { k.isEnabled = o.fish }
        enable(countMenu, o.fish)
        for k in [lowestSpread, fishSpread] { k.isEnabled = o.fish && o.fishCount > 1 }
        // no floor in the kelp forest, so no crab
        for r in crabRows { show(r, kind.hasFloor) }
        let crab = o.crab && kind.hasFloor
        crabSize.isEnabled = crab
        enable(crabMenu, crab)
        enable(legsMenu, crab)
        crabSpread.isEnabled = crab && o.crabCount > 1
        for k in [jellySize, tentacles, arms, weight] { k.isEnabled = o.jelly }
        enable(jellyMenu, o.jelly)
        for k in [jellySpread, tentaclesSpread, armsSpread, weightSpread] { k.isEnabled = o.jelly && o.jellyCount > 1 }
    }

    private func changed() {
        guard !loading else { return }
        prefs.music = checked(musicBox)
        prefs.volume = volume.value
        prefs.hud = checked(hudBox)
        prefs.charSize = charSize.value
        prefs.fps = Preferences.rates[min(max(selected(rateMenu), 0), Preferences.rates.count - 1)]
        prefs.idleMinutes = Controls.waits[min(max(selected(waitMenu), 0), Controls.waits.count - 1)]
        var o = prefs.options(for: kind)
        o.fish = checked(fishBox)
        o.crab = checked(crabBox)
        o.jelly = checked(jellyBox)
        o.fishCount = selected(countMenu) + 1
        o.crabCount = selected(crabMenu) + 1
        o.jellyCount = selected(jellyMenu) + 1
        o.outline = selected(legsMenu) == 0
        o.lowest = lowest.value
        o.lowestSpread = lowestSpread.value
        o.fishSize = fishSize.value
        o.fishSpread = fishSpread.value
        o.crabSize = crabSize.value
        o.crabSpread = crabSpread.value
        o.jellySize = jellySize.value
        o.jellySpread = jellySpread.value
        o.tentacles = tentacles.value
        o.tentaclesSpread = tentaclesSpread.value
        o.arms = arms.value
        o.armsSpread = armsSpread.value
        o.weight = weight.value
        o.weightSpread = weightSpread.value
        o.hidden = Set(scenery.filter { $0.0.scene == kind && !checked($0.1) }.map(\.0))
        prefs.set(o, for: kind)
        save(prefs)
        enableAll()
        noteBlank()
    }

    private func resetSizes() {
        var o = prefs.options(for: kind)
        (o.fishSize, o.crabSize, o.jellySize, o.tentacles, o.arms, o.weight) = (0, 0, 0, 0, 0, 0)
        (o.fishSpread, o.lowestSpread, o.crabSpread, o.jellySpread, o.tentaclesSpread, o.armsSpread, o.weightSpread) = (0, 0, 0, 0, 0, 0, 0)
        prefs.set(o, for: kind)
        save(prefs)
        loadScene()
    }

    var current: Preferences { prefs }

    /// GNOME blanks the screen after a time of its own; read only where its schema is, so not off GNOME.
    private static func gnomeIdleDelay() -> Int? {
        guard let source = g_settings_schema_source_get_default(),
              let schema = g_settings_schema_source_lookup(source, "org.gnome.desktop.session", 1) else { return nil }
        g_settings_schema_unref(schema)
        let s = g_settings_new("org.gnome.desktop.session")
        defer { g_object_unref(s) }
        return Int(g_settings_get_uint(s, "idle-delay"))
    }

    private func noteBlank() {
        guard let seconds = gnomeBlank else { return }
        let text: String
        if prefs.idleMinutes == 0 {
            text = "The reef does not start by itself; \"Show it now\" starts it."
        } else if seconds == 0 {
            text = "GNOME never blanks the screen (Settings › Power › Screen Blank): the reef stays until you come back."
        } else if seconds <= prefs.idleMinutes * 60 {
            text = "GNOME blanks the screen after \(Controls.duration(seconds)) (Settings › Power › Screen Blank), "
                + "before the reef would start: set one of them so the reef comes first."
        } else {
            text = "GNOME blanks the screen after \(Controls.duration(seconds)) (Settings › Power › Screen Blank): "
                + "the reef shows until then."
        }
        gtk_label_set_text(cast(blankNote), text)
    }

    private static func duration(_ seconds: Int) -> String {
        seconds % 60 == 0 ? "\(seconds / 60) min" : seconds > 60 && seconds % 30 == 0 ? "\(Double(seconds) / 60) min" : "\(seconds) s"
    }

    /// a program found on PATH, left to run on its own
    private static func run(_ program: String, _ arguments: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = [program] + arguments
        do { try p.run() } catch { fputs("ascii-reef-settings: cannot run \(program): \(error)\n", stderr) }
    }

    /// The screen saver itself, from next to this program; the window's music waits while it plays its own.
    private func showSaver() {
        let here = URL(fileURLWithPath: "/proc/self/exe").resolvingSymlinksInPath().deletingLastPathComponent()
        let saver = Process()
        saver.executableURL = here.appendingPathComponent("ascii-reef")
        saver.arguments = ["--screensaver", "--wake-on-input"]
        // it ends on another thread, so what to go back to is taken here
        let (music, on, volume) = (self.music, prefs.music, prefs.volume)
        saver.terminationHandler = { _ in music?(on, volume) }
        do {
            try saver.run()
            music?(false, volume)
        } catch {
            fputs("ascii-reef-settings: cannot start \(saver.executableURL!.path): \(error)\n", stderr)
        }
    }
}
