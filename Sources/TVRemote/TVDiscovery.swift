import Foundation
import Network

/// SSDP-based TV discovery on the local network
@Observable
final class TVDiscovery {
    private(set) var discoveredDevices: [TVDevice] = []
    private(set) var isScanning = false

    private let ssdpHost = "239.255.255.250"
    private let ssdpPort: UInt16 = 1900
    private var connection: NWConnection?
    private var listener: NWListener?

    func startScan() {
        guard !isScanning else { return }
        isScanning = true
        discoveredDevices = []

        sendMsearch()
        listenForResponses()
    }

    func stopScan() {
        isScanning = false
        connection?.cancel()
        listener?.cancel()
    }

    private func sendMsearch() {
        let msearch =
            "M-SEARCH * HTTP/1.1\r\n" +
            "HOST: 239.255.255.250:1900\r\n" +
            "MAN: \"ssdp:discover\"\r\n" +
            "MX: 3\r\n" +
            "ST: ssdp:all\r\n" +
            "\r\n"

        let host = NWEndpoint.Host(ssdpHost)
        let port = NWEndpoint.Port(integerLiteral: ssdpPort)
        connection = NWConnection(host: host, port: port, using: .udp)

        connection?.stateUpdateHandler = { [weak self] state in
            guard case .ready = state else { return }
            self?.connection?.send(content: msearch.data(using: .utf8), completion: .contentProcessed({ _ in }))
        }
        connection?.start(queue: .global())
    }

    private func listenForResponses() {
        do {
            let params = NWParameters.udp
            params.allowLocalEndpointReuse = true
            listener = try NWListener(using: params, on: 0) // random port

            listener?.newConnectionHandler = { [weak self] conn in
                conn.stateUpdateHandler = { state in
                    guard case .ready = state else { return }
                    conn.receiveMessage { data, _, _, _ in
                        guard let self, let data, let response = String(data: data, encoding: .utf8) else {
                            conn.cancel()
                            return
                        }
                        self.parseSSDPResponse(response)
                        conn.cancel()
                    }
                    conn.start(queue: .global())
                }
            }

            listener?.start(queue: .global())

            // Stop after 8 seconds
            DispatchQueue.global().asyncAfter(deadline: .now() + 8) { [weak self] in
                self?.stopScan()
            }
        } catch {
            isScanning = false
        }
    }

    private func parseSSDPResponse(_ response: String) {
        // Parse HTTP-like SSDP headers
        let lines = response.components(separatedBy: "\r\n")
        var location: String?
        var server: String?

        for line in lines {
            let parts = line.components(separatedBy: ": ")
            guard parts.count >= 2 else { continue }
            let key = parts[0].uppercased()
            let value = parts.dropFirst().joined(separator: ": ")

            if key == "LOCATION" { location = value }
            if key == "SERVER" { server = value }
        }

        guard let location else { return }
        let serverInfo = server ?? ""

        // Determine brand from server string
        let brand: TVBrand
        let name: String

        if serverInfo.lowercased().contains("roku") || location.contains("roku") {
            brand = .roku
            name = "Roku \(extractIP(from: location) ?? "Device")"
        } else if serverInfo.lowercased().contains("samsung") {
            brand = .samsung
            name = "Samsung TV"
        } else if serverInfo.lowercased().contains("lg") || serverInfo.lowercased().contains("webos") {
            brand = .lg
            name = "LG TV"
        } else if serverInfo.lowercased().contains("android") || location.contains(":6466") {
            brand = .androidtv
            name = "Android TV"
        } else {
            return // Not a recognized TV
        }

        let ip = extractIP(from: location) ?? extractIP(from: response) ?? ""
        guard !ip.isEmpty else { return }

        let device = TVDevice(
            name: name,
            brand: brand,
            ipAddress: ip,
            isDiscovered: true
        )

        // Avoid duplicates
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if !self.discoveredDevices.contains(where: { $0.ipAddress == device.ipAddress }) {
                self.discoveredDevices.append(device)
            }
        }
    }

    private func extractIP(from string: String) -> String? {
        // Extract IPv4 from URLs like http://192.168.1.100:8060/
        let pattern = #"(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)),
              let range = Range(match.range(at: 1), in: string) else {
            return nil
        }
        return String(string[range])
    }
}
