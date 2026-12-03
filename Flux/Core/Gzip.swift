import Foundation
import Compression

/// Minimal gunzip for Telegram .tgs stickers (gzip-wrapped Lottie JSON).
/// Apple's COMPRESSION_ZLIB is raw DEFLATE, so the gzip header and trailer are stripped by hand.
enum Gzip {
    static func decompress(_ input: Data) -> Data? {
        let data = [UInt8](input)
        guard data.count > 18, data[0] == 0x1F, data[1] == 0x8B, data[2] == 8 else { return nil }
        let flags = data[3]
        var index = 10
        if flags & 0x04 != 0 {
            guard index + 2 <= data.count else { return nil }
            let extra = Int(data[index]) | (Int(data[index + 1]) << 8)
            index += 2 + extra
        }
        if flags & 0x08 != 0 {
            while index < data.count && data[index] != 0 { index += 1 }
            index += 1
        }
        if flags & 0x10 != 0 {
            while index < data.count && data[index] != 0 { index += 1 }
            index += 1
        }
        if flags & 0x02 != 0 { index += 2 }
        let end = data.count - 8
        guard index < end else { return nil }

        let n = data.count
        let expected = Int(data[n - 4]) | (Int(data[n - 3]) << 8) | (Int(data[n - 2]) << 16) | (Int(data[n - 1]) << 24)
        guard expected > 0 else { return nil }

        let source = Array(data[index..<end])
        var output = [UInt8](repeating: 0, count: expected)
        let written = output.withUnsafeMutableBufferPointer { dst -> Int in
            source.withUnsafeBufferPointer { src -> Int in
                guard let d = dst.baseAddress, let s = src.baseAddress else { return 0 }
                return compression_decode_buffer(d, expected, s, source.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { return nil }
        return Data(output.prefix(written))
    }
}
