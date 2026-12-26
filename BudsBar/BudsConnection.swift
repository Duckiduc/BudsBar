import Foundation
import IOBluetooth

/// Opens the Samsung RFCOMM channel on a paired Galaxy Buds and moves bytes in and out.
/// IOBluetooth calls delegates on the main run loop, so everything here runs on the main actor.
@MainActor
final class BudsConnection: NSObject {
    enum Status: Equatable {
        case disconnected
        case connecting
        case connected(name: String)
        case failed(String)
    }

    /// Samsung's SPP service for newer Buds, then the standard serial port as a fallback.
    private static let serviceUUIDs: [[UInt8]] = [
        [0x2E, 0x73, 0xA4, 0xAD, 0x33, 0x2D, 0x41, 0xFC, 0x90, 0xE2, 0x16, 0xBE, 0xF0, 0x65, 0x23, 0xF2],
        [0x00, 0x00, 0x11, 0x01, 0x00, 0x00, 0x10, 0x00, 0x80, 0x00, 0x00, 0x80, 0x5F, 0x9B, 0x34, 0xFB],
    ]

    var onStatus: ((Status) -> Void)?
    var onBytes: (([UInt8]) -> Void)?

    private(set) var status: Status = .disconnected {
        didSet { onStatus?(status) }
    }
    private var channel: IOBluetoothRFCOMMChannel?
    private var device: IOBluetoothDevice?
    private var connectNotification: IOBluetoothUserNotification?

    /// Paired devices that look like Galaxy Buds.
    static func pairedBuds() -> [IOBluetoothDevice] {
        let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        return paired.filter { ($0.name ?? "").localizedCaseInsensitiveContains("buds") }
    }

    /// Connects automatically whenever a paired Buds device connects to the Mac.
    func startWatching() {
        connectNotification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:device:))
        )
    }

    @objc private func deviceConnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        guard (device.name ?? "").localizedCaseInsensitiveContains("buds"), channel == nil else { return }
        Task { await connect(to: device) }
    }

    /// Connects to the first paired Buds that's currently connected for audio, or the first paired one.
    func connectToBestDevice() async {
        let candidates = Self.pairedBuds()
        guard let target = candidates.first(where: { $0.isConnected() }) ?? candidates.first else {
            status = .failed("No paired Galaxy Buds found")
            return
        }
        await connect(to: target)
    }

    func connect(to device: IOBluetoothDevice) async {
        if case .connecting = status { return }
        if channel?.isOpen() == true { return }

        status = .connecting
        self.device = device

        if !device.isConnected() {
            let result = device.openConnection()
            guard result == kIOReturnSuccess else {
                status = .failed("Buds not in range (\(String(format: "0x%X", result)))")
                return
            }
        }

        guard let channelID = await findRFCOMMChannel(on: device) else {
            status = .failed("Samsung service not found on \(device.name ?? "device")")
            return
        }

        var newChannel: IOBluetoothRFCOMMChannel?
        // The returned status is unreliable on recent macOS; we check isOpen instead.
        _ = device.openRFCOMMChannelAsync(&newChannel, withChannelID: channelID, delegate: self)
        channel = newChannel

        for _ in 0..<30 {
            if channel?.isOpen() == true { break }
            try? await Task.sleep(for: .milliseconds(100))
        }
        if channel?.isOpen() == true {
            status = .connected(name: device.name ?? "Galaxy Buds")
        } else {
            channel = nil
            status = .failed("Could not open channel")
        }
    }

    func disconnect() {
        channel?.close()
        channel = nil
        status = .disconnected
    }

    func send(_ bytes: [UInt8]) {
        guard let channel, channel.isOpen() else { return }
        let mtu = max(Int(channel.getMTU()), 1)
        var offset = 0
        while offset < bytes.count {
            var chunk = Array(bytes[offset..<min(offset + mtu, bytes.count)])
            _ = chunk.withUnsafeMutableBytes { buffer in
                channel.writeSync(buffer.baseAddress, length: UInt16(buffer.count))
            }
            offset += mtu
        }
    }

    private func findRFCOMMChannel(on device: IOBluetoothDevice) async -> BluetoothRFCOMMChannelID? {
        if let id = channelID(in: device) { return id }

        // A query filtered by UUID silently fails on recent macOS, so ask for everything.
        device.performSDPQuery(nil)
        for _ in 0..<50 {
            try? await Task.sleep(for: .milliseconds(100))
            if let id = channelID(in: device) { return id }
        }
        return nil
    }

    private func channelID(in device: IOBluetoothDevice) -> BluetoothRFCOMMChannelID? {
        for uuid in Self.serviceUUIDs {
            let sdpUUID = uuid.withUnsafeBytes {
                IOBluetoothSDPUUID(bytes: $0.baseAddress, length: uuid.count)
            }
            guard let record = device.getServiceRecord(for: sdpUUID) else { continue }
            var id: BluetoothRFCOMMChannelID = 0
            if record.getRFCOMMChannelID(&id) == kIOReturnSuccess { return id }
        }
        return nil
    }
}

extension BudsConnection: IOBluetoothRFCOMMChannelDelegate {
    nonisolated func rfcommChannelData(
        _ rfcommChannel: IOBluetoothRFCOMMChannel!,
        data dataPointer: UnsafeMutableRawPointer!,
        length dataLength: Int
    ) {
        guard let dataPointer else { return }
        let bytes = Array(UnsafeRawBufferPointer(start: dataPointer, count: dataLength))
        MainActor.assumeIsolated { onBytes?(bytes) }
    }

    nonisolated func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        MainActor.assumeIsolated {
            guard rfcommChannel === channel else { return }
            channel = nil
            status = .disconnected
        }
    }
}
