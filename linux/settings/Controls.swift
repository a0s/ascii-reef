import CGtk
import Foundation

/// A slider with its value beside it. A spread sits under the knob it belongs to, indented behind an arrow.
final class Knob {
    let row: Widget
    private let scale: Widget
    private let shown: Widget
    private let format: (Float) -> String
    private let step: Double
    /// the values it stops at, when they are not just every step, and the one it was last at
    private var dial: Dial?
    private var held: Float = 0
    var onChange: (() -> Void)?

    /// One of the saver's sliders, as `Preferences` describes it.
    convenience init(_ dial: Dial) {
        self.init(dial.title, Double(dial.range.lowerBound)...Double(dial.range.upperBound), step: Double(dial.step),
                  shownWidth: 96, format: dial.shows)
        self.dial = dial
        tip(row, dial.tip)
    }

    init(_ title: String, _ range: ClosedRange<Double>, step: Double, under: Bool = false, shownWidth: Int32 = 54,
         format: @escaping (Float) -> String) {
        self.format = format
        self.step = step
        scale = gtk_scale_new_with_range(GTK_ORIENTATION_HORIZONTAL, range.lowerBound, range.upperBound, step)!
        gtk_scale_set_draw_value(cast(scale), 0)
        gtk_widget_set_hexpand(scale, 1)
        shown = label("", small: true)
        gtk_label_set_xalign(cast(shown), 1)
        gtk_widget_set_size_request(shown, shownWidth, -1)
        let lead = under ? label("   ↳ " + title, small: true, dim: true) : label(title)
        gtk_widget_set_size_request(lead, 96, -1)
        row = box(false, spacing: 8, [lead, scale, shown])
        on(scale, "value-changed") { [unowned self] in
            if let d = self.dial {
                let to = Float((gtk_range_get_value(cast(self.scale)) / step).rounded() * step)
                // a key moves it a step, past what the snap would hold it to; a drag goes where the snap puts it
                let v = abs(to - self.held) < 1.5 * d.step ? d.move(from: self.held, towards: to) : d.snap(to)
                self.held = v
                // setting it calls this again, with the value it stops at
                if v != to { gtk_range_set_value(cast(self.scale), Double(v)); return }
            }
            gtk_label_set_text(cast(self.shown), self.format(self.value))
            self.onChange?()
        }
    }

    var value: Float {
        get {
            let v = Float((gtk_range_get_value(cast(scale)) / step).rounded() * step)
            return dial?.snap(v) ?? v
        }
        set {
            held = dial?.snap(newValue) ?? newValue
            gtk_range_set_value(cast(scale), Double(newValue))
            gtk_label_set_text(cast(shown), format(newValue))
        }
    }

    var isEnabled: Bool {
        get { gtk_widget_get_sensitive(row) != 0 }
        set { enable(row, newValue) }
    }
}

/// The controls of one species, made from its block of `Panel`: its box and how many, then each row, every slider with
/// its spread under it.
private final class SpeciesControls {
    let block: Panel.Block
    let box: Widget
    let menu: Widget
    private(set) var sliders: [(row: Panel.Slider, knob: Knob, spread: Knob)] = []
    private(set) var choices: [(row: Panel.Choice, menu: Widget)] = []
    /// its rows in order, the head first
    private(set) var views: [Widget] = []

    init(_ block: Panel.Block, row: (String, Widget) -> Widget, head: (Widget, Widget) -> Widget) {
        self.block = block
        box = check(block.title)
        menu = dropDown(block.counts.map(String.init))
        views.append(head(box, menu))
        for r in block.rows {
            switch r {
            case .slider(let s):
                let knob = Knob(s.title, Double(s.range.lowerBound)...Double(s.range.upperBound), step: Double(s.step)) { s.shows($0) }
                let spread = Knob(Panel.spread, Double(Panel.spreads.lowerBound)...Double(Panel.spreads.upperBound),
                                  step: Double(Panel.spreadStep), under: true) { s.spreadShows($0) }
                if let t = s.tip { tip(knob.row, t) }
                tip(spread.row, Panel.spreadTip)
                sliders.append((s, knob, spread))
                views += [knob.row, spread.row]
            case .choice(let c):
                let d = dropDown(c.items)
                if let t = c.tip { tip(d, t) }
                choices.append((c, d))
                views.append(row(c.title, d))
            }
        }
    }

    var menus: [Widget] { [menu] + choices.map(\.menu) }
    var knobs: [Knob] { sliders.flatMap { [$0.knob, $0.spread] } }

