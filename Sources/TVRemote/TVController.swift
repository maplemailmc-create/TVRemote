import Foundation

// MARK: - TV Brand

enum TVBrand: String, CaseIterable, Codable {
    case lg = "LG"
    case samsung = "Samsung"
    case roku = "Roku"
    case androidtv = "Android TV"

    var defaultPort: Int {
        switch self {
        case .lg: return 3000
        case .samsung: return 8002
        case .roku: return 8060
        case .androidtv: return 6466
        }
    }
}

// MARK: - TV Device

struct TVDevice: Identifiable, Codable {
    let id: String
    let name: String
    let brand: TVBrand
    let ipAddress: String
    let port: Int
    let macAddress: String?
    let isDiscovered: Bool

    init(id: String = UUID().uuidString, name: String, brand: TVBrand,
         ipAddress: String, port: Int? = nil, macAddress: String? = nil,
         isDiscovered: Bool = false) {
        self.id = id
        self.name = name
        self.brand = brand
        self.ipAddress = ipAddress
        self.port = port ?? brand.defaultPort
        self.macAddress = macAddress
        self.isDiscovered = isDiscovered
    }
}

// MARK: - Remote Key

enum RemoteKey: String {
    // Navigation
    case up, down, left, right, select, back, home, menu

    // Volume
    case volumeUp, volumeDown, mute

    // Channel
    case channelUp, channelDown

    // Power
    case power, powerOn, powerOff

    // Playback
    case play, pause, stop, rewind, fastForward

    // Input
    case inputHDMI1, inputHDMI2, inputHDMI3, inputHDMI4
    case inputTV, inputAV

    // Number pad
    case num0, num1, num2, num3, num4, num5, num6, num7, num8, num9
}

// MARK: - TV Controller Protocol

protocol TVController: AnyObject {
    var device: TVDevice { get }
    var isConnected: Bool { get }

    func connect() async throws
    func disconnect()
    func sendKey(_ key: RemoteKey) async throws
    func sendText(_ text: String) async throws
}

extension TVController {
    func sendText(_ text: String) async throws {
        // Default: send each character as num keys
    }
}
