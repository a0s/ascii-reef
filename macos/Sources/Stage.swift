import AppKit
import os

private let stageLog = Logger(subsystem: "com.a0s.AsciiReef", category: "options")

/// A scene as the saver draws it, with the options as they are at the moment.
final class StageView: NSView {
    private let canvas: SurfaceCanvas?
    private var scene: ReefScene?
    private var last: CFTimeInterval = 0
    private var day = DayKeeper()
    private var timer: Timer?
    private var pace: DisplayPace?
    private var rate = 30
    var kind = SceneKind.reef { didSet { if kind != oldValue { scene = nil } } }
    /// Told the width in pixels of a character at the default size, once it is known and when it changes.
    var onBaseCell: ((Int) -> Void)?
    private var baseCell = 0

    override init(frame: NSRect) {
        canvas = SurfaceCanvas(size: frame.size)
        super.init(frame: frame)
        if let canvas = canvas {
            canvas.autoresizingMask = [.width, .height]
            addSubview(canvas)
        }
    }

    required init?(coder: NSCoder) { nil }

    func restart() { scene = nil }

    func run() {
        guard timer == nil, pace == nil else { return }
        last = 0
        rate = Settings.fps
        if rate == 0 {
            let p = DisplayPace(view: self) { [weak self] in self?.frame() }
            p.start()
            pace = p
            return
        }
        let t = Timer(timeInterval: 1 / Double(rate), repeats: true) { [weak self] _ in self?.frame() }
        // a slider being dragged must not stop the picture
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        pace?.stop()
        pace = nil
    }

    private func frame() {
        if Settings.fps != rate {
            stop()
            run()
        }
        guard let canvas = canvas, let resized = canvas.layout(charSize: Settings.charSize) else { return }
        let renderer = canvas.renderer
        if renderer.baseW != baseCell {
            baseCell = renderer.baseW
            onBaseCell?(baseCell)
        }
        let options = Settings.options(for: kind)
        if resized || scene == nil || scene?.cols != renderer.cols || scene?.rows != renderer.rows || scene?.hidden != options.hidden {
            // the same place, with or without what was taken out of it or put back
            let seed = resized || scene?.hidden == options.hidden ? nil : scene?.seed
            scene = ReefScene(cols: renderer.cols, rows: renderer.rows, cellAspect: renderer.cellAspect,
                              seed: seed ?? UInt64.random(in: 1...UInt64.max >> 1), kind: kind, density: renderer.density,
                              scattered: true, hidden: options.hidden)
        }
        guard let scene = scene else { return }
        let now = CACurrentMediaTime()
        let dt = last == 0 ? 1.0 / 30 : now - last
        last = now
        scene.showHUD = Settings.hud
        scene.drift = Settings.oledDrift
        scene.fps = canvas.fps
        scene.keepUp(with: rate == 0 ? pace?.hz ?? 60 : Double(rate))
        options.apply(to: scene)
        day.keep(scene, at: now, holiday: Settings.holiday)
        scene.advance(Float(dt))
        scene.render()
        _ = canvas.show(scene)
    }
}

/// A panel behind a group of controls. A box of the system's lays its content out by frames, and
/// what is in this one is held by constraints all the way in.
final class Card: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 9
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.05).cgColor
    }
}

/// Its top is where it begins: what scrolls in it starts at its first line.
final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// A slider, what it is set to, and arrows to set it a step at a time.
final class Knob: NSObject {
    let row: NSStackView
    private let slider: NSSlider
    private let stepper = NSStepper()
    private let shown = NSTextField(labelWithString: "")
    private var step: Double
    private let format: (Float) -> String
    /// the values it stops at, when they are not just every step
    private var dial: Dial?
    private var held: Float = 0
    var onChange: (() -> Void)?

    /// One of the saver's sliders, as `Preferences` describes it.
    convenience init(_ dial: Dial) {
        self.init(dial.title, Double(dial.range.lowerBound)...Double(dial.range.upperBound), step: Double(dial.step),
                  shownWidth: 100, format: dial.shows)
        self.dial = dial
        row.toolTip = dial.tip
    }

