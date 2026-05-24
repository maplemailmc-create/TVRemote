import Foundation
import Network

/// LG WebOS TV controller via WebSocket (ws://ip:3000)
final class LGController: NSObject, TVController, URLSessionWebSocketDelegate {
    let device: TVDevice
    private(set) var isConnected = false

    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession!
    private var pendingContinuation: CheckedContinuation<Void, Error>?
    private var requestId = 0

    init(device: TVDevice) {
        self.device = device
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }

    func connect() async throws {
        guard let url = URL(string: "ws://\(device.ipAddress):\(device.port)") else {
            throw TVError.invalidURL
        }
        webSocket = session.webSocketTask(with: url)
        webSocket?.resume()

        // Register with LG
        requestId += 1
        let register: [String: Any] = [
            "id": "register_\(requestId)",
            "type": "register",
            "payload": [
                "client-key": "tvremote-ios-\(UUID().uuidString.prefix(8))",
                "forcePairing": false
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: register)
        let message = URLSessionWebSocketTask.Message.string(String(data: data, encoding: .utf8)!)

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            self.pendingContinuation = cont
            webSocket?.send(message) { error in
                if let error {
                    cont.resume(throwing: error)
                }
            }
        }

        // Wait briefly for registration response
        try await Task.sleep(nanoseconds: 1_000_000_000)
        isConnected = true
    }

    func disconnect() {
        webSocket?.cancel(with: .normalClosure, reason: nil)
        isConnected = false
    }

    func sendKey(_ key: RemoteKey) async throws {
        let buttonName = lgButtonName(for: key)
        requestId += 1
        let request: [String: Any] = [
            "id": "key_\(requestId)",
            "type": "request",
            "uri": "ssap://com.webos.service.networkinput/getPointerInputSocket",
            "payload": [:]
        ]

        // Actually send button press via the remote control service
        let btnRequest: [String: Any] = [
            "id": "btn_\(requestId)",
            "type": "request",
            "uri": "ssap://system.notifications/createButton",
            "payload": ["buttonName": buttonName]
        ]

        let data = try JSONSerialization.data(withJSONObject: btnRequest)
        let message = URLSessionWebSocketTask.Message.string(String(data: data, encoding: .utf8)!)
        webSocket?.send(message) { _ in }
    }

    private func lgButtonName(for key: RemoteKey) -> String {
        switch key {
        case .up: return "UP"
        case .down: return "DOWN"
        case .left: return "LEFT"
        case .right: return "RIGHT"
        case .select: return "ENTER"
        case .back: return "BACK"
        case .home: return "HOME"
        case .menu: return "MENU"
        case .volumeUp: return "VOLUMEUP"
        case .volumeDown: return "VOLUMEDOWN"
        case .mute: return "MUTE"
        case .channelUp: return "CHANNELUP"
        case .channelDown: return "CHANNELDOWN"
        case .power, .powerOn, .powerOff: return "POWER"
        case .play: return "PLAY"
        case .pause: return "PAUSE"
        case .stop: return "STOP"
        case .rewind: return "REWIND"
        case .fastForward: return "FASTFORWARD"
        default: return "ENTER"
        }
    }

    // MARK: - URLSessionWebSocketDelegate
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {}
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        isConnected = false
    }
}

enum TVError: LocalizedError {
    case invalidURL
    case notConnected
    case connectionFailed(String)
    case notSupported

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid TV URL"
        case .notConnected: return "Not connected to TV"
        case .connectionFailed(let msg): return "Connection failed: \(msg)"
        case .notSupported: return "Feature not supported on this TV"
        }
    }
}
