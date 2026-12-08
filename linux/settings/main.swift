// The settings window of ASCII Reef on Linux: the options of the macOS
// "Options…" window, with the scene they belong to running beside them.
//
// It reads the settings file the screen saver reads. A line it cannot make out
// is left at its default and said so in the window; every change is written
// at once, and the whole file is written anew, comments and all, when the
// window closes, so a broken file comes out whole.

import CGtk
import Foundation

var path = SettingsFile.defaultPath()
var mute = false
/// with the Swift runtime linked in statically, newer glibc leaves CommandLine.arguments empty; /proc has them
func processArguments() -> [String] {
    if !CommandLine.arguments.isEmpty { return CommandLine.arguments }
    guard let raw = FileManager.default.contents(atPath: "/proc/self/cmdline") else { return [] }
    return raw.split(separator: 0, omittingEmptySubsequences: false).dropLast().map { String(decoding: $0, as: UTF8.self) }
}
var args = processArguments().dropFirst()
while let a = args.popFirst() {
    switch a {
    case "--settings": if let p = args.popFirst() { path = p }
    case "--mute": mute = true
    case "--idle-host": print(IdleHost.detect().description); exit(0)
    case "-h", "--help":
        print("ascii-reef-settings [--settings FILE] [--mute] [--idle-host]\n\nThe settings window. The file is \(SettingsFile.defaultPath()) unless given.\n"
              + "While it is open it plays the ambient music, as set in it; --mute keeps it quiet.\n"
              + "--idle-host prints what starts the screen saver here (gnome, omarchy or other) and exits.")
        exit(0)
    default:
        fputs("ascii-reef-settings: unknown option \(a)\n", stderr)
        exit(2)
    }
}

let read = SettingsFile.load(path)
var prefs = read?.values ?? Preferences()
let problems = (read?.problems ?? []).map(\.description)

let ambient = mute ? nil : Ambient()

func write(_ p: Preferences) {
    prefs = p
    ambient?.set(on: p.music, volume: p.volume)
    do { try SettingsFile.save(p, to: path) } catch { fputs("ascii-reef-settings: cannot write \(path): \(error)\n", stderr) }
}

var window: Widget?
var controls: Controls?
var preview: Preview?

let app = gtk_application_new("com.a0s.AsciiReef.Settings", GApplicationFlags(rawValue: 0))!  // G_APPLICATION_DEFAULT_FLAGS is GLib 2.74+
on(app, "activate") {
    if let w = window { gtk_window_present(cast(w)); return }
    let w = gtk_application_window_new(app)!
    window = w
    gtk_window_set_title(cast(w), "ASCII Reef")
    gtk_window_set_default_size(cast(w), 1180, 760)
    let p = Preview { prefs }
    preview = p
    let c = Controls(preview: p, prefs: prefs, problems: problems) { write($0) }
    ambient?.set(on: prefs.music, volume: prefs.volume)
    controls = c
    c.music = { ambient?.set(on: $0, volume: $1) }
    c.onDone = { gtk_window_close(cast(w)) }
    onClose(w) {
        write(c.current)
        ambient?.set(on: false, volume: 0)
    }
    // the line between the scene and the options can be dragged: the scene takes what the options leave
    let split = gtk_paned_new(GTK_ORIENTATION_HORIZONTAL)!
    gtk_paned_set_start_child(cast(split), p.area)
    gtk_paned_set_end_child(cast(split), c.view)
    gtk_paned_set_resize_start_child(cast(split), 1)
    gtk_paned_set_resize_end_child(cast(split), 0)
    gtk_paned_set_shrink_start_child(cast(split), 0)
    gtk_paned_set_shrink_end_child(cast(split), 0)
    gtk_paned_set_wide_handle(cast(split), 1)
    gtk_paned_set_position(cast(split), 1180 - 340)
    gtk_window_set_child(cast(w), split)
    gtk_window_present(cast(w))
}
// GTK is not given our arguments: they are ours
exit(g_application_run(UnsafeMutableRawPointer(app).assumingMemoryBound(to: GApplication.self), 0, nil))