    /// `under`: it belongs to the knob above it, and is set in a little behind a turned arrow.
    init(_ title: String, _ range: ClosedRange<Double>, step: Double, under: Bool = false, shownWidth: CGFloat = 62,
         format: @escaping (Float) -> String) {
        self.step = step
        self.format = format
        slider = NSSlider(value: 0, minValue: range.lowerBound, maxValue: range.upperBound, target: nil, action: nil)
        let label = NSTextField(labelWithString: title)
        var lead: NSView = label
        if under {
            let arrow = NSImageView()
            arrow.image = NSImage(systemSymbolName: "arrow.turn.down.right", accessibilityDescription: nil)
            arrow.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 10, weight: .regular)
            arrow.contentTintColor = .secondaryLabelColor
            label.textColor = .secondaryLabelColor
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            let both = NSStackView(views: [arrow, label])
            both.orientation = .horizontal
            both.spacing = 4
            both.edgeInsets = NSEdgeInsets(top: 0, left: 12, bottom: 0, right: 0)
            lead = both
            slider.controlSize = .small
            stepper.controlSize = .small
        }
        lead.widthAnchor.constraint(equalToConstant: StageControls.labelWidth).isActive = true
        shown.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        shown.alignment = .right
        shown.widthAnchor.constraint(equalToConstant: shownWidth).isActive = true
        row = NSStackView(views: [lead, slider, shown, stepper])
        row.orientation = .horizontal
        row.spacing = 8
        super.init()
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(slid)
        stepper.minValue = range.lowerBound
        stepper.maxValue = range.upperBound
        stepper.increment = step
        stepper.valueWraps = false
        stepper.autorepeat = true
        stepper.target = self
        stepper.action = #selector(stepped)
    }

    var value: Float {
        get {
            let v = Float((slider.doubleValue / step).rounded() * step)
            return dial?.snap(v) ?? v
        }
        set {
            slider.doubleValue = Double(newValue)
            stepper.doubleValue = Double(newValue)
            shown.stringValue = format(value)
            held = value
        }
    }

    /// Another range and another step for the slider and the arrows; what it is set to stays.
    func set(range: ClosedRange<Double>, step: Double) {
        let now = slider.doubleValue
        self.step = step
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        stepper.minValue = range.lowerBound
        stepper.maxValue = range.upperBound
        stepper.increment = step
        slider.doubleValue = now
        stepper.doubleValue = now
    }

    var isEnabled: Bool {
        get { slider.isEnabled }
        set { slider.isEnabled = newValue; stepper.isEnabled = newValue }
    }

    @objc private func slid() { value = value; onChange?() }
    @objc private func stepped() {
        let to = Float(stepper.doubleValue)
        value = dial?.move(from: held, towards: to) ?? to
        value = value
        onChange?()
    }
}

/// The controls of one species, made from its block of `Panel`: its box and how many, then each row, every slider with
/// its spread under it.
private final class SpeciesControls {
    let block: Panel.Block
    let box: NSButton
    let menu = NSPopUpButton(frame: .zero, pullsDown: false)
    private(set) var sliders: [(row: Panel.Slider, knob: Knob, spread: Knob)] = []
    private(set) var choices: [(row: Panel.Choice, menu: NSPopUpButton)] = []
    /// its rows in order, each a view of its own, the head first
    private(set) var views: [NSView] = []

    init(_ block: Panel.Block, row: (String, NSView) -> NSView, head: (NSButton, NSPopUpButton) -> NSView) {
        self.block = block
        box = NSButton(checkboxWithTitle: block.title, target: nil, action: nil)
        menu.addItems(withTitles: block.counts.map(String.init))
        views.append(head(box, menu))
        for r in block.rows {
            switch r {
            case .slider(let s):
                let knob = Knob(s.title, Double(s.range.lowerBound)...Double(s.range.upperBound), step: Double(s.step)) { s.shows($0) }
                let spread = Knob(Panel.spread, Double(Panel.spreads.lowerBound)...Double(Panel.spreads.upperBound),
                                  step: Double(Panel.spreadStep), under: true) { s.spreadShows($0) }
                knob.row.toolTip = s.tip
                spread.row.toolTip = Panel.spreadTip
                sliders.append((s, knob, spread))
                views += [knob.row, spread.row]
            case .choice(let c):
                let popup = NSPopUpButton(frame: .zero, pullsDown: false)
                popup.addItems(withTitles: c.items)
                popup.toolTip = c.tip
                choices.append((c, popup))
                views.append(row(c.title, popup))
            }
        }
    }

