#if !os(WASI)
import Foundation

extension Clock {
    /// The day outside now, by this computer's clock and time zone. The page has no `Date`: it gives the hour itself.
    static func now(holiday: Holiday = .auto) -> Clock {
        let calendar = Calendar.current
        let date = Date()
        let t = calendar.dateComponents([.month, .day, .hour, .minute, .second], from: date)
        let minutes = Float(t.minute ?? 0) + Float(t.second ?? 0) / 60
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 172
        return Clock(hour: Float(t.hour ?? 12) + minutes / 60, day: day,
                     month: t.month ?? 0, dayOfMonth: t.day ?? 0, holiday: holiday)
    }
}

/// What a front end that shows a scene live calls before each step: the scene's clock set from this computer's, when
/// it starts and once a minute after. Checks, tools and pictures keep the scene's own noon.
struct DayKeeper {
    private var last = -Double.infinity
    private weak var lastScene: ReefScene?
    private var lastHoliday: Holiday?

    /// `t`: seconds on any clock that only goes forward. Returns true if the scene's clock was refreshed.
    @discardableResult
    mutating func keep(_ scene: ReefScene, at t: Double, holiday: Holiday? = nil) -> Bool {
        let h = holiday ?? scene.clock.holiday
        guard scene !== lastScene || h != lastHoliday || t - last >= 60 || t < last else { return false }
        scene.clock = .now(holiday: h)
        last = t
        lastScene = scene
        lastHoliday = h
        return true
    }
}
#endif
