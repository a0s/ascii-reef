// The check of what a place's `Room` holds every body to.
import Foundation

/// What nothing may pass: wherever a ball is put, `contain` brings it out of the sand and of the clam, behind the
/// glass and under the surface of the tank, and no further past the open water's picture than the room's leeway,
/// seen from the side or from below;
/// and over the clam the highest solid there is its top.
func checkContain() {
    guard let layout = Layout(width: 1512, height: 982, charSize: 1) else { fatalError("no layout for 1512x982") }
    for kind in [SceneKind.reef, .aquarium, .forest, .surface] {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density)
        let room = scene.room
        var dice = RNG(11)
        for _ in 0..<2000 {
            let p = V3(dice.range(-8, 8), dice.range(-4, 6), dice.range(-6, 8)), r = dice.range(0, 0.4)
            let q = room.contain(p, radius: r)
            let floor = scene.place.seabed.height(q.x, q.z)
            var ok = q.y >= floor + r - 1e-4 && room.clear(q, radius: r * 0.999) == nil
            if room.enclosed {
                // where the sand or the clam leaves less water than the ball is high, they win
                let surface = V3(q.x, room.ceiling(q.z) - r, q.z)
                ok = ok && abs(q.x) <= room.halfWidth(q.z) - r + 1e-4
                    && (q.y <= surface.y + 1e-4 || floor + r > surface.y || room.clear(surface, radius: r) != nil)
            } else if room.fromBelow {
                // seen from below: no lower than the lowest height there, and no further past any side of the picture
                ok = ok && q.y >= (room.bottom(q.z) ?? q.y) + r - 1e-4 && abs(q.x) <= room.halfWidth(q.z) + Room.leeway - r + 1e-4
                    && q.z >= room.depth.lowerBound - Room.leeway + r - 1e-4 && q.z <= room.depth.upperBound + Room.leeway - r + 1e-4
            } else {
                ok = ok && q.z <= room.eye.z - 1 - r + 1e-4 && abs(q.x) <= room.halfWidth(q.z) + Room.leeway - r + 1e-4
            }
            expect(ok, "\(kind): \(p) of radius \(r) is held at \(q), past what nothing may pass")
        }
        if kind == .aquarium {
            let clam = room.landmarks(.block).last
            expect(clam.map { room.over($0.at.x, $0.at.z) > room.floor($0.at.x, $0.at.z) + 0.1 } ?? false,
                   "the aquarium's clam stands no higher than the sand under it")
        }
    }
}
