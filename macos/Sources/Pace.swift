import AppKit
import QuartzCore

/// Calls `frame` as often as the display a view is on draws: through the view's display link on macOS 14 and
/// later, by a timer at the display's top rate before that.
final class DisplayPace: NSObject {
    private weak var view: NSView?
    private let frame: () -> Void
    private var link: AnyObject?
    private var timer: Timer?

    init(view: NSView, frame: @escaping () -> Void) {
        self.view = view
        self.frame = frame
    }

    /// frames a second the display shows at most: 120 on a ProMotion screen
    var hz: Double {
        Double(view?.window?.screen?.maximumFramesPerSecond ?? NSScreen.main?.maximumFramesPerSecond ?? 60)
    }

    func start() {
        guard link == nil, timer == nil, let view = view else { return }
        if #available(macOS 14.0, *) {
            let l = view.displayLink(target: self, selector: #selector(step))
            // the link follows the view from one display to another: up to the fastest of them
            let top = Float(NSScreen.screens.map(\.maximumFramesPerSecond).max() ?? 60)
            l.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, top), maximum: top, preferred: top)
            l.add(to: .main, forMode: .common)
            link = l
        } else {
            let t = Timer(timeInterval: 1 / hz, repeats: true) { [weak self] _ in self?.frame() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
    }

    /// The link holds this object until it is stopped.
    func stop() {
        if #available(macOS 14.0, *) { (link as? CADisplayLink)?.invalidate() }
        link = nil
        timer?.invalidate()
        timer = nil
    }

    @objc private func step(_ link: AnyObject) { frame() }
}
