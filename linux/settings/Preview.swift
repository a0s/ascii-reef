import CGtk
import Foundation

/// The scene the options belong to, live, beside them: what the screen saver
/// will show, drawn with `Raster` into the window.
final class Preview {
    let area: Widget
    var kind = SceneKind.reef { didSet { if kind != oldValue { restart() } } }
    private let settings: () -> Preferences
    private var scene: ReefScene?
    private var raster: Raster?
    private var day = DayKeeper()
    private var built: (width: Int, height: Int, charSize: Float, hidden: Set<Scenery>)?
    private var last: Double = 0
    private var shownFps: Float = 0
    private var counted = 0
    private var countFrom: Double = 0

    init(settings: @escaping () -> Preferences) {
        self.settings = settings
        area = gtk_drawing_area_new()!
        gtk_widget_set_hexpand(area, 1)
        gtk_widget_set_vexpand(area, 1)
        gtk_widget_set_size_request(area, 480, 300)
        let me = Unmanaged.passUnretained(self).toOpaque()
        gtk_drawing_area_set_draw_func(cast(area), { _, cr, w, h, data in
            Unmanaged<Preview>.fromOpaque(data!).takeUnretainedValue().draw(cr, Int(w), Int(h))
        }, me, nil)
        gtk_widget_add_tick_callback(area, { w, _, _ in
            gtk_widget_queue_draw(w)
            return 1
        }, nil, nil)
    }

    func restart() { scene = nil }

    private func now() -> Double { ProcessInfo.processInfo.systemUptime }

    /// frames a second the monitor the window is on shows, 60 when it does not say
    private func refresh() -> Double {
        guard let surface = gtk_widget_get_native(area).flatMap(gtk_native_get_surface),
              let monitor = gdk_display_get_monitor_at_surface(gtk_widget_get_display(area), surface) else { return 60 }
        let millihertz = gdk_monitor_get_refresh_rate(monitor)
        return millihertz > 0 ? Double(millihertz) / 1000 : 60
    }

    private func draw(_ cr: OpaquePointer?, _ w: Int, _ h: Int) {
        let prefs = settings()
        let options = prefs.options(for: kind)
        let s = Int(gtk_widget_get_scale_factor(area))
        let pw = w * s, ph = h * s
        if built == nil || built!.width != pw || built!.height != ph || built!.charSize != prefs.charSize
            || built!.hidden != options.hidden {
            scene = nil
            raster = nil
            built = (pw, ph, prefs.charSize, options.hidden)
        }
        if raster == nil {
            guard let layout = Layout(width: pw, height: ph, scale: Double(s), charSize: Double(prefs.charSize)),
                  let atlas = glyphs(cw: layout.cellW, ch: layout.cellH),
                  let hudAtlas = glyphs(cw: layout.base, ch: layout.base * 2) else { return }
            raster = Raster(width: pw, height: ph, layout: layout, atlas: atlas, hudAtlas: hudAtlas)
        }
        guard let raster = raster else { return }
        if scene == nil {
            let l = raster.layout
            scene = ReefScene(cols: l.cols, rows: l.rows, cellAspect: l.cellAspect, seed: UInt64.random(in: 1...(UInt64.max >> 1)),
                              kind: kind, density: l.density, scattered: true, hidden: options.hidden)
            last = 0
        }
        guard let scene = scene else { return }
        let t = now()
        let dt = last == 0 ? 1.0 / 30 : min(t - last, 0.25)
        last = t
        options.apply(to: scene)
        scene.showHUD = prefs.hud
        scene.drift = prefs.oledDrift
        scene.fps = shownFps
        scene.keepUp(with: prefs.fps == 0 ? refresh() : Double(prefs.fps))
        day.keep(scene, at: t, holiday: prefs.holiday)
        scene.advance(Float(dt))
        scene.render()
        raster.draw(scene)
        counted += 1
        if t - countFrom >= 1 {
            shownFps = Float(Double(counted) / (t - countFrom))
            counted = 0
            countFrom = t
        }
        raster.pixels.withUnsafeBufferPointer { px in
            let data = UnsafeMutableRawPointer(mutating: px.baseAddress!).assumingMemoryBound(to: UInt8.self)
            let surface = cairo_image_surface_create_for_data(data, CAIRO_FORMAT_RGB24, Int32(pw), Int32(ph), Int32(pw * 4))
            cairo_save(cr)
            cairo_scale(cr, 1 / Double(s), 1 / Double(s))
            cairo_set_source_surface(cr, surface, 0, 0)
            cairo_paint(cr)
            cairo_restore(cr)
            cairo_surface_destroy(surface)
        }
    }
}
