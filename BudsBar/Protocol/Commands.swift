import Foundation

/// Builders for messages sent to the buds.
nonisolated enum Commands {
    static func setNoiseMode(_ mode: NoiseMode) -> BudsMessage {
        BudsMessage(id: MessageID.noiseControls, payload: [mode.rawValue])
    }

    static func setEqualizer(_ preset: EqualizerPreset) -> BudsMessage {
        let value: UInt8 = preset == .off ? 0 : UInt8(preset.rawValue + 1)
        return BudsMessage(id: MessageID.equalizer, payload: [value])
    }

    /// Touch controls + blade light style + quick launch share one message (0x90).
    /// Same 10-byte layout the buds use when they report it: 8 touch flags, light style, quick launch.
    /// (The Buds3 Pro also acknowledges a 12-byte variant, but ignores the light value in it.)
    static func earbudsControl(touch t: TouchSettings, lighting: UInt8, quickLaunch: UInt8) -> BudsMessage {
        func b(_ v: Bool) -> UInt8 { v ? 1 : 0 }
        return BudsMessage(id: MessageID.lockTouchpad, payload: [
            b(t.touchControls), b(t.pinch), b(t.doublePinch), b(t.triplePinch),
            b(t.pinchAndHold), b(t.callsPinch), b(t.callsPinchAndHold), b(t.swipe),
            lighting, quickLaunch,
        ])
    }
}
