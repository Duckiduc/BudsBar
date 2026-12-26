import SwiftUI

/// Raw message log plus a field to send hand-written messages (used to probe the light command).
struct DebugView: View {
    @Environment(BudsModel.self) private var model
    @State private var rawInput = "8E 01"
    @State private var inputError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Lighting: \(model.state.lighting.map { String($0) } ?? "–")  ·  Quick launch: \(model.state.quickLaunch.map { String($0) } ?? "–")")
                Spacer()
                Button("Copy log") { copyLog() }
                Button("Clear") { model.clearLog() }
            }

            ScrollViewReader { proxy in
                List(model.log) { entry in
                    Text("\(entry.date.formatted(date: .omitted, time: .standard)) \(entry.outgoing ? "→" : "←") \(entry.text)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(entry.outgoing ? .blue : .primary)
                        .textSelection(.enabled)
                        .id(entry.id)
                }
                .onChange(of: model.log.count) {
                    if let last = model.log.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }

            HStack {
                TextField("Message ID + payload in hex, e.g. 8E 01", text: $rawInput)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit(sendRaw)
                    .border(inputError ? .red : .clear)
                Button("Send", action: sendRaw).disabled(!model.isConnected)
            }
        }
        .padding()
        .frame(minWidth: 640, minHeight: 420)
    }

    private func sendRaw() {
        inputError = !model.sendRaw(hex: rawInput)
    }

    private func copyLog() {
        let text = model.log
            .map { "\($0.outgoing ? "→" : "←") \($0.text)" }
            .joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
