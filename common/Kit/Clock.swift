#if !os(WASI)
import Foundation

extension Clock {
    /// The day outside now, by this computer's clock and time zone. The page has no `Date`: it gives the hour itself.
    static func now() -> Clock {
        let calendar = Calendar.current
        let date = Date()
        let t = calendar.dateComponents([.hour, .minute, .second], from: date)
        let minutes = Float(t.minute ?? 0) + Float(t.second ?? 0) / 60
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 172
        return Clock(hour: Float(t.hour ?? 12) + minutes / 60, day: day)
    }
}

/// What a front end that shows a scene live calls before each step: the scene's clock set from this computer's, when
/// it starts and once a minute after. Checks, tools and pictures keep the scene's own noon.
struct DayKeeper {
    private var last = -Double.infinity

    /// `t`: seconds on any clock that only goes forward.
    mutating func keep(_ scene: ReefScene, at t: Double) {
        guard t - last >= 60 || t < last else { return }
        scene.clock = .now()
        last = t
    }
}
#endif
