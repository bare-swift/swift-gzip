// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Deflate
import Gzip
import Testing

/// RFC-0056 D10: decoding with an output limit (S7).
@Suite("Output limit")
struct OutputLimitTests {
    /// 8 MiB of zeros, which gzip squeezes into about 8 KB.
    static let bomb: Bytes = Gzip.encode(Bytes(ContiguousArray(repeating: 0, count: 8 * 1024 * 1024)))

    @Test("a small input that expands past the limit throws")
    func bombThrows() {
        #expect(Self.bomb.count < 64 * 1024)
        #expect(throws: GzipError.malformedDeflate(.outputTooLarge)) {
            try Gzip.decode(Self.bomb, maxOutput: 1024 * 1024)
        }
        var decoder = Gzip.Streaming.Decoder(maxOutput: 1024 * 1024)
        decoder.update(Self.bomb)
        #expect(throws: GzipError.malformedDeflate(.outputTooLarge)) { try decoder.finish() }
    }

    @Test("output at or under the limit decodes, and matches decode without one")
    func underLimit() throws(GzipError) {
        let plain = Bytes(Array("hello, bounded world. ".utf8) + Array(repeating: 0x41, count: 5000))
        let wire = Gzip.encode(plain)
        #expect(try Gzip.decode(wire, maxOutput: plain.count) == plain)
        #expect(try Gzip.decode(wire, maxOutput: plain.count + 1) == Gzip.decode(wire))
        var decoder = Gzip.Streaming.Decoder(maxOutput: plain.count)
        decoder.update(wire)
        #expect(try decoder.finish() == plain)
        #expect(throws: GzipError.malformedDeflate(.outputTooLarge)) {
            try Gzip.decode(wire, maxOutput: plain.count - 1)
        }
    }

    @Test("the other checks still run with a limit")
    func checksStillRun() {
        var wire = Gzip.encode(Bytes(Array("abc".utf8))).storage
        wire[wire.count - 8] ^= 0xFF  // CRC32
        #expect(throws: GzipError.crc32Mismatch) { try Gzip.decode(Bytes(wire), maxOutput: 100) }
        #expect(throws: GzipError.badMagic) { try Gzip.decode(Bytes(Array(repeating: 0, count: 20)), maxOutput: 100) }
    }
}
