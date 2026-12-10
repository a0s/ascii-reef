// The check that each place's `Room` says what its `SwimBounds` and `CrabGround` tell the three animals today, so that
// they can be moved onto the room one at a time without a change anyone could see.
import Foundation

/// At points all over each scene: the crab's reach and the anemone it keeps round, the posts, blocks, haunts, stage
/// and starts of the floor, the fish's ceiling, the width it keeps in and its nooks, and the jellyfish's lowest,
/// highest, widest and depths, worked out from the room, are what the place's own bounds give, the clam's top added to
/// the jellyfish's lowest. Returns how many numbers were compared.
func checkRoomBridge() -> Int {
    guard let layout = Layout(width: 1512, height: 982, charSize: 1) else { fatalError("no layout for 1512x982") }
    var compared = 0
    func same(_ a: Float, _ b: Float, _ what: @autoclosure () -> String) {
        compared += 1
        expect(abs(a - b) <= 1e-4 * max(1, abs(a)) || (a > 1e30 && b > 1e30), "\(what()): \(a) from the room, \(b) from the bounds")
    }
    for kind in SceneKind.allCases {
        let scene = ReefScene(cols: layout.cols, rows: layout.rows, cellAspect: layout.cellAspect, seed: 7, kind: kind,
                              density: layout.density)
        let place = scene.place, room = scene.room, b = place.bounds, g = place.ground
        let shelter = room.landmarks(.shelter).first
        func depths(_ r: ClosedRange<Float>) -> [Float] { (0...8).map { r.lowerBound + (r.upperBound - r.lowerBound) * Float($0) / 8 } }
        let xs = stride(from: Float(-3), through: 3, by: 0.25)

        // the floor and what is on it
        expect(room.landmarks(.start(.water)).map(\.at) == [place.fishStart], "\(kind): the fish start elsewhere in the room")
        if room.hasFloor {
            expect(room.landmarks(.start(.floor)).map(\.at) == [place.crabStart], "\(kind): the crab starts elsewhere in the room")
            for z in depths(room.floorDepth) {
                same(max(room.walkWidth(z) - 0.42, 0.3), g.reach(z), "\(kind): the crab's reach at z \(z)")
                for x in xs { same(shelter?.spread(x, z) ?? .greatestFiniteMagnitude, g.spread(x, z), "\(kind): the spread at \(x), \(z)") }
            }
            expect(room.landmarks(.post).map(\.at) == g.posts, "\(kind): the posts of the room are not the crab's")
            let blocks = room.landmarks(.block)
            expect(blocks.map(\.at) == g.blocks.map(\.at) && blocks.map(\.across.x) == g.blocks.map(\.r),
                   "\(kind): the blocks of the room are not the crab's")
            let haunts = room.landmarks(.haunt)
            expect(haunts.map(\.at) == g.haunts.map(\.at) && haunts.map(\.across.x) == g.haunts.map(\.spread)
                   && haunts.map(\.liking) == g.haunts.map(\.liking), "\(kind): the haunts of the room are not the crab's")
            expect(room.landmarks(.stage).map(\.at) == (g.stage.map { [$0] } ?? []), "\(kind): the stage of the room is not the crab's")
        }
        if let s = shelter {
            same(s.across.x, b.home, "\(kind): the anemone's width")
            same(s.across.y, b.homeZ, "\(kind): the anemone's depth")
        }

        // the fish, of the usual size here
        let scale = place.scale, size = 1.2 * scale
        expect(room.landmarks(.nook).map(\.at) == b.nooks, "\(kind): the nooks of the room are not the fish's")
        for z in depths(room.depth) {
            if room.enclosed {
                same(room.ceiling(z) - 0.72 * scale, b.ceiling(z), "\(kind): the fish's ceiling at z \(z)")
                same(room.halfWidth(z) - 0.75 * size, b.fit(V3(100, 0, z)).x, "\(kind): the fish's width at z \(z)")
            } else {
                // its own margin over the floor is the fish's, not the room's
                if room.ceiling(z) - 0.66 >= b.yLo + 0.45 { same(room.ceiling(z) - 0.66, b.ceiling(z), "\(kind): the fish's ceiling at z \(z)") }
                same(max(room.halfWidth(z) - 0.75 * size, 0.3), b.fit(V3(100, 0, z)).x, "\(kind): the fish's width at z \(z)")
            }
        }

        // the jellyfish, at three sizes: what it now works out from the room is what the place's bounds gave it
        guard let jelly = scene.troupe(Jellyfish.species.key)?.animals.first as? Jellyfish else { continue }
        for s in [Float(0.2), 0.7, 1.6] {
            jelly.size = s
            let range = jelly.depth()
            let depth = b.wall != nil ? b.zLo...b.zHi : (b.zLo - 1.6)...(b.zHi + 0.3)
            same(depth.lowerBound, range.lowerBound, "\(kind): the jellyfish's depths")
            same(depth.upperBound, range.upperBound, "\(kind): the jellyfish's depths")
            for z in depths(room.depth) {
                let k = max(b.eye.z - z, 1) / b.eye.z
                let high = b.wall != nil ? b.top - 0.45 * s : b.eye.y + (b.top - b.eye.y) * k - 0.4 * s
                same(high, jelly.high(z), "\(kind): the jellyfish's highest at z \(z), size \(s)")
                let side = b.wall.map { max($0 - 0.6 * s, 0.1) } ?? max(b.halfW * max(b.eye.z - z, 1) / b.eye.z - 0.6 * s, 0.3)
                same(side, jelly.side(z), "\(kind): the jellyfish's widest at z \(z)")
                for x in xs {
                    let hang = 0.3 * s + 0.35 * max(0.5 * s * jelly.tentacleScale, 0.35 * s * jelly.armScale)
                    // and over the clam, which the bounds never knew
                    var floor = max(b.seabed.height(x, z), room.over(x, z))
                    if !b.seabed.bare {
                        let behind = smooth(1.75, 1.25, abs(x) / (b.home * k)) * (z < 0 ? 1 : 0)
                        let over = max(smooth(1.7, 0.7, b.seabed.spread(x, z)), behind)
                        floor = max(floor, lerp(floor, b.eye.y + (1.2 - b.eye.y) * max(k, 1), over))
                    }
                    if let d = b.deep { floor = max(floor, b.eye.y - d * max(b.eye.z - z, 1) / b.eye.z) }
                    same(min(floor + hang, high - 0.2), jelly.low(x, z), "\(kind): the jellyfish's lowest at \(x), \(z), size \(s)")
                }
            }
        }
    }
    return compared
}

/// What nothing may pass: wherever a ball is put, `contain` brings it out of the sand and of the clam, behind the
/// glass and under the surface of the tank, and no further past the open water's picture than the room's leeway;
/// and over the clam the highest solid there is its top.
func checkContain() {
    guard let layout = Layout(width: 1512, height: 982, charSize: 1) else { fatalError("no layout for 1512x982") }
    for kind in [SceneKind.reef, .aquarium, .forest] {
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
