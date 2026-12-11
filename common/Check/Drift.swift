// The OLED drift: the eye's slow flight changes nothing at 0, goes about as far as asked at the middle of each place,
// keeps the picture inside what the place built, and changes nobody's doings.
import Foundation
#if canImport(simd)
import simd
#endif

/// The most the middle of each place moved, across and up and down, in columns, at a drift of 10 over an hour.
func checkFlight() -> [(kind: SceneKind, across: Float, up: Float, down: Float)] {
    guard let layout = Layout(width: 1280, height: 800, charSize: 1) else { fatalError("no layout for 1280x800") }
    // what lies between 0 and 0.5 goes to the nearer of them, and the rest to a tenth within 0...10, wherever it is read
    let d = Preferences.drift
    expect([0.2, 0.3, 2.34, 12, -3].map(d.snap) == [0, 0.5, 2.3, 10, 0] && d.move(from: 0, towards: 0.1) == 0.5
           && d.move(from: 0.5, towards: 0.4) == 0 && d.move(from: 0.5, towards: 0.6) == 0.6,
           "the OLED drift does not stop at 0, then 0.5 to 10 in tenths")
    expect(SettingsFile.parse("oledDrift = 0.3").values.oledDrift == 0.5 && SettingsFile.parse("oledDrift = 0.2").values.oledDrift == 0,
           "the settings file does not read the OLED drift as the slider stops")
    expect(d.shows(0) == "Off" && d.shows(2.3) == "2.3 characters", "the OLED drift reads \(d.shows(0)), \(d.shows(2.3))")
    let asked: Float = 10
    var out: [(SceneKind, Float, Float, Float)] = []
    for kind in SceneKind.shown {
        func make(_ drift: Float) -> ReefScene {
            let s = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density, first: withoutAdded)
            var o = kind.defaults
            o.leaveOutAdded()
            o.fish = true
            o.fishCount = 3
            o.apply(to: s)
            s.drift = drift
            return s
        }
        let still = make(0), plain = make(0), far = make(asked)
        plain.place.flight = Flight()
        let room = still.room
        // what the picture is about: the anemone, half way back in the tank, the middle of the kelp
        let mid: V3
        switch kind {
        case .aquarium: mid = V3(0, room.eye.y, ((room.tank?.depth.lowerBound ?? 0) + (room.tank?.depth.upperBound ?? 0)) / 2)
        case .forest: mid = V3(0, room.eye.y, -1)
        case .surface:
            // the middle of the room, a quarter of the way up through the water the animals have: what the eye looks at
            let low = room.bottom(0) ?? room.eye.y
            mid = V3(0, low + 0.25 * (room.ceiling(0) - low), (room.depth.lowerBound + room.depth.upperBound) / 2)
        default: mid = V3(0, 0.2, 0)
        }
        var most = (across: Float(0), up: Float(0), down: Float(0))
        var inside = true
        // the reef's eye at rest is itself not far over some of the dunes in front of it
        var rest = Float.greatestFiniteMagnitude
        if kind == .reef {
            for t in stride(from: Float(0), to: 3600, by: 2) {
                still.place.look(t)
                rest = min(rest, overDunes(still.cam, room))
            }
        }
        for t in stride(from: Float(0), to: 3600, by: 0.5) {
            for s in [still, plain, far] { s.place.look(t) }
            let a = still.cam, b = far.cam
            if a.pos != plain.cam.pos || a.cx != plain.cam.cx || a.cy != plain.cam.cy {
                expect(false, "\(kind): at a drift of 0 the eye is not where it was at \(t) s")
                break
            }
            let p = a.project(mid), q = b.project(mid)
            most.across = max(most.across, abs(q.x - p.x))
            // a row is as tall as two columns are wide
            let dy = (p.y - q.y) * a.aspect
            most.up = max(most.up, dy)
            most.down = max(most.down, -dy)
            inside = inside && keepsInside(kind, b, room, cols: layout.cols, rows: layout.rows, over: min(rest, 0.06) - 0.02)
        }
        expect(inside, "\(kind): at a drift of \(asked) the picture goes past what the place built")
        expect(most.across > 0.75 * asked && most.across < asked + 0.05,
               "\(kind): at a drift of \(asked) the middle goes \(most.across) columns across")
        expect(max(most.up, most.down) > 0.4 * asked && max(most.up, most.down) < asked + 0.05,
               "\(kind): at a drift of \(asked) the middle goes \(most.up) columns up and \(most.down) down")
        for s in [still, plain, far] { s.place.look(s.time) }

        for _ in 0..<240 {
            still.advance(1 / 30)
            far.advance(1 / 30)
        }
        expect(still.place.movers.map(\.pos) == far.place.movers.map(\.pos), "\(kind): the drift changes what the animals do")
        out.append((kind, most.across, most.up, most.down))
    }
    return out
}

/// Whether what `eye` sees stays within what the place built: in the tank, the floor and the back glass seen past the
/// ends of the front glass within the shade worked out for it; in the forest, the kelp's leaves begin under the picture
/// and its tops go on over it; under the surface there is no end to it; on the reef, the eye stays `over` the dunes in
/// front of it.
private func keepsInside(_ kind: SceneKind, _ eye: Camera, _ room: Room, cols: Int, rows: Int, over: Float) -> Bool {
    let k = 1 / (eye.focal * eye.aspect)
    switch kind {
    case .aquarium:
        guard let tank = room.tank else { return false }
        let away = room.eye.z - tank.depth.upperBound, back = eye.pos.z - tank.depth.lowerBound
        let seen = tank.side * (room.eye.z - tank.depth.lowerBound) / away + 0.4
        return [Float(0), Float(cols)].allSatisfy { abs(eye.pos.x + ($0 - eye.cx) * k * back) <= seen + 1e-3 }
    case .forest:
        return [Float(-3.4), -1, 1.5].allSatisfy { z in
            let d = eye.pos.z - z
            let low = eye.pos.y - (Float(rows) - eye.cy) * d / eye.focal, high = eye.pos.y + eye.cy * d / eye.focal
            return low >= (room.bottom(z) ?? low) - 0.3 && high <= room.ceiling(z) + 0.5
        }
    case .surface:
        // the surface goes on past every edge of the picture
        return true
    default:
        return overDunes(eye, room) > over
    }
}

/// How far the eye is over the highest sand in front of it.
private func overDunes(_ eye: Camera, _ room: Room) -> Float {
    var highest = -Float.greatestFiniteMagnitude
    for z in stride(from: eye.pos.z - 3.5, to: eye.pos.z - 0.5, by: 0.1) {
        for x in stride(from: eye.pos.x - 1, through: eye.pos.x + 1, by: 0.1) { highest = max(highest, room.sand(x, z)) }
    }
    return eye.pos.y - highest
}