    func load(_ o: SpeciesOptions) {
        setChecked(box, o.on)
        select(menu, o.count - block.counts.lowerBound)
        for s in sliders {
            s.knob.value = s.row.get(o)
            s.spread.value = s.row.spread(o)
        }
        for c in choices { select(c.menu, c.row.get(o)) }
    }

    /// One that cannot be in the scene is not shown there at all.
    func update(_ o: SpeciesOptions, in kind: SceneKind) {
        let fits = block.fits(kind), on = o.on && fits
        for v in views { show(v, fits) }
        enable(menu, on)
        for s in sliders {
            s.knob.isEnabled = on
            s.spread.isEnabled = on && o.count > 1
        }
        for c in choices { enable(c.menu, on) }
    }

    func save(_ o: inout SpeciesOptions) {
        o.on = checked(box)
        o.count = selected(menu) + block.counts.lowerBound
        for s in sliders {
            s.row.put(&o, s.knob.value)
            s.row.putSpread(&o, s.spread.value)
        }
        for c in choices { c.row.put(&o, selected(c.menu)) }
    }
}

/// The sliders of one scene's own place, made from `Panel.settings`: its name, a row for each knob, then a line.
private final class PlaceControls {
    let setting: Panel.Setting
    private(set) var turns: [(turn: Panel.Turn, knob: Knob)] = []
    private(set) var picks: [(pick: Panel.Pick, menu: Widget)] = []
    private(set) var views: [Widget] = []

    init(_ setting: Panel.Setting, row: (String, Widget) -> Widget) {
        self.setting = setting
        let title = label(setting.title)
        gtk_widget_add_css_class(title, "heading")
        views.append(title)
        for r in setting.rows {
            switch r {
            case .turn(let t):
                let knob = Knob(t.title, Double(t.range.lowerBound)...Double(t.range.upperBound), step: Double(t.step)) { t.shows($0) }
                tip(knob.row, t.tip)
                turns.append((t, knob))
                views.append(knob.row)
            case .pick(let p):
                let d = dropDown(p.items)
                tip(d, p.tip)
                picks.append((p, d))
                views.append(row(p.title, d))
            }
        }
        views.append(separator())
    }

    func load(_ o: SceneOptions) {
        for t in turns { t.knob.value = t.turn.get(o) }
        for p in picks { select(p.menu, p.pick.get(o)) }
    }

    func save(_ o: inout SceneOptions) {
        for t in turns { t.turn.put(&o, t.knob.value) }
        for p in picks { p.pick.put(&o, selected(p.menu)) }
    }
    func update(in kind: SceneKind) { for v in views { show(v, setting.kind == kind) } }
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
    private let holidayMenu = dropDown(["Automatic", "On", "Off"])
    private let hudBox = check("Show the status line")
    private let charSize = Knob("Character size", Double(Preferences.charSizes.lowerBound)...Double(Preferences.charSizes.upperBound),
                                step: 0.05) { String(format: "%.0f%%", $0 * 100) }
    private let drift = Knob(Preferences.drift)
    private let rateMenu = dropDown(Preferences.rates.map(Preferences.rateTitle))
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
    /// the knobs of each scene's own place; only those of the scene on show are in view
    private var places: [PlaceControls] = []
    /// a block for each species, as `Panel` lays them out
    private var species: [SpeciesControls] = []
    private let scenery: [(Scenery, Widget)] = Scenery.allCases.map { ($0, check($0.title)) }

    private var kind: SceneKind {
        SceneKind.shown[tabs.firstIndex { gtk_toggle_button_get_active(cast($0)) != 0 } ?? 0]
    }

