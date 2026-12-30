import simd

extension SIMD4 {
    var xyz: SIMD3<Scalar> {SIMD3(x, y, z)}
}
