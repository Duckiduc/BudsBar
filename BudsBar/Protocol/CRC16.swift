import Foundation

/// CRC-16/XMODEM (poly 0x1021, init 0, no reflection), as used by Galaxy Buds frames.
nonisolated enum CRC16 {
    static func xmodem<S: Sequence>(_ bytes: S) -> UInt16 where S.Element == UInt8 {
        var crc: UInt16 = 0
        for byte in bytes {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 {
                crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1
            }
        }
        return crc
    }
}
