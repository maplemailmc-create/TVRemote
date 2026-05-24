import Foundation
import Network

/// Samsung Tizen TV controller via WebSocket (wss://ip:8002)
final class SamsungController: TVController {
    let device: TVDevice
    private(set) var isConnected = false

    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession!

    // Samsung key codes
    private static let keyCodes: [RemoteKey: String] = [
        .up: "KEY_UP", .down: "KEY_DOWN", .left: "KEY_LEFT", .right: "KEY_RIGHT",
        .select: "KEY_ENTER", .back: "KEY_RETURN", .home: "KEY_HOME",
        .menu: "KEY_MENU", .volumeUp: "KEY_VOLUP", .volumeDown: "KEY_VOLDOWN",
        .mute: "KEY_MUTE", .channelUp: "KEY_CHUP", .channelDown: "KEY_CHDOWN",
        .power: "KEY_POWER", .powerOn: "KEY_POWERON", .powerOff: "KEY_POWEROFF",
        .play: "KEY_PLAY", .pause: "KEY_PAUSE", .stop: "KEY_STOP",
        .rewind: "KEY_REWIND", .fastForward: "KEY_FF",
        .num0: "KEY_0", .num1: "KEY_1", .num2: "KEY_2", .num3: "KEY_3",
        .num4: "KEY_4", .num5: "KEY_5", .num6: "KEY_6", .num7: "KEY_7",
        .num8: "KEY_8", .num9: "KEY_9",
        .inputHDMI1: "KEY_HDMI1", .inputHDMI2: "KEY_HDMI2",
        .inputHDMI3: "KEY_HDMI3", .inputHDMI4: "KEY_HDMI4",
        .inputTV: "KEY_TV", .inputAV: "KEY_AV"
    ]

    init(device: TVDevice) {
        self.device = device
        let config = URLSessionConfiguration.default
        session = URLSession(configuration: config)
    }

    func connect() async throws {
        // Samsung uses wss with self-signed cert — need to bypass SSL
        let config = URLSessionConfiguration.ephemeral
        session = URLSession(configuration: config)

        guard let url = URL(string: "wss://\(device.ipAddress):\(device.port)/api/v2/channels/samsung.remote.control") else {
            throw TVError.invalidURL
        }

        webSocket = session.webSocketTask(with: url)
        webSocket?.resume()

        // Send connection message
        let connectMsg: [String: Any] = [
            "name": "ms.channel.connect",
            "params": [
                "deviceName": "TVRemote",
                "token": ""  // Empty token triggers PIN display on TV
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: connectMsg)
        let msg = URLSessionWebSocketTask.Message.string(String(data: data, encoding: .utf8)!)
        webSocket?.send(msg) { _ in }

        try await Task.sleep(nanoseconds: 2_000_000_000)
        isConnected = true
    }

    func disconnect() {
        webSocket?.cancel(with: .normalClosure, reason: nil)
        isConnected = false
    }

    func sendKey(_ key: RemoteKey) async throws {
        guard let samsungKey = Self.keyCodes[key] else {
            throw TVError.notSupported
        }

        let clickMsg: [String: Any] = [
            "method": "ms.remote.control",
            "params": [
                "Cmd": "Click",
                "DataOfCmd": samsungKey,
                "Option": "false",
                "TypeOfRemote": "SendRemoteKey"
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: clickMsg)
        let msg = URLSessionWebSocketTask.Message.string(String(data: data, encoding: .utf8)!)
        webSocket?.send(msg) { _ in }
    }
}
