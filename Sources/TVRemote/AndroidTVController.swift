import Foundation
import Network

/// Android TV / Google TV controller via TCP (port 6466)
final class AndroidTVController: TVController {
    let device: TVDevice
    private(set) var isConnected = false

    private var connection: NWConnection?

    init(device: TVDevice) {
        self.device = device
    }

    func connect() async throws {
        let host = NWEndpoint.Host(device.ipAddress)
        let port = NWEndpoint.Port(integerLiteral: UInt16(device.port))

        connection = NWConnection(host: host, port: port, using: .tcp)

        return try await withCheckedThrowingContinuation { cont in
            connection?.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    self.isConnected = true
                    cont.resume()
                case .failed(let error):
                    cont.resume(throwing: TVError.connectionFailed(error.localizedDescription))
                case .cancelled:
                    if !self.isConnected {
                        cont.resume(throwing: TVError.connectionFailed("Cancelled"))
                    }
                default:
                    break
                }
            }
            connection?.start(queue: .global())
        }
    }

    func disconnect() {
        connection?.cancel()
        isConnected = false
    }

    func sendKey(_ key: RemoteKey) async throws {
        guard isConnected else { throw TVError.notConnected }

        // Android TV remote protocol — send key event
        let keyCode = androidKeyCode(for: key)
        guard keyCode > 0 else { throw TVError.notSupported }

        // Simplified key event (real protocol uses protobuf — this sends raw code)
        let packet = encodeKeyEvent(keyCode: keyCode)
        try await sendPacket(packet)
    }

    private func androidKeyCode(for key: RemoteKey) -> Int {
        switch key {
        case .up: return 19
        case .down: return 20
        case .left: return 21
        case .right: return 22
        case .select: return 23
        case .back: return 4
        case .home: return 3
        case .menu: return 82
        case .volumeUp: return 24
        case .volumeDown: return 25
        case .mute: return 164
        case .channelUp: return 166
        case .channelDown: return 167
        case .power: return 26
        case .powerOn: return 224
        case .powerOff: return 223
        case .play: return 126
        case .pause: return 127
        case .stop: return 86
        case .num0: return 7
        case .num1: return 8
        case .num2: return 9
        case .num3: return 10
        case .num4: return 11
        case .num5: return 12
        case .num6: return 13
        case .num7: return 14
        case .num8: return 15
        case .num9: return 16
        default: return 0
        }
    }

    private func encodeKeyEvent(keyCode: Int) -> Data {
        // Simplified Android TV remote key event encoding
        var data = Data()
        data.append(contentsOf: [0x00, UInt8(keyCode & 0xFF), 0x00, 0x00])
        return data
    }

    private func sendPacket(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            connection?.send(content: data, completion: .contentProcessed { error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            })
        }
    }
}
