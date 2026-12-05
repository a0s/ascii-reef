// Linux Swift provides SIMD3, but not Apple's simd module. These are the
// five vector operations used by the shared simulation.
public typealias Float3 = SIMD3<Float>

@inlinable public func simd_dot(_ a: Float3, _ b: Float3) -> Float {
    (a * b).sum()
}

@inlinable public func simd_length_squared(_ a: Float3) -> Float {
    simd_dot(a, a)
}

@inlinable public func simd_length(_ a: Float3) -> Float {
    simd_length_squared(a).squareRoot()
}

@inlinable public func simd_cross(_ a: Float3, _ b: Float3) -> Float3 {
    Float3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

@inlinable public func simd_clamp(_ a: Float3, _ low: Float3, _ high: Float3) -> Float3 {
    a.clamped(lowerBound: low, upperBound: high)
}
