// A jellyfish on its own, in open water:
//
//   reef-jelly       1-5: how many, [ and ]: shorter and longer tentacles, , and .: smaller and larger mouth arms,
//                    ; and ': lighter and heavier, - and =: smaller and larger, q: quit

import AppKit
import MetalKit

final class JellyView: MTKView, MTKViewDelegate {
    private var renderer: ReefRenderer?
    private var scene: ReefScene?
    private var last: CFTimeInterval = 0
    private var count = 1
    private var tentacles: Float = 1, scale: Float = 1, arms: Float = 1, weight: Float = 1

    override var acceptsFirstResponder: Bool { true }

    func start() {
        guard let device = device else { return }
        renderer = ReefRenderer(device: device, pixelFormat: colorPixelFormat)
        delegate = self
    }

    /// by where the key is, so it works in any keyboard layout
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 18, 19, 20, 21, 23: count = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5][event.keyCode] ?? 1
        case 33: tentacles = max(tentacles - 0.25, 0.25)
        case 30: tentacles = min(tentacles + 0.25, 4)
        case 43: arms = max(arms - 0.1, 0.1)
        case 47: arms = min(arms + 0.1, 3)
        case 41: weight = max(weight - 0.1, 0.2)
        case 39: weight = min(weight + 0.1, 2)
        case 27: scale = max(scale - 0.1, 0.3)
        case 24: scale = min(scale + 0.1, 2)
        case 12: NSApp.terminate(nil)
        default: super.keyDown(with: event)
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let renderer = renderer, let pass = currentRenderPassDescriptor, let drawable = currentDrawable else { return }
        let resized = renderer.layout(pixels: drawableSize, scale: window?.backingScaleFactor ?? 2)
        if resized || scene == nil || scene?.cols != renderer.cols || scene?.rows != renderer.rows {
            scene = ReefScene(cols: renderer.cols, rows: renderer.rows, cellAspect: renderer.cellAspect,
                              seed: 7, kind: .water)
        }
        guard let scene = scene else { return }
        let now = CACurrentMediaTime()
        let dt = last == 0 ? 1.0 / 60 : now - last
        last = now
        scene.jellyCount = count
        if scene.tentacles != tentacles { scene.tentacles = tentacles }
        if scene.jellyScale != scale { scene.jellyScale = scale }
        if scene.mouthArms != arms { scene.mouthArms = arms }
        if scene.jellyWeight != weight { scene.jellyWeight = weight }
        scene.hudText = String(format: "keys:  1 to 5  how many: %d    [ and ]  tentacles: %.0f%%    , and .  mouth arms: %.0f%%    ; and '  weight: %.0f%%    - and =  size: %.0f%%    q  quit",
                               count, tentacles * 100, arms * 100, weight * 100, scale * 100)
        scene.advance(Float(dt))
        scene.render()
        _ = renderer.draw(scene: scene, pass: pass, present: drawable)
    }
}

final class Closer: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let rect = NSRect(x: 0, y: 0, width: 1180, height: 720)
let window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .resizable, .miniaturizable],
                      backing: .buffered, defer: false)
window.title = "ASCII Reef: the jellyfish"
let view = JellyView(frame: rect, device: MTLCreateSystemDefaultDevice())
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
