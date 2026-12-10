// One animal alone, close up, in a window: `make creature NAME=<key>` (`make crab`, `make jelly`).
//
//   reef-creature KEY      1-9: how many, - and =: smaller and larger, then a pair of keys for each of its sliders
//                          and one for each of its choices, as the status line says; r: start over, q: quit

import AppKit
import MetalKit

final class StandView: MTKView, MTKViewDelegate {
    private var renderer: ReefRenderer?
    private var scene: ReefScene?
    private var last: CFTimeInterval = 0
    var stand: Stand!

    override var acceptsFirstResponder: Bool { true }

    func start() {
        guard let device = device else { return }
        renderer = ReefRenderer(device: device, pixelFormat: colorPixelFormat)
        delegate = self
    }

    override func keyDown(with event: NSEvent) {
        guard let c = event.charactersIgnoringModifiers?.first else { return super.keyDown(with: event) }
        if c == "q" { NSApp.terminate(nil) }
        if c == "r" { scene = nil; return }
        if !stand.press(c) { super.keyDown(with: event) }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let renderer = renderer, let pass = currentRenderPassDescriptor, let drawable = currentDrawable else { return }
        let resized = renderer.layout(pixels: drawableSize, scale: window?.backingScaleFactor ?? 2)
        if resized || scene == nil || scene?.cols != renderer.cols || scene?.rows != renderer.rows {
            scene = ReefScene(cols: renderer.cols, rows: renderer.rows, cellAspect: renderer.cellAspect, seed: 7, kind: stand.kind)
            last = 0
        }
        guard let scene = scene else { return }
        let now = CACurrentMediaTime()
        let dt = last == 0 ? 1.0 / 60 : now - last
        last = now
        stand.cast.apply(to: scene)
        scene.hudText = stand.help + "  [r] start over  [q] quit"
        scene.advance(Float(dt))
        scene.render()
        _ = renderer.draw(scene: scene, pass: pass, present: drawable)
    }
}

final class Closer: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
}

let key = CommandLine.arguments.dropFirst().first ?? ""
guard let stand = Stand(key: key) else {
    let keys = Creatures.all.map { $0.species.key }.joined(separator: ", ")
    FileHandle.standardError.write("usage: reef-creature KEY, one of \(keys)\n".data(using: .utf8)!)
    exit(2)
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let rect = NSRect(x: 0, y: 0, width: 1180, height: 720)
let window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .resizable, .miniaturizable],
                      backing: .buffered, defer: false)
window.title = "ASCII Reef: the \(stand.species.name)"
let view = StandView(frame: rect, device: MTLCreateSystemDefaultDevice())
view.stand = stand
view.colorPixelFormat = .bgra8Unorm
view.preferredFramesPerSecond = 30
view.start()
window.contentView = view
let closer = Closer()
window.delegate = closer
window.center()
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(view)
app.activate(ignoringOtherApps: true)
app.run()
