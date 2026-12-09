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
#endif