    var controls: [NSControl] { [box, menu] + choices.map(\.menu) }
    var knobs: [Knob] { sliders.flatMap { [$0.knob, $0.spread] } }

    func load(_ o: SpeciesOptions) {
        box.state = o.on ? .on : .off
        menu.selectItem(at: o.count - block.counts.lowerBound)
        for s in sliders {
            s.knob.value = s.row.get(o)
            s.spread.value = s.row.spread(o)
        }
        for c in choices { c.menu.selectItem(at: c.row.get(o)) }
    }

    func enable(_ o: SpeciesOptions, in kind: SceneKind) {
        let fits = block.fits(kind), on = o.on && fits
        box.isEnabled = fits
        menu.isEnabled = on
        for s in sliders {
            s.knob.isEnabled = on
            s.spread.isEnabled = on && o.count > 1
        }
        for c in choices { c.menu.isEnabled = on }
    }

    func save(_ o: inout SpeciesOptions) {
        o.on = box.state == .on
        o.count = menu.indexOfSelectedItem + block.counts.lowerBound
        for s in sliders {
            s.row.put(&o, s.knob.value)
            s.row.putSpread(&o, s.spread.value)
        }
        for c in choices { c.row.put(&o, c.menu.indexOfSelectedItem) }
    }
}

/// The sliders of one scene's own place, made from `Panel.settings`: its name, a row for each knob, then a line.
private final class PlaceControls {
    let setting: Panel.Setting
    private(set) var turns: [(turn: Panel.Turn, knob: Knob)] = []
    private(set) var picks: [(pick: Panel.Pick, menu: NSPopUpButton)] = []
    private(set) var views: [NSView] = []

    init(_ setting: Panel.Setting, row: (String, NSView) -> NSStackView, end: NSView) {
        self.setting = setting
        let title = NSTextField(labelWithString: setting.title)
        title.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        views.append(title)
        for r in setting.rows {
            switch r {
            case .turn(let t):
                let knob = Knob(t.title, Double(t.range.lowerBound)...Double(t.range.upperBound), step: Double(t.step)) { t.shows($0) }
                knob.row.toolTip = t.tip
                turns.append((t, knob))
                views.append(knob.row)
            case .pick(let p):
                let popup = NSPopUpButton(frame: .zero, pullsDown: false)
                popup.addItems(withTitles: p.items)
                popup.toolTip = p.tip
                picks.append((p, popup))
                views.append(row(p.title, popup))
            }
        }
        views.append(end)
    }

    func load(_ o: SceneOptions) {
        for t in turns { t.knob.value = t.turn.get(o) }
        for p in picks { p.menu.selectItem(at: p.pick.get(o)) }
    }

    func save(_ o: inout SceneOptions) {
        for t in turns { t.turn.put(&o, t.knob.value) }
        for p in picks { p.pick.put(&o, max(p.menu.indexOfSelectedItem, 0)) }
    }
    func show(_ on: Bool) { for v in views { v.isHidden = !on } }
}

/// The options in a column: what holds for the saver as a whole, then what
/// the scene on show has of its own. Every change is saved as it is made.
final class StageControls: NSObject {
    static let labelWidth: CGFloat = 92
    static let width: CGFloat = 340

    let view = NSView(frame: NSRect(x: 0, y: 0, width: StageControls.width, height: 100))
    /// as short as the column can be, the options of the scene scrolling, and as tall as it is with all of them in view
    private(set) var minHeight: CGFloat = 0
    private(set) var fullHeight: CGFloat = 0
    private let stage: StageView
    private var holdsMusic = false
    var onChange: (() -> Void)?
    var onDone: (() -> Void)?
    var onZoom: (() -> Void)?

    private let musicBox = NSButton(checkboxWithTitle: "Play ambient music", target: nil, action: nil)
    private let volume = Knob("Volume", 0...1, step: 0.01) { String(format: "%.0f%%", $0 * 100) }
    private let holidayMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    private let hudBox = NSButton(checkboxWithTitle: "Show the status line", target: nil, action: nil)
    private let charSize = Knob("Character size", Double(Settings.charSizes.lowerBound)...Double(Settings.charSizes.upperBound),
                                step: 0.05) { String(format: "%.0f%%", $0 * 100) }
    private let drift = Knob(Preferences.drift)
    private let rateMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    private let sceneMenu = NSPopUpButton(frame: .zero, pullsDown: false)
    private let shownTabs = NSSegmentedControl(labels: SceneKind.shown.map(\.tab), trackingMode: .selectOne, target: nil, action: nil)
    /// the knobs of each scene's own place; only those of the scene on show are in view
    private var places: [PlaceControls] = []
    /// a block for each species, as `Panel` lays them out
    private var species: [SpeciesControls] = []
    /// what stands or grows in the scene, each shown or left out; only those of the scene on show are in view
    private let scenery: [(Scenery, NSButton)] = Scenery.allCases.map { ($0, NSButton(checkboxWithTitle: $0.title, target: nil, action: nil)) }

