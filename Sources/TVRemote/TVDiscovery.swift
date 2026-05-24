import Foundation
import Network

/// SSDP-based TV discovery on the local network.
/// Uses a single UDP connection for both sending M-SEARCH and receiving responses —
/// SSDP responses are unicast back to the source port of the request.
@Observable
final class TVDiscovery {
    private(set) var discoveredDevices: [TVDevice] = []
    private(set) var isScanning = false

    private let ssdpHost = "239.255.255.250"
    private let ssdpPort: UInt16 = 1900
    private var connection: NWConnection?
    private var seenIPs = Set<String>()
    private var scanTimer: DispatchSourceTimer?

    func startScan() {
        guard !isScanning else { return }
        isScanning = true
        discoveredDevices = []
        seenIPs = []

        let host = NWEndpoint.Host(ssdpHost)
        let port = NWEndpoint.Port(integerLiteral: ssdpPort)

        let params = NWParameters.udp
        params.allowLocalEndpointReuse = true

        connection = NWConnection(host: host, port: port, using: params)

        connection?.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.startReceiving()
                self.sendAllProbes()
            case .failed, .cancelled:
                break
            default:
                break
            }
        }

        connection?.start(queue: .global())

        // Timeout after 8 seconds
        scanTimer = DispatchSource.makeTimerSource(queue: .global())
        scanTimer?.schedule(deadline: .now() + 8)
        scanTimer?.setEventHandler { [weak self] in
            self?.stopScan()
        }
        scanTimer?.resume()
    }

    func stopScan() {
        isScanning = false
        scanTimer?.cancel()
        scanTimer = nil
        connection?.cancel()
        connection = nil
    }

    // MARK: - Probing

    private func sendAllProbes() {
        // Send multiple M-SEARCH probes with different ST headers
        // to maximize detection across TV brands.
        let searchTargets = [
            "ssdp:all",
            "urn:schemas-upnp-org:device:MediaRenderer:1",
            "urn:dial-multiscreen-org:service:dial:1",
            "urn:samsung.com:device:RemoteControlReceiver:1",
            "roku:ecp",
        ]

        for st in searchTargets {
            let msearch =
                "M-SEARCH * HTTP/1.1\r\n" +
                "HOST: 239.255.255.250:1900\r\n" +
                "MAN: \"ssdp:discover\"\r\n" +
                "MX: 3\r\n" +
                "ST: \(st)\r\n" +
                "USER-AGENT: iOS-TVRemote/1.0\r\n" +
                "\r\n"

            connection?.send(
                content: msearch.data(using: .utf8),
                completion: .contentProcessed({ _ in })
            )
        }
    }

    // MARK: - Receiving

    private func startReceiving() {
        receiveNext()
    }

    private func receiveNext() {
        connection?.receiveMessage { [weak self] data, _, _, _ in
            guard let self else { return }
            if let data, let response = String(data: data, encoding: .utf8) {
                self.parseSSDPResponse(response)
            }
            // Keep receiving until scan ends
            if self.isScanning {
                self.receiveNext()
            }
        }
    }

    // MARK: - Parsing

    private func parseSSDPResponse(_ response: String) {
        let lines = response.components(separatedBy: "\r\n")
        var location: String?
        var server: String?
        var st: String?
        var usn: String?

        for line in lines {
            let parts = line.components(separatedBy: ": ")
            guard parts.count >= 2 else { continue }
            let key = parts[0].uppercased()
            let value = parts.dropFirst().joined(separator: ": ")

            switch key {
            case "LOCATION": location = value
            case "SERVER": server = value
            case "ST": st = value
            case "USN": usn = value
            default: break
            }
        }

        guard let location else { return }

        let ip = extractIP(from: location) ?? extractIP(from: response) ?? ""
        guard !ip.isEmpty, !ip.hasPrefix("127."), !ip.hasPrefix("0.") else { return }

        // Skip duplicates
        guard !seenIPs.contains(ip) else { return }

        let serverInfo = (server ?? "").lowercased()
        let usnInfo = (usn ?? "").lowercased()
        let stInfo = (st ?? "").lowercased()
        let locationLower = location.lowercased()

        // Determine brand
        let brand: TVBrand?
        let name: String

        // Samsung: check server, USN, and location patterns
        if serverInfo.contains("samsung") ||
           usnInfo.contains("samsung") ||
           stInfo.contains("samsung") ||
           serverInfo.contains("tizen") ||
           locationLower.contains("samsung") ||
           (serverInfo.contains("dmr") && usnInfo.contains("samsung"))
        {
            brand = .samsung
            name = "Samsung TV"
        }
        // LG
        else if serverInfo.contains("lg") ||
                serverInfo.contains("webos") ||
                usnInfo.contains("lg") ||
                locationLower.contains("lg")
        {
            brand = .lg
            name = "LG TV"
        }
        // Roku
        else if serverInfo.contains("roku") ||
                locationLower.contains("roku") ||
                stInfo.contains("roku") ||
                usnInfo.contains("roku")
        {
            brand = .roku
            // Try to extract Roku serial/name from USN
            if let serial = usn?.components(separatedBy: ":").last, !serial.isEmpty {
                name = "Roku \(serial)"
            } else {
                name = "Roku Device"
            }
        }
        // Android TV / Google TV
        else if serverInfo.contains("android") ||
                serverInfo.contains("google") ||
                usnInfo.contains("android") ||
                serverInfo.contains("chromecast") ||
                locationLower.contains(":6466")
        {
            brand = .androidtv
            name = "Android TV"
        }
        // Generic media renderer — check if it might be a TV
        else if stInfo.contains("mediarenderer") ||
                stInfo.contains("dial-multiscreen") ||
                serverInfo.contains("upnp")
        {
            // Unknown media device — try to figure out what it is
            // Many smart TVs advertise as generic MediaRenderer
            if serverInfo.contains("linux") && serverInfo.contains("upnp") {
                // Could be Samsung Tizen (Linux-based)
                brand = .samsung
                name = "Samsung TV (generic)"
            } else {
                // Don't add unknown media devices
                brand = nil
                name = ""
            }
        } else {
            brand = nil
            name = ""
        }

        guard let brand else { return }

        seenIPs.insert(ip)

        let device = TVDevice(
            name: name,
            brand: brand,
            ipAddress: ip,
            isDiscovered: true
        )

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if !self.discoveredDevices.contains(where: { $0.ipAddress == device.ipAddress }) {
                self.discoveredDevices.append(device)
            }
        }
    }

    private func extractIP(from string: String) -> String? {
        let pattern = #"(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)),
              let range = Range(match.range(at: 1), in: string) else {
            return nil
        }
        return String(string[range])
    }
}
