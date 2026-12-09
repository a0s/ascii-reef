import Foundation

/// Where the crab walks: the sand around the anemone, mostly behind it, and the crown its arms grow from.
struct CrabGround {
    var seabed: Seabed
    var halfW: Float
    var eye: V3
    var zBack: Float
    var zFront: Float
    var home: Float
    var homeZ: Float
    /// the feet of the sea fans
    var posts: [V3] = []
    /// set to keep the crab to a small patch around this place, for looking at it
    var stage: V3?
    /// in a tank: the places it goes between, and how much it likes each
    var haunts: [(at: V3, spread: Float, liking: Float)] = []
    /// things too big to climb over, and how far to keep from the middle of each
    var blocks: [(at: V3, r: Float)] = []

    func spread(_ x: Float, _ z: Float) -> Float { seabed.spread(x, z) }
    func height(_ x: Float, _ z: Float) -> Float { seabed.height(x, z) }

    /// How far to either side the whole crab is still in view at this depth.
    func reach(_ z: Float) -> Float {
        max(halfW * (eye.z - z) / eye.z - 0.42, 0.3)
    }
}