    init(stage: StageView) {
        self.stage = stage
        super.init()

        holidayMenu.addItems(withTitles: ["Automatic", "On", "Off"])
        holidayMenu.toolTip = "Christmas hat, twinkling coral lights, and rotating holiday music: Automatic turns them on from December 1 to January 6."
        rateMenu.addItems(withTitles: Settings.rates.map(Preferences.rateTitle))
        rateMenu.toolTip = "How many times a second the picture is drawn. At 60 everything moves more smoothly, "
            + "for twice the work; Unlimited draws as often as the display does, 120 times a second on a ProMotion screen."
        sceneMenu.addItems(withTitles: SceneChoice.allCases.map(\.title))
        sceneMenu.toolTip = "What the screen saver shows: the reef with the anemone, the aquarium, the kelp forest with its "
            + "jellyfish, the surface seen from the floor with manta rays passing over, or one of them picked each time it starts."
        shownTabs.toolTip = "The scene shown here, and the one the options below belong to."
        for (_, box) in scenery {
            box.toolTip = "Shown in the scene, or left out of it. The scene starts over when this changes."
        }
        for c in [musicBox, holidayMenu, hudBox, rateMenu, sceneMenu, shownTabs] + scenery.map(\.1) as [NSControl] {
            c.target = self
            c.action = #selector(changed)
        }
        charSize.row.toolTip = "The size of the characters. Smaller characters draw the scene "
            + "on a finer grid, with more columns and rows, and take more work; larger ones a coarser grid. "
            + "Each step is one pixel of a character's width."
        volume.onChange = { [weak self] in self?.changed(nil) }
        drift.onChange = { [weak self] in
            guard let self = self else { return }
            Settings.oledDrift = self.drift.value
            self.onChange?()
        }
        charSize.onChange = { [weak self] in
            guard let self = self else { return }
            Settings.charSize = self.charSize.value
            self.onChange?()
        }
        // characters are a whole number of pixels wide: the slider stops at each width there is, from 2 pixels
        // to twice the default, and nowhere between, so every stop is another grid and 100% is one of them
        stage.onBaseCell = { [weak self] px in
            let all = Settings.charSizes
            self?.charSize.set(range: max(2 / Double(px), Double(all.lowerBound))...Double(all.upperBound), step: 1 / Double(px))
        }

        func row(_ title: String, _ control: NSView) -> NSStackView {
            let l = NSTextField(labelWithString: title)
            l.widthAnchor.constraint(equalToConstant: StageControls.labelWidth).isActive = true
            let r = NSStackView(views: [l, control])
            r.orientation = .horizontal
            r.spacing = 8
            return r
        }
        func column(_ views: [NSView], spacing: CGFloat) -> NSStackView {
            let s = NSStackView(views: views)
            s.orientation = .vertical
            s.alignment = .leading
            s.spacing = spacing
            return s
        }
        func line() -> NSView {
            let b = NSBox()
            b.boxType = .separator
            return b
        }
        func button(_ title: String, _ action: Selector) -> NSButton {
            let b = NSButton(title: title, target: self, action: action)
            b.bezelStyle = .rounded
            return b
        }
        let heading = NSTextField(labelWithString: "ASCII Reef")
        heading.font = .boldSystemFont(ofSize: 14)
        let holidayRow = row("Christmas", holidayMenu)
        let rateRow = row("Frame rate", rateMenu)
        let sceneRow = row("Screen saver", sceneMenu)
        // four scenes do not fit beside their label: the tabs go under it, across the panel
        shownTabs.segmentDistribution = .fillEqually
        let shownRow = column([NSTextField(labelWithString: "Shown here"), shownTabs], spacing: 6)
        shownTabs.widthAnchor.constraint(equalTo: shownRow.widthAnchor).isActive = true
        // a creature and how many of it, on one line
        func head(_ box: NSButton, _ menu: NSPopUpButton) -> NSStackView {
            let r = NSStackView(views: [box, NSView(), NSTextField(labelWithString: Panel.count), menu])
            r.orientation = .horizontal
            r.spacing = 8
            return r
        }
        species = Panel.blocks.map { SpeciesControls($0, row: row, head: head) }
        places = Panel.settings.map { PlaceControls($0, row: row, end: line()) }
        for c in species.flatMap(\.controls) + places.flatMap(\.picks).map(\.menu) as [NSControl] {
            c.target = self
            c.action = #selector(changed)
        }
        for k in species.flatMap(\.knobs) + places.flatMap(\.turns).map(\.knob) { k.onChange = { [weak self] in self?.changed(nil) } }
        let done = button("Done", #selector(finish))
        done.keyEquivalent = "\r"
        let zoom = button("Zoom", #selector(zoom))
        zoom.toolTip = "Fills the screen with this window, or puts it back as it was."
        let buttons = NSStackView(views: [button("Start over", #selector(restart)), zoom, NSView(), done])
        buttons.orientation = .horizontal

        // What the scene on show has of its own; it changes when the scene does. The place's own knobs, if it
        // has any; then every creature: whether and how many, then each thing that can be set about it with its
        // spread under it.
        let inner = column(places.flatMap(\.views) + species.flatMap { $0.views + [line()] }
                           + [button(Panel.reset, #selector(resetSizes)), line(), NSTextField(labelWithString: "Scenery")]
                           + scenery.map(\.1),
                           spacing: 7)
        for s in species.flatMap(\.sliders) { inner.setCustomSpacing(3, after: s.knob.row) }
        inner.translatesAutoresizingMaskIntoConstraints = false
        // on a low screen there is not room for all of it: it scrolls
        let page = FlippedView()
        page.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(inner)
        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = page
        let sceneBox = Card()
        sceneBox.addSubview(scroll)
        let least: CGFloat = 200
        do {
            let host = sceneBox
            let whole = scroll.heightAnchor.constraint(equalTo: page.heightAnchor)
            whole.priority = .defaultLow
            NSLayoutConstraint.activate([
                inner.leadingAnchor.constraint(equalTo: page.leadingAnchor),
                inner.trailingAnchor.constraint(equalTo: page.trailingAnchor),
                inner.topAnchor.constraint(equalTo: page.topAnchor),
                inner.bottomAnchor.constraint(equalTo: page.bottomAnchor),
                page.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
                page.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
                scroll.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 10),
                scroll.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -10),
                scroll.topAnchor.constraint(equalTo: host.topAnchor, constant: 10),
                scroll.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -10),
                scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: least),
                whole,
            ])
        }

        let stack = column([heading, musicBox, volume.row, holidayRow, hudBox, charSize.row, drift.row, rateRow, sceneRow, line(), shownRow, sceneBox, buttons],
                           spacing: 10)
        stack.setCustomSpacing(6, after: shownRow)
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor),
        ])
        for r in stack.arrangedSubviews where r is NSStackView || r is NSBox || r is Card {
            r.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true
        }
        for r in inner.arrangedSubviews where r is NSStackView || r is NSBox {
            r.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true
        }
        let held = scroll.heightAnchor.constraint(equalToConstant: least)
        held.isActive = true
        minHeight = stack.fittingSize.height
        held.isActive = false
        // as tall as the scene with the most in it needs
        var tallest: CGFloat = 0
        for kind in SceneKind.shown {
            for (thing, box) in scenery { box.isHidden = thing.scene != kind }
            for p in places { p.show(p.setting.kind == kind) }
            tallest = max(tallest, inner.fittingSize.height)
        }
        fullHeight = minHeight - least + tallest
    }

