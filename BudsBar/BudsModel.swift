import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class BudsModel {
    struct LogEntry: Identifiable {
        let id = UUID()
        let date = Date()
        let outgoing: Bool
        let text: String
    }

    private(set) var status: BudsConnection.Status = .disconnected
    private(set) var state = BudsState()
    private(set) var log: [LogEntry] = []
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored private let connection = BudsConnection()
    @ObservationIgnored private var parser = FrameParser()

    var isConnected: Bool {
        if case .connected = status { return true }
        return false
    }

    var menuBarSymbol: String {
        guard isConnected else { return "earbuds" }
        return state.noiseMode?.symbol ?? "earbuds"
    }

    init() {
        connection.onStatus = { [weak self] status in
            self?.status = status
            self?.addLog(outgoing: false, "status: \(status)")
        }
        connection.onBytes = { [weak self] bytes in self?.receive(bytes) }
        connection.startWatching()
        Task { await connection.connectToBestDevice() }
    }

    func reconnect() {
        connection.disconnect()
        Task { await connection.connectToBestDevice() }
    }

    func setNoiseMode(_ mode: NoiseMode) {
        state.noiseMode = mode
        send(Commands.setNoiseMode(mode))
    }

    func setEqualizer(_ preset: EqualizerPreset) {
        state.equalizer = preset
        send(Commands.setEqualizer(preset))
    }

    /// 0x8E 00 switches the lights off. The buds ignore every "on" payload we tried,
    /// so turning them on is only possible by pinching and holding both buds.
    func turnLightsOff() {
        state.lightsOn = false
        send(BudsMessage(id: MessageID.lightingSync, payload: [0]))
    }

    private(set) var isFinding = false

    /// Find My Earbuds: loud beep plus a light show until stopped.
    func setFinding(_ on: Bool) {
        isFinding = on
        send(BudsMessage(id: on ? MessageID.findMyEarbudsStart : MessageID.findMyEarbudsStop, payload: []))
    }

    /// Touch lock and lights need the current touch settings, since they're sent together.
    var canSendEarbudsControl: Bool { state.touch != nil }

    func setTouchpadLocked(_ locked: Bool) {
        guard var touch = state.touch else { return }
        touch.touchControls = !locked
        sendEarbudsControl(touch: touch, lighting: state.lighting)
    }

    func setLighting(_ value: UInt8) {
        guard let touch = state.touch else { return }
        sendEarbudsControl(touch: touch, lighting: value)
    }

    private func sendEarbudsControl(touch: TouchSettings, lighting: UInt8?) {
        // Unknown lighting: keep the lights as they are by sending "on" (1), the factory default.
        let lighting = lighting ?? 1
        let quickLaunch = state.quickLaunch ?? 0
        state.touch = touch
        state.lighting = lighting
        send(Commands.earbudsControl(touch: touch, lighting: lighting, quickLaunch: quickLaunch))
    }

    /// Debug: sends "<id> <payload…>" as hex, e.g. "8E 01".
    /// Prefix with "t" to set the header's type flag (0x1000), e.g. "t 8E 01".
    @discardableResult
    func sendRaw(hex: String) -> Bool {
        var text = hex.trimmingCharacters(in: .whitespaces)
        let typeBit = text.lowercased().hasPrefix("t ")
        if typeBit { text.removeFirst(2) }
        guard let bytes = [UInt8](hex: text), let id = bytes.first else { return false }
        send(BudsMessage(id: id, payload: Array(bytes.dropFirst()), typeBit: typeBit))
        return true
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            addLog(outgoing: false, "launch at login failed: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func clearLog() { log.removeAll() }

    private func send(_ message: BudsMessage) {
        addLog(outgoing: true, "\(MessageID.name(message.id))\(message.typeBit ? " [t]" : "") \(message.payload.hex)")
        connection.send(message.encoded())
    }

    private func receive(_ bytes: [UInt8]) {
        for message in parser.feed(bytes) {
            let flags = (message.typeBit ? " [t]" : "") + (message.isFragment ? " [frag]" : "")
            addLog(outgoing: false, "\(MessageID.name(message.id))\(flags) (\(message.payload.count)b) \(message.payload.hex)")
            state.apply(message)
        }
    }

    private func addLog(outgoing: Bool, _ text: String) {
        log.append(LogEntry(outgoing: outgoing, text: text))
        if log.count > 500 { log.removeFirst(log.count - 500) }
    }
}
