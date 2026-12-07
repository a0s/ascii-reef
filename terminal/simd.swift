// A stand-in for Apple's `simd` module on Linux, built as a module named `simd`,
// so the engine's files compile unchanged. It provides what the engine calls; the
// vector types themselves (SIMD2/3/4<Float>) are in the Swift standard library.

// MARK: concrete overloads (the hot paths: keep them inlined)

@inlinable @inline(__always)
public func simd_dot(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
    a.x * b.x + a.y * b.y + a.z * b.z
}

@inlinable @inline(__always)
public func simd_dot(_ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
    a.x * b.x + a.y * b.y
}

@inlinable @inline(__always)
public func simd_dot(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> Float {
    a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w
}

@inlinable @inline(__always)
public func simd_length_squared(_ v: SIMD3<Float>) -> Float { simd_dot(v, v) }

@inlinable @inline(__always)
public func simd_length_squared(_ v: SIMD2<Float>) -> Float { simd_dot(v, v) }

@inlinable @inline(__always)
public func simd_length_squared(_ v: SIMD4<Float>) -> Float { simd_dot(v, v) }

@inlinable @inline(__always)
public func simd_length(_ v: SIMD3<Float>) -> Float { simd_dot(v, v).squareRoot() }

@inlinable @inline(__always)
public func simd_length(_ v: SIMD2<Float>) -> Float { simd_dot(v, v).squareRoot() }

@inlinable @inline(__always)
public func simd_length(_ v: SIMD4<Float>) -> Float { simd_dot(v, v).squareRoot() }

@inlinable @inline(__always)
public func simd_cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
    SIMD3<Float>(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

/// Element-wise clamp, as Apple's simd_clamp(x, min, max).
@inlinable @inline(__always)
public func simd_clamp(_ x: SIMD3<Float>, _ lo: SIMD3<Float>, _ hi: SIMD3<Float>) -> SIMD3<Float> {
    x.clamped(lowerBound: lo, upperBound: hi)
}

@inlinable @inline(__always)
public func simd_clamp(_ x: SIMD2<Float>, _ lo: SIMD2<Float>, _ hi: SIMD2<Float>) -> SIMD2<Float> {
    x.clamped(lowerBound: lo, upperBound: hi)
}

@inlinable @inline(__always)
public func simd_clamp(_ x: Float, _ lo: Float, _ hi: Float) -> Float {
    min(max(x, lo), hi)
}