    private var kind: SceneKind { SceneKind.shown[min(max(shownTabs.selectedSegment, 0), SceneKind.shown.count - 1)] }

    /// What the controls show, from what is saved. The scene on show is the
    /// one the saver is set to, and stays as it is when that is "Random".
    func load() {
        musicBox.state = Settings.music ? .on : .off
        volume.value = Settings.volume
        holidayMenu.selectItem(at: Holiday.allCases.firstIndex(of: Settings.holiday) ?? 0)
        hudBox.state = Settings.hud ? .on : .off
        charSize.value = Settings.charSize
        drift.value = Settings.oledDrift
        rateMenu.selectItem(at: Settings.rates.firstIndex(of: Settings.fps) ?? 0)
        let choice = Settings.scene
        sceneMenu.selectItem(at: SceneChoice.allCases.firstIndex(of: choice) ?? 3)
        if choice != .random || shownTabs.selectedSegment < 0 {
            shownTabs.selectedSegment = choice.kind.flatMap(SceneKind.shown.firstIndex) ?? 0
        }
        loadScene()
    }

    private func loadScene() {
        let o = Settings.options(for: kind)
        stage.kind = kind
        for p in places {
            p.show(p.setting.kind == kind)
            p.load(o)
        }
        for c in species { c.load(o.options(for: c.block.species)) }
        for (thing, box) in scenery {
            box.isHidden = thing.scene != kind
            box.state = o.hidden.contains(thing) ? .off : .on
        }
        enable()
    }

