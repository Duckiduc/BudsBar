import Foundation

/// Message IDs used by Buds3 Pro. Values come from GalaxyBudsClient's `MsgIds` enum.
nonisolated enum MessageID {
    static let acknowledgement: UInt8 = 0x42        // buds → host: [acked id, applied payload…]
    static let statusUpdated: UInt8 = 0x60          // STATUS_UPDATED
    static let extendedStatusUpdated: UInt8 = 0x61  // EXTENDED_STATUS_UPDATED
    static let noiseControlsUpdate: UInt8 = 0x77    // NOISE_CONTROLS_UPDATE (buds → host)
    static let noiseControls: UInt8 = 0x78          // NOISE_CONTROLS (set mode)
    static let equalizer: UInt8 = 0x86              // EQUALIZER
    static let lightingSync: UInt8 = 0x8E           // lights on/off: buds report 01/00; host can only send 00 (off)
    static let findMyEarbudsStart: UInt8 = 0xA0     // beeps + light show
    static let findMyEarbudsStop: UInt8 = 0xA1
    static let lockTouchpad: UInt8 = 0x90           // touch flags + light style + quick launch

    static func name(_ id: UInt8) -> String {
        switch id {
        case acknowledgement: "ACK"
        case statusUpdated: "STATUS"
        case extendedStatusUpdated: "EXT_STATUS"
        case noiseControlsUpdate: "NOISE_UPDATE"
        case noiseControls: "NOISE_CONTROLS"
        case equalizer: "EQUALIZER"
        case lightingSync: "LIGHTING"
        case lockTouchpad: "EARBUDS_CONTROL"
        case findMyEarbudsStart: "FIND_START"
        case findMyEarbudsStop: "FIND_STOP"
        default: String(format: "0x%02X", id)
        }
    }
}
