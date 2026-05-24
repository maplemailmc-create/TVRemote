import Foundation
import Network

/// Central view model for the TV remote app
@Observable
final class TVRemoteViewModel {
    let discovery = TVDiscovery()
    var selectedDevice: TVDevice?
    var currentController: (any TVController)?
    var isConnected = false
    var connectionError: String?
    var manualIP = ""
    var manualPort = ""
    var selectedBrand: TVBrand = .lg
    var showManualEntry = false

    var devices: [TVDevice] {
        discovery.discoveredDevices
    }

    var isScanning: Bool {
        discovery.isScanning
    }

    func startScanning() {
        discovery.startScan()
    }

    func connectToDevice(_ device: TVDevice) {
        selectedDevice = device
        Task {
            await connect()
        }
    }

    func connectManually() {
        guard !manualIP.isEmpty else { return }
        let port = Int(manualPort) ?? selectedBrand.defaultPort
        let device = TVDevice(
            name: "\(selectedBrand.rawValue) TV",
            brand: selectedBrand,
            ipAddress: manualIP,
            port: port
        )
        selectedDevice = device
        Task {
            await connect()
        }
    }

    private func connect() async {
        guard let device = selectedDevice else { return }
        connectionError = nil

        let controller: any TVController
        switch device.brand {
        case .lg:
            controller = LGController(device: device)
        case .samsung:
            controller = SamsungController(device: device)
        case .roku:
            controller = RokuController(device: device)
        case .androidtv:
            controller = AndroidTVController(device: device)
        }

        do {
            try await controller.connect()
            currentController = controller
            isConnected = true
        } catch {
            connectionError = error.localizedDescription
            isConnected = false
        }
    }

    func disconnect() {
        currentController?.disconnect()
        currentController = nil
        isConnected = false
        selectedDevice = nil
    }

    func pressKey(_ key: RemoteKey) {
        Task {
            do {
                try await currentController?.sendKey(key)
            } catch {
                connectionError = error.localizedDescription
            }
        }
    }

    // Wake-on-LAN
    func sendWakeOnLAN() {
        guard let device = selectedDevice, let mac = device.macAddress else { return }
        let macBytes = mac.components(separatedBy: ":").compactMap { UInt8($0, radix: 16) }
        guard macBytes.count == 6 else { return }

        var packet = Data(count: 102)
        // 6 bytes of 0xFF
        for i in 0..<6 { packet[i] = 0xFF }
        // 16 repetitions of MAC
        for rep in 0..<16 {
            for i in 0..<6 {
                packet[6 + rep * 6 + i] = macBytes[i]
            }
        }

        let host = NWEndpoint.Host(device.ipAddress)
        let port = NWEndpoint.Port(integerLiteral: 9)
        let conn = NWConnection(host: host, port: port, using: .udp)
        conn.stateUpdateHandler = { state in
            if case .ready = state {
                conn.send(content: packet, completion: .contentProcessed { _ in
                    conn.cancel()
                })
            }
        }
        conn.start(queue: .global())
    }
}