    private func enable() {
        let o = Settings.options(for: kind)
        volume.isEnabled = Settings.music
        for c in species { c.enable(o.options(for: c.block.species), in: kind) }
    }

    @objc private func changed(_ sender: NSControl?) {
        if sender === sceneMenu {
            Settings.scene = SceneChoice.allCases[max(sceneMenu.indexOfSelectedItem, 0)]
            load()
        } else if sender === shownTabs {
            loadScene()
        } else {
            Settings.music = musicBox.state == .on
            Settings.volume = volume.value
            Settings.holiday = Holiday.allCases[max(holidayMenu.indexOfSelectedItem, 0)]
            Settings.hud = hudBox.state == .on
            Settings.fps = Settings.rates[max(rateMenu.indexOfSelectedItem, 0)]
            var o = Settings.options(for: kind)
            for p in places where p.setting.kind == kind { p.save(&o) }
            for c in species {
                var so = o.options(for: c.block.species)
                c.save(&so)
                o.set(so, for: c.block.species)
            }
            o.hidden = Set(scenery.filter { $0.0.scene == kind && $0.1.state == .off }.map(\.0))
            Settings.set(o, for: kind)
            enable()
            sound(on: true)
        }
        onChange?()
    }

    @objc private func resetSizes() {
        var o = Settings.options(for: kind)
        for c in species {
            var so = o.options(for: c.block.species)
            c.block.reset(&so)
            o.set(so, for: c.block.species)
        }
        Settings.set(o, for: kind)
        loadScene()
        onChange?()
    }

    @objc private func restart() { stage.restart() }

    @objc private func finish() { onDone?() }

    @objc private func zoom() { onZoom?() }

    /// The music plays while the window is open, so the volume can be set by ear.
    func sound(on: Bool) {
        let wanted = on && Settings.music
        if wanted && !holdsMusic {
            holdsMusic = true
            Music.shared.acquire(volume: Settings.volume, festive: Settings.isFestiveNow)
        } else if !wanted && holdsMusic {
            holdsMusic = false
            Music.shared.release()
        } else if wanted {
            Music.shared.update(volume: Settings.volume, festive: Settings.isFestiveNow)
        }
    }
}

