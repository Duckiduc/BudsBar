import SwiftUI

struct MenuView: View {
    @Environment(BudsModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if model.isConnected {
                batteryRow
                Divider()
                section("Noise control") {
                    Picker("Noise control", selection: noiseBinding) {
                        ForEach(NoiseMode.allCases) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                HStack {
                    Image(systemName: model.state.lightsOn == true ? "lightbulb.fill" : "lightbulb")
                    Text(model.state.lightsOn == true ? "Lights on" : "Lights off")
                    Spacer()
                    // The buds only accept "off" over Bluetooth; "on" needs a pinch and hold.
                    Button("Turn off") { model.turnLightsOff() }
                        .disabled(model.state.lightsOn == false)
                }
                section("Light style") {
                    Picker("Light style", selection: lightBinding) {
                        ForEach(LightStyle.allCases) { Text($0.title).tag(Optional($0.rawValue)) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(!model.canSendEarbudsControl)
                    Text("Pinch and hold both earbuds (out of the case) to show the lights.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                section("Equalizer") {
                    Picker("Equalizer", selection: eqBinding) {
                        ForEach(EqualizerPreset.allCases) { Text($0.title).tag(Optional($0)) }
                    }
                    .labelsHidden()
                }
                Button(model.isFinding ? "Stop finding earbuds" : "Find earbuds (loud beep)") {
                    model.setFinding(!model.isFinding)
                }
                Toggle("Lock touch controls", isOn: touchLockBinding)
                    .disabled(!model.canSendEarbudsControl)
            }

            Divider()
            Toggle("Launch at login", isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }
            ))
            HStack {
                Button("Reconnect") { model.reconnect() }
                Button("Debug…") {
                    openWindow(id: "debug")
                    NSApp.activate()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding()
        .frame(width: 320)
    }

    private var header: some View {
        HStack {
            Image(systemName: "earbuds").font(.title2)
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var title: String {
        if case .connected(let name) = model.status { return name }
        return "Galaxy Buds"
    }

    private var subtitle: String {
        switch model.status {
        case .disconnected: "Not connected"
        case .connecting: "Connecting…"
        case .connected: "Connected"
        case .failed(let reason): reason
        }
    }

    private var batteryRow: some View {
        HStack(spacing: 0) {
            BatteryView(label: "L", level: model.state.batteryLeft,
                        charging: model.state.chargingLeft, wearing: model.state.wearingLeft)
            BatteryView(label: "R", level: model.state.batteryRight,
                        charging: model.state.chargingRight, wearing: model.state.wearingRight)
            BatteryView(label: "Case", level: model.state.batteryCase,
                        charging: model.state.chargingCase, wearing: false)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            content()
        }
    }

    private var noiseBinding: Binding<NoiseMode?> {
        Binding(get: { model.state.noiseMode }, set: { if let mode = $0 { model.setNoiseMode(mode) } })
    }

    private var lightBinding: Binding<UInt8?> {
        Binding(get: { model.state.lighting }, set: { if let value = $0 { model.setLighting(value) } })
    }

    private var eqBinding: Binding<EqualizerPreset?> {
        Binding(get: { model.state.equalizer }, set: { if let preset = $0 { model.setEqualizer(preset) } })
    }

    private var touchLockBinding: Binding<Bool> {
        Binding(get: { model.state.touchpadLocked ?? false }, set: { model.setTouchpadLocked($0) })
    }
}

private struct BatteryView: View {
    let label: String
    let level: Int?
    let charging: Bool
    let wearing: Bool

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: charging ? "battery.100percent.bolt" : symbol)
                .foregroundStyle(level.map { $0 <= 15 } == true ? .red : .primary)
            Text(level.map { "\($0)%" } ?? "–").font(.callout.monospacedDigit())
            Text(wearing ? "\(label) · in ear" : label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var symbol: String {
        switch level ?? 0 {
        case 76...: "battery.100percent"
        case 51...: "battery.75percent"
        case 26...: "battery.50percent"
        case 6...: "battery.25percent"
        default: "battery.0percent"
        }
    }
}
