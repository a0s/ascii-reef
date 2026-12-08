import CGtk

/// GTK from Swift: widgets are pointers of many types to one object, and
/// signals call C functions, so a closure rides along as the signal's data.
typealias Widget = UnsafeMutablePointer<GtkWidget>

@inline(__always)
func cast<T>(_ w: Widget?) -> UnsafeMutablePointer<T>? { w.map { UnsafeMutableRawPointer($0).assumingMemoryBound(to: T.self) } }

/// the same for the widget types GTK keeps to itself, which Swift sees only as opaque pointers
@inline(__always)
func cast(_ w: Widget?) -> OpaquePointer? { w.map { OpaquePointer($0) } }

@inline(__always)
func opaque(_ w: Widget?) -> OpaquePointer? { w.map { OpaquePointer($0) } }

private final class Handler {
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

/// the closures signals call, kept for as long as the program runs
private var handlers: [Handler] = []

/// `signal` on `object` calls `action`. `notify` signals hand over one argument more than the others.
func on(_ object: UnsafeMutableRawPointer?, _ signal: String, notify: Bool = false, _ action: @escaping () -> Void) {
    let h = Handler(action)
    handlers.append(h)
    let data = Unmanaged.passUnretained(h).toOpaque()
    let callback: GCallback
    if notify {
        let f: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> Void = { _, _, d in
            Unmanaged<Handler>.fromOpaque(d!).takeUnretainedValue().call()
        }
        callback = unsafeBitCast(f, to: GCallback.self)
    } else {
        let f: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> Void = { _, d in
            Unmanaged<Handler>.fromOpaque(d!).takeUnretainedValue().call()
        }
        callback = unsafeBitCast(f, to: GCallback.self)
    }
    g_signal_connect_data(object, signal, callback, data, nil, GConnectFlags(rawValue: 0))
}

/// `close-request` on a window: `action` runs, and the window closes; GTK reads what the handler returns
func onClose(_ window: Widget, _ action: @escaping () -> Void) {
    let h = Handler(action)
    handlers.append(h)
    let f: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?) -> gboolean = { _, d in
        Unmanaged<Handler>.fromOpaque(d!).takeUnretainedValue().call()
        return 0
    }
    g_signal_connect_data(window, "close-request", unsafeBitCast(f, to: GCallback.self),
                          Unmanaged.passUnretained(h).toOpaque(), nil, GConnectFlags(rawValue: 0))
}

/// a wrapped line whose `<a href="…">` part runs `action` instead of opening the address
func linkLabel(_ markup: String, _ action: @escaping () -> Void) -> Widget {
    let l = label("", small: true, dim: true)
    gtk_label_set_markup(cast(l), markup)
    gtk_label_set_wrap(cast(l), 1)
    let h = Handler(action)
    handlers.append(h)
    let f: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> gboolean = { _, _, d in
        Unmanaged<Handler>.fromOpaque(d!).takeUnretainedValue().call()
        return 1
    }
    g_signal_connect_data(l, "activate-link", unsafeBitCast(f, to: GCallback.self),
                          Unmanaged.passUnretained(h).toOpaque(), nil, GConnectFlags(rawValue: 0))
    return l
}

func label(_ text: String, small: Bool = false, dim: Bool = false) -> Widget {
    let l = gtk_label_new(text)!
    gtk_label_set_xalign(cast(l), 0)
    if small { gtk_widget_add_css_class(l, "caption") }
    if dim { gtk_widget_add_css_class(l, "dim-label") }
    return l
}

func box(_ vertical: Bool, spacing: Int32, _ children: [Widget]) -> Widget {
    let b = gtk_box_new(vertical ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, spacing)!
    for c in children { gtk_box_append(cast(b), c) }
    return b
}

func spacer() -> Widget {
    let s = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0)!
    gtk_widget_set_hexpand(s, 1)
    return s
}

func separator() -> Widget { gtk_separator_new(GTK_ORIENTATION_HORIZONTAL)! }

func check(_ title: String) -> Widget { gtk_check_button_new_with_label(title)! }

func checked(_ w: Widget) -> Bool { gtk_check_button_get_active(cast(w)) != 0 }

func setChecked(_ w: Widget, _ on: Bool) { gtk_check_button_set_active(cast(w), on ? 1 : 0) }

/// a popup of fixed choices
func dropDown(_ items: [String]) -> Widget {
    var strings = items.map { strdup($0) }
    strings.append(nil)
    let w = strings.withUnsafeBufferPointer { buf in
        buf.baseAddress!.withMemoryRebound(to: UnsafePointer<CChar>?.self, capacity: buf.count) { gtk_drop_down_new_from_strings($0)! }
    }
    for s in strings { free(s) }
    return w
}

func selected(_ w: Widget) -> Int { Int(gtk_drop_down_get_selected(opaque(w))) }

func select(_ w: Widget, _ i: Int) { gtk_drop_down_set_selected(opaque(w), guint(max(i, 0))) }

func button(_ title: String, _ action: @escaping () -> Void) -> Widget {
    let b = gtk_button_new_with_label(title)!
    on(b, "clicked", action)
    return b
}

func tip(_ w: Widget, _ text: String) { gtk_widget_set_tooltip_text(w, text) }

func enable(_ w: Widget, _ on: Bool) { gtk_widget_set_sensitive(w, on ? 1 : 0) }

func show(_ w: Widget, _ on: Bool) { gtk_widget_set_visible(w, on ? 1 : 0) }
