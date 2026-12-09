import Foundation

struct SwimBounds {
    var seabed: Seabed
    var halfW: Float  // half the width of the view at the anemone's depth
    var top: Float    // height of the top edge of the view there
    var eye: V3       // where the camera is
    var yLo: Float    // as low as the fish goes: its belly all but on the sand
    var zLo: Float
    var zHi: Float
    var home: Float   // half width of the anemone
    var homeZ: Float  // and half its depth
    /// How far down the fish swims: the bottom of its range as a share of
    /// the way up from the lowest it can go to the top of the range. 0 lets
    /// it go all the way down, 1 keeps it at the top.
    var lowest: Float = 0
    /// The crab, when there is one: the fish rides up over it.
    var crab: V3?
    /// any other crabs: it rides up over them too
    var moreCrabs: [V3] = []
    var crabClawsUp = false
    /// in a tank: how far to either side the glass is
    var wall: Float?
    /// the size of the fish next to the one of the reef: everything it keeps clear of by a body's length scales with it
    var scale: Float = 1
    /// in a tank: quiet places to hang in
    var nooks: [V3] = []
    /// open water with no floor in sight: how far below the eye the picture ends, at the depth of the scene's middle
    var deep: Float?

    /// As high as the fish can be at this depth and still be in view whole.
    func ceiling(_ z: Float) -> Float {
        if wall != nil { return top - 0.72 * scale }
        let k = max(eye.z - z, 1) / eye.z
        return max(eye.y + (top - eye.y) * k - 0.66, yLo + 0.45)
    }

    /// Pull a point back to where the whole fish is still in view: the
    /// nearer it comes, the less room there is.
    func fit(_ p: V3, side: Float = 0.9) -> V3 {
        if let w = wall {
            let xr = w - side * scale
            return V3(min(max(p.x, -xr), xr), min(max(p.y, bed(p.x, p.z)), ceiling(p.z)), min(max(p.z, zLo), zHi))
        }
        let k = max(eye.z - p.z, 1) / eye.z
        let xr = max(halfW * k - side, 0.3)
        return V3(min(max(p.x, -xr), xr), min(max(p.y, yLo), ceiling(p.z)), p.z)
    }

    /// As low as the fish goes at a place. Over the anemone that is higher:
    /// the arms get out of its way, the crown they grow from cannot.
    func bed(_ x: Float, _ z: Float) -> Float {
        var y = yLo + seabed.height(x, z) + max(0.55 - yLo, 0) * smooth(1.3, 0.5, seabed.spread(x, z))
        if let c = crab {
            let dx = x - c.x, dz = z - c.z
            y = max(y, c.y + 0.62 * scale * smooth(0.8, 0.3, (dx * dx + dz * dz).squareRoot()))
        }
        for c in moreCrabs {
            let dx = x - c.x, dz = z - c.z
            y = max(y, c.y + 0.62 * scale * smooth(0.8, 0.3, (dx * dx + dz * dz).squareRoot()))
        }
        return y
    }

    /// As low as `lowest` lets the fish swim at a place.
    func floor(_ x: Float, _ z: Float) -> Float { lerp(bed(x, z), ceiling(z), lowest) }

    /// Bring a point at the top of the range down to a height to swim at,
    /// anywhere from the bottom of the range up, for a random `u` in 0..<1.
    /// The two ends come up more often than the middle: the fish spends
    /// most of its time on the way from one height to another as it is.
    func level(_ p: V3, _ u: Float) -> V3 {
        let share = lerp(lowest, 1, 0.5 - 0.5 * cos(.pi * u))
        return V3(p.x, lerp(bed(p.x, p.z), p.y, share), p.z)
    }
}
