import Foundation

/// One Galaxy Buds message.
///
/// Wire format: `SOM(0xFD) | header(2, LE) | id | payload | crc16(2, LE) | EOM(0xDD)`.
/// The header's low 10 bits are the length of `id + payload + crc`.
/// Bit 0x2000 marks a fragment; bit 0x1000 is a request/response flag whose
/// meaning is unclear in the reference code, so we keep it raw.
nonisolated struct BudsMessage: Equatable, Sendable {
    static let som: UInt8 = 0xFD
    static let eom: UInt8 = 0xDD

    var id: UInt8
    var payload: [UInt8]
    var typeBit = false
    var isFragment = false

    func encoded() -> [UInt8] {
        var header = UInt16(1 + payload.count + 2)
        if isFragment { header |= 0x2000 }
        if typeBit { header |= 0x1000 }
        let body = [id] + payload
        let crc = CRC16.xmodem(body)
        return [Self.som, UInt8(header & 0xFF), UInt8(header >> 8)]
            + body
            + [UInt8(crc & 0xFF), UInt8(crc >> 8), Self.eom]
    }
}

/// Turns a stream of RFCOMM bytes into messages. Skips garbage and bad checksums.
nonisolated struct FrameParser {
    private var buffer: [UInt8] = []

    mutating func feed(_ bytes: [UInt8]) -> [BudsMessage] {
        buffer += bytes
        var messages: [BudsMessage] = []

        while true {
            guard let start = buffer.firstIndex(of: BudsMessage.som) else {
                buffer.removeAll()
                break
            }
            if start > 0 { buffer.removeFirst(start) }
            guard buffer.count >= 3 else { break }

            let header = UInt16(buffer[1]) | UInt16(buffer[2]) << 8
            let size = Int(header & 0x3FF)
            guard size >= 3 else { buffer.removeFirst(); continue }

            let total = 3 + size + 1
            guard buffer.count >= total else { break }

            let body = Array(buffer[3..<(3 + size - 2)])
            let crc = UInt16(buffer[3 + size - 2]) | UInt16(buffer[3 + size - 1]) << 8
            guard buffer[total - 1] == BudsMessage.eom, CRC16.xmodem(body) == crc else {
                buffer.removeFirst()
                continue
            }

            messages.append(BudsMessage(
                id: body[0],
                payload: Array(body.dropFirst()),
                typeBit: header & 0x1000 != 0,
                isFragment: header & 0x2000 != 0
            ))
            buffer.removeFirst(total)
        }
        return messages
    }
}

nonisolated extension Array where Element == UInt8 {
    var hex: String { map { String(format: "%02X", $0) }.joined(separator: " ") }

    /// Parses "8E 01", "8e01" or "0x8E,0x01".
    init?(hex: String) {
        let cleaned = hex.lowercased()
            .replacingOccurrences(of: "0x", with: "")
            .filter { $0.isHexDigit }
        guard !cleaned.isEmpty, cleaned.count.isMultiple(of: 2) else { return nil }
        var bytes: [UInt8] = []
        var index = cleaned.startIndex
        while index < cleaned.endIndex {
            let next = cleaned.index(index, offsetBy: 2)
            guard let byte = UInt8(cleaned[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        self = bytes
    }
}