    init(preview: Preview, prefs: Preferences, problems: [String], save: @escaping (Preferences) -> Void) {
        self.preview = preview
        self.prefs = prefs
        self.save = save

        tip(holidayMenu, "Christmas hat, twinkling coral lights, and holiday mode: Automatic turns them on from December 1 to January 6.")
        tip(rateMenu, "How many times a second the picture is drawn. At 60 everything moves more smoothly, for twice the work.")
        tip(sceneMenu, "What the screen saver shows: the reef with the anemone, the aquarium, the kelp forest with its "
            + "jellyfish, the surface seen from the floor with manta rays passing over, or one of them picked each time it starts.")
        tip(waitMenu, "How long nothing is touched before the screen saver starts (the ascii-reef-idle service, make install-gnome). "
            + "Never: it does not start by itself.")
        tip(charSize.row, "The size of the characters. Smaller characters draw the scene on a finer grid, "
            + "with more columns and rows, and take more work; larger ones a coarser grid.")
        for (_, c) in scenery { tip(c, "Shown in the scene, or left out of it. The scene starts over when this changes.") }

        func row(_ title: String, _ control: Widget) -> Widget {
            let l = label(title)
            gtk_widget_set_size_request(l, 96, -1)
            gtk_widget_set_hexpand(control, 1)
            return box(false, spacing: 8, [l, control])
        }
        func head(_ check: Widget, _ menu: Widget) -> Widget {
            box(false, spacing: 8, [check, spacer(), label(Panel.count), menu])
        }
        let heading = label("ASCII Reef")
        gtk_widget_add_css_class(heading, "title-2")

        let tabRow = box(false, spacing: 0, tabs)
        gtk_widget_add_css_class(tabRow, "linked")
        for t in tabs.dropFirst() { gtk_toggle_button_set_group(cast(t), cast(tabs[0])) }
        gtk_toggle_button_set_active(cast(tabs[0]), 1)
        for t in tabs { gtk_widget_set_hexpand(t, 1) }

        places = Panel.settings.map { PlaceControls($0, row: row) }
        species = Panel.blocks.map { SpeciesControls($0, row: row, head: head) }
        let inner = box(true, spacing: 7, places.flatMap(\.views) + species.flatMap { $0.views + [separator()] } + [
            box(false, spacing: 0, [button(Panel.reset) { [unowned self] in self.resetSizes() }, spacer()]), separator(),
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
        column += [musicBox, volume.row, row("Christmas", holidayMenu), hudBox, charSize.row, drift.row, row("Frame rate", rateMenu), row("Screen saver", sceneMenu)]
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
        // four scenes do not fit beside their label: the tabs go under it, across the column
        column += [box(false, spacing: 0, [show, spacer()]), separator(), label("Shown here"), tabRow, card, buttons]
        view = box(true, spacing: 10, column)
        gtk_widget_set_size_request(view, 300, -1)
        for m in [(gtk_widget_set_margin_start, 16), (gtk_widget_set_margin_end, 16), (gtk_widget_set_margin_top, 14),
                  (gtk_widget_set_margin_bottom, 14)] as [((Widget?, Int32) -> Void, Int32)] {
            m.0(view, m.1)
        }

        for c in [musicBox, hudBox] + species.map(\.box) + scenery.map(\.1) {
            on(c, "toggled") { [unowned self] in self.changed() }
        }
        for d in [holidayMenu, rateMenu, waitMenu] + species.flatMap(\.menus) + places.flatMap(\.picks).map(\.menu) {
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
        for k in [volume, charSize, drift] + species.flatMap(\.knobs) + places.flatMap(\.turns).map(\.knob) {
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
        select(holidayMenu, Holiday.allCases.firstIndex(of: prefs.holiday) ?? 0)
        setChecked(hudBox, prefs.hud)
        charSize.value = prefs.charSize
        drift.value = prefs.oledDrift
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
        for p in places {
            p.update(in: kind)
            p.load(o)
        }
        for c in species { c.load(o.options(for: c.block.species)) }
        for (thing, c) in scenery {
            show(c, thing.scene == kind)
            setChecked(c, !o.hidden.contains(thing))
        }
        enableAll()
    }

    private func enableAll() {
        let o = prefs.options(for: kind)
        volume.isEnabled = prefs.music
        for c in species { c.update(o.options(for: c.block.species), in: kind) }
    }

    private func changed() {
        guard !loading else { return }
        prefs.music = checked(musicBox)
        prefs.volume = volume.value
        prefs.holiday = Holiday.allCases[min(max(selected(holidayMenu), 0), Holiday.allCases.count - 1)]
        prefs.hud = checked(hudBox)
        prefs.charSize = charSize.value
        prefs.oledDrift = drift.value
        prefs.fps = Preferences.rates[min(max(selected(rateMenu), 0), Preferences.rates.count - 1)]
        prefs.idleMinutes = Controls.waits[min(max(selected(waitMenu), 0), Controls.waits.count - 1)]
        var o = prefs.options(for: kind)
        for p in places where p.setting.kind == kind { p.save(&o) }
        for c in species {
            var so = o.options(for: c.block.species)
            c.save(&so)
            o.set(so, for: c.block.species)
        }
        o.hidden = Set(scenery.filter { $0.0.scene == kind && !checked($0.1) }.map(\.0))
        prefs.set(o, for: kind)
        save(prefs)
        enableAll()
        noteBlank()
    }

    private func resetSizes() {
        var o = prefs.options(for: kind)
        for c in species {
            var so = o.options(for: c.block.species)
            c.block.reset(&so)
            o.set(so, for: c.block.species)
        }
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
