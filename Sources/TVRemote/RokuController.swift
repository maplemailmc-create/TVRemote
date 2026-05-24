import Foundation

/// Roku device controller via ECP REST API (http://ip:8060)
final class RokuController: TVController {
    let device: TVDevice
    private(set) var isConnected = false

    private let session: URLSession

    // Roku key mapping
    private static let keyMap: [RemoteKey: String] = [
        .up: "Up", .down: "Down", .left: "Left", .right: "Right",
        .select: "Select", .back: "Back", .home: "Home",
        .menu: "Info", .volumeUp: "VolumeUp", .volumeDown: "VolumeDown",
        .mute: "VolumeMute", .channelUp: "ChannelUp",
        .channelDown: "ChannelDown",
        .power: "PowerOff", .powerOn: "PowerOn", .powerOff: "PowerOff",
        .play: "Play", .pause: "Play", .stop: "Stop",
        .rewind: "Rev", .fastForward: "Fwd",
        .inputHDMI1: "InputHDMI1", .inputHDMI2: "InputHDMI2",
        .inputHDMI3: "InputHDMI3", .inputHDMI4: "InputHDMI4",
        .inputTV: "InputTuner", .inputAV: "InputAV1"
    ]

    init(device: TVDevice) {
        self.device = device
        session = URLSession(configuration: .default)
    }

    func connect() async throws {
        // Verify Roku is reachable
        let url = URL(string: "http://\(device.ipAddress):\(device.port)/query/device-info")!
        let (_, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw TVError.connectionFailed("Roku not responding")
        }
        isConnected = true
    }

    func disconnect() {
        isConnected = false
    }

    func sendKey(_ key: RemoteKey) async throws {
        guard let rokuKey = Self.keyMap[key] else {
            throw TVError.notSupported
        }

        // Roku keypress API
        let url = URL(string: "http://\(device.ipAddress):\(device.port)/keypress/\(rokuKey)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        _ = try await session.data(for: request)
    }

    func launchApp(_ appId: String) async throws {
        let url = URL(string: "http://\(device.ipAddress):\(device.port)/launch/\(appId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        _ = try await session.data(for: request)
    }
}
