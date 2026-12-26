import Foundation

nonisolated enum NoiseMode: UInt8, CaseIterable, Identifiable, Sendable {
    case off = 0
    case anc = 1
    case ambient = 2
    case adaptive = 3

    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .off: "Off"
        case .anc: "ANC"
        case .ambient: "Ambient"
        case .adaptive: "Adaptive"
        }
    }
    var symbol: String {
        switch self {
        case .off: "earbuds"
        case .anc: "ear.badge.waveform"
        case .ambient: "waveform"
        case .adaptive: "sparkles"
        }
    }
}


/// Blade light style. The lights only show when triggered (pinch and hold both buds
/// out of the case, case open/close, pairing). Values confirmed on hardware.
nonisolated enum LightStyle: UInt8, CaseIterable, Identifiable, Sendable {
    case steady = 1
    case blinking = 2
    case fade = 3

    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .blinking: "Blinking"
        case .fade: "Fade"
        case .steady: "Steady"
        }
    }
}

nonisolated enum EqualizerPreset: Int, CaseIterable, Identifiable, Sendable {
    case off = -1, bassBoost, soft, dynamic, clear, trebleBoost

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .off: "Off"
        case .bassBoost: "Bass boost"
        case .soft: "Soft"
        case .dynamic: "Dynamic"
        case .clear: "Clear"
        case .trebleBoost: "Treble boost"
        }
    }
}

/// Touch control switches. Layout worked out by testing on real buds.
nonisolated struct TouchSettings: Equatable, Sendable {
    var touchControls = true      // master switch; false = touch locked
    var pinch = true
    var doublePinch = true
    var triplePinch = true
    var pinchAndHold = true
    var callsPinch = true
    var callsPinchAndHold = true
    var swipe = true

    /// From extended status byte 10.
    init(flags b: UInt8) {
        pinchAndHold = b & 0x01 != 0
        triplePinch = b & 0x02 != 0
        doublePinch = b & 0x04 != 0
        pinch = b & 0x08 != 0
        callsPinch = b & 0x10 != 0
        callsPinchAndHold = b & 0x20 != 0
        swipe = b & 0x40 != 0
        touchControls = b & 0x80 != 0
    }

    /// From the 0x90 message, one byte per switch.
    init(bytes b: [UInt8]) {
        touchControls = b[0] == 1
        pinch = b[1] == 1
        doublePinch = b[2] == 1
        triplePinch = b[3] == 1
        pinchAndHold = b[4] == 1
        callsPinch = b[5] == 1
        callsPinchAndHold = b[6] == 1
        swipe = b[7] == 1
    }
}

nonisolated struct BudsState: Equatable, Sendable {
    var batteryLeft: Int?
    var batteryRight: Int?
    var batteryCase: Int?
    var chargingLeft = false
    var chargingRight = false
    var chargingCase = false
    var placementLeft: UInt8?
    var placementRight: UInt8?
    var noiseMode: NoiseMode?
    var equalizer: EqualizerPreset?
    var touch: TouchSettings?
    /// Blade light setting, reported by the buds in the 0x90 message.
    var lighting: UInt8?
    /// Whether the blade lights are currently on (reported via 0x8E when toggled).
    var lightsOn: Bool?
    /// "Quick launch" setting that shares the 0x90 message with lighting.
    var quickLaunch: UInt8?

    var touchpadLocked: Bool? { touch.map { !$0.touchControls } }

    var wearingLeft: Bool { placementLeft == 1 }
    var wearingRight: Bool { placementRight == 1 }

    /// Applies a message from the buds. Returns false when the message isn't a status message.
    @discardableResult
    mutating func apply(_ message: BudsMessage) -> Bool {
        let p = message.payload
        switch message.id {
        case MessageID.statusUpdated where p.count >= 7:
            batteryLeft = Self.battery(p[1])
            batteryRight = Self.battery(p[2])
            setPlacement(p[5])
            setCaseBattery(p[6])
            if p.count >= 8 { setCharging(p[7]) }
            return true

        case MessageID.extendedStatusUpdated where p.count >= 13:
            batteryLeft = Self.battery(p[2])
            batteryRight = Self.battery(p[3])
            setPlacement(p[6])
            setCaseBattery(p[7])
            equalizer = p[9] == 0 ? .off : EqualizerPreset(rawValue: Int(p[9]) - 1)
            touch = TouchSettings(flags: p[10])
            noiseMode = NoiseMode(rawValue: p[12])
            if p.count >= 43 { setCharging(p[42]) }
            // Tail: ..., quickLaunch, sirenDetect, adaptSound, version(3). Only a fallback
            // until the buds send the 0x90 message, which is the reliable source.
            if quickLaunch == nil, p.count >= 51 { quickLaunch = p[p.count - 6] }
            return true

        case MessageID.lockTouchpad where p.count >= 10:
            applyEarbudsControl(p)
            return true

        case MessageID.lightingSync where !message.typeBit && p.count >= 1:
            // Sent by the buds when the lights are switched on (1) or off (0).
            lightsOn = p[0] != 0
            return true

        case MessageID.acknowledgement where p.count >= 11 && p[0] == MessageID.lockTouchpad:
            // The buds acknowledge 0x90 with the values they actually applied.
            applyEarbudsControl(Array(p.dropFirst()))
            return true

        case MessageID.noiseControlsUpdate, MessageID.noiseControls:
            if let first = p.first { noiseMode = NoiseMode(rawValue: first) }
            return true

        default:
            return false
        }
    }

    /// 8 touch flags, light style, quick launch.
    private mutating func applyEarbudsControl(_ p: [UInt8]) {
        touch = TouchSettings(bytes: Array(p[0..<8]))
        lighting = p[8]
        quickLaunch = p[9]
    }

    private static func battery(_ value: UInt8) -> Int? {
        value <= 100 ? Int(value) : nil
    }

    /// The case reports 0 when it can't measure (e.g. lid closed with the buds out).
    /// Keep the last real reading instead of showing 0%.
    private mutating func setCaseBattery(_ value: UInt8) {
        guard value > 0, let level = Self.battery(value) else { return }
        batteryCase = level
    }

    private mutating func setPlacement(_ byte: UInt8) {
        placementLeft = byte >> 4
        placementRight = byte & 0x0F
    }

    private mutating func setCharging(_ byte: UInt8) {
        chargingLeft = byte & 0x10 != 0
        chargingRight = byte & 0x04 != 0
        chargingCase = byte & 0x01 != 0
    }
}