/// What "Options…" opens: a window with a scene running in it and the options
/// beside it. It can be resized and zoomed, and what is changed shows at once.
final class Stage: NSObject, NSWindowDelegate {
    /// What the host gets to begin as a sheet. It is never seen: the options
    /// are too large for a sheet, and on macOS 26, once the Screen Saver
    /// sheet of System Settings has been opened a second time, a sheet the
    /// host begins never reaches the screen and blocks "Options…" for as long
    /// as it is not ended.
    private let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.titled],
                                 backing: .buffered, defer: true)
    private let panel: NSPanel
    private let view: StageView
    private let controls: StageControls
    private var watch: Timer?
    private var asked = 0
    private var unzoomed: NSRect?
    /// The windows of System Settings as they were when "Options…" was
    /// pressed: later the list has windows of ours in it as well.
    private var under: [(id: Int, frame: NSRect)] = []
    var onChange: (() -> Void)? {
        get { controls.onChange }
        set { controls.onChange = newValue }
    }

    override init() {
        let side = StageControls.width
        view = StageView(frame: NSRect(x: 0, y: 0, width: 1180, height: 740))
        view.autoresizingMask = [.width, .height]
        controls = StageControls(stage: view)
        let rect = NSRect(x: 0, y: 0, width: 1180 + side, height: max(740, controls.fullHeight))
        view.frame = NSRect(x: 0, y: 0, width: rect.width - side, height: rect.height)
        controls.view.frame = NSRect(x: rect.width - side, y: 0, width: side, height: rect.height)
        controls.view.autoresizingMask = [.minXMargin, .height]
        let content = NSView(frame: rect)
        content.addSubview(view)
        content.addSubview(controls.view)

        // the host process is not the active application, and must not become it
        panel = NSPanel(contentRect: rect, styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.title = "ASCII Reef"
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.contentMinSize = NSSize(width: side + 480, height: max(controls.minHeight, 520))
        panel.contentView = content
        super.init()
        panel.delegate = self
        controls.onDone = { [weak self] in self?.close() }
        controls.onZoom = { [weak self] in self?.zoom() }

        sheet.isReleasedWhenClosed = false
        sheet.alphaValue = 0
        sheet.hasShadow = false
        sheet.ignoresMouseEvents = true
    }

    /// Returns the window to hand to the host and opens the options once
    /// the host is done with it.
    func prepare() -> NSWindow {
        asked += 1
        if !panel.isVisible { under = Stage.settingsWindows() }
        endSheet(tries: 12, asked: asked)
        return sheet
    }

    /// The panel is shown through System Settings: to the system it is one
    /// of that application's windows, at no level of ours, and it cannot be
    /// brought forward once it is on screen. So it waits until the host has
    /// begun the sheet and the sheet has been ended, or until it is plain
    /// that no sheet is coming: shown earlier, it ends up under the windows
    /// of System Settings.
    private func endSheet(tries: Int, asked: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self = self, asked == self.asked else { return }
            if let parent = self.sheet.sheetParent {
                parent.endSheet(self.sheet)
                self.sheet.orderOut(nil)
            } else if tries > 0 {
                return self.endSheet(tries: tries - 1, asked: asked)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                guard let self = self, asked == self.asked else { return }
                self.open()
            }
        }
    }

    private func open() {
        controls.load()
        if !panel.isVisible {
            let screen = NSScreen.screens.first { s in under.first.map { s.frame.contains(NSPoint(x: $0.frame.midX, y: $0.frame.midY)) } ?? false }
                ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
            if let area = screen?.visibleFrame {
                var frame = panel.frame
                frame.size.width = min(frame.width, area.width - 40)
                frame.size.height = min(frame.height, area.height - 40)
                frame.origin = NSPoint(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2)
                panel.setFrame(frame, display: true)
            }
            // nothing tells the saver that the Screen Saver sheet of System
            // Settings, or its main window, has been closed
            let ids = under.map(\.id)
            watch?.invalidate()
            watch = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                let now = Set(Stage.settingsWindows().map(\.id))
                if !ids.allSatisfy(now.contains) { self?.close() }
            }
        }
        panel.orderFrontRegardless()
        panel.makeKey()
        view.run()
        controls.sound(on: true)
        stageLog.info("options shown")
    }

    func close() {
        panel.close()
    }

    /// The zoom button of the title bar is switched off in a host that is
    /// not an application of its own, which is what System Settings uses.
    private func zoom() {
        guard let area = panel.screen?.visibleFrame else { return }
        if let frame = unzoomed {
            unzoomed = nil
            panel.setFrame(frame, display: true, animate: true)
        } else {
            unzoomed = panel.frame
            panel.setFrame(area, display: true, animate: true)
        }
    }

    func windowWillClose(_ notification: Notification) {
        watch?.invalidate()
        watch = nil
        view.stop()
        controls.sound(on: false)
    }

    /// The windows of System Settings on screen, front to back, in Cocoa coordinates.
    private static func settingsWindows() -> [(id: Int, frame: NSRect)] {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let pids = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences")
            .map { Int($0.processIdentifier) }
        return all.compactMap { w in
            guard let pid = w[kCGWindowOwnerPID as String] as? Int, pids.contains(pid),
                  (w[kCGWindowLayer as String] as? Int) == 0,
                  let id = w[kCGWindowNumber as String] as? Int,
                  let bounds = w[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return (id, NSRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height))
        }
    }
}
