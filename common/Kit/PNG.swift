/// A picture as a PNG file, in plain Swift: the rows as they are in stored deflate blocks, with no compression, so no
/// zlib is needed wherever it is made.
enum PNG {
    /// `pixels`: 0xAARRGGBB, row by row, as `Raster` draws them; the file is RGB.
    static func bytes(width: Int, height: Int, pixels: [UInt32]) -> [UInt8] {
        var raw = [UInt8]()
        raw.reserveCapacity(height * (width * 3 + 1))
        for y in 0..<height {
            raw.append(0)
            for x in 0..<width {
                let p = pixels[y * width + x]
                raw += [UInt8(p >> 16 & 255), UInt8(p >> 8 & 255), UInt8(p & 255)]
            }
        }
        var z: [UInt8] = [0x78, 0x01]
        var at = 0
        repeat {
            let n = min(raw.count - at, 65535)
            z.append(at + n == raw.count ? 1 : 0)
            z += [UInt8(n & 255), UInt8(n >> 8), UInt8(~n & 255), UInt8(~n >> 8 & 255)]
            z += raw[at..<at + n]
            at += n
        } while at < raw.count
        var a: UInt32 = 1, b: UInt32 = 0
        for byte in raw {
            a = (a + UInt32(byte)) % 65521
            b = (b + a) % 65521
        }
        z += bigEndian(b << 16 | a)
        var out: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        out += chunk("IHDR", bigEndian(UInt32(width)) + bigEndian(UInt32(height)) + [8, 2, 0, 0, 0])
        out += chunk("IDAT", z)
        out += chunk("IEND", [])
        return out
    }

    private static func bigEndian(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24), UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)] }

    private static let table: [UInt32] = (0..<256).map { n in
        var c = UInt32(n)
        for _ in 0..<8 { c = c & 1 != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }

    private static func chunk(_ type: String, _ body: [UInt8]) -> [UInt8] {
        let typed = Array(type.utf8) + body
        var c: UInt32 = 0xFFFF_FFFF
        for byte in typed { c = table[Int((c ^ UInt32(byte)) & 255)] ^ (c >> 8) }
        return bigEndian(UInt32(body.count)) + typed + bigEndian(c ^ 0xFFFF_FFFF)
    }
}
