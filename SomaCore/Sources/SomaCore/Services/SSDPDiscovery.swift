import Foundation

/// A TV found on the local network via `SSDPDiscovery`, before the user has
/// added it as a `TVDevice`.
public struct DiscoveredTV: Identifiable, Hashable {
    public var id: String { ipAddress }
    public let name: String
    public let ipAddress: String
}

/// Discovers LG (webOS) TVs on the local network via SSDP M-SEARCH.
///
/// Uses only POSIX sockets, consistent with `WakeOnLAN` — no networking
/// dependency is worth adding for a single multicast request/response.
public enum SSDPDiscovery {

    private static let multicastAddress = "239.255.255.250"
    private static let multicastPort: UInt16 = 1900
    private static let searchTarget = "urn:lge-com:service:webos-second-screen:1"

    /// Scans for `timeout` seconds and returns every LG TV that responded,
    /// deduplicated by IP address. Safe to call from a SwiftUI action.
    public static func scan(timeout: TimeInterval = 3) async -> [DiscoveredTV] {
        let responses = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: search(timeout: timeout))
            }
        }
        return await withNames(for: responses)
    }

    // MARK: - Networking (blocking; always called off the main thread)

    private struct RawResponse {
        let ip: String
        let location: String?
    }

    private static func search(timeout: TimeInterval) -> [RawResponse] {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return [] }
        defer { close(fd) }

        // Short per-call timeout so recvfrom doesn't block past our deadline.
        var receiveTimeout = timeval(tv_sec: 0, tv_usec: 300_000)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &receiveTimeout, socklen_t(MemoryLayout<timeval>.size))

        let request = "M-SEARCH * HTTP/1.1\r\n" +
            "HOST: \(multicastAddress):\(multicastPort)\r\n" +
            "MAN: \"ssdp:discover\"\r\n" +
            "MX: 2\r\n" +
            "ST: \(searchTarget)\r\n" +
            "\r\n"
        guard let requestData = request.data(using: .utf8) else { return [] }

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = multicastPort.bigEndian
        addr.sin_addr.s_addr = inet_addr(multicastAddress)

        let sent = requestData.withUnsafeBytes { buffer -> Int in
            withUnsafePointer(to: &addr) { addrPtr in
                addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    sendto(fd, buffer.baseAddress, buffer.count, 0,
                           sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard sent > 0 else { return [] }

        var responses: [RawResponse] = []
        var buffer = [UInt8](repeating: 0, count: 2048)
        let deadline = Date().addingTimeInterval(timeout)

        while Date() < deadline {
            var fromAddr = sockaddr_in()
            var fromLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let received = withUnsafeMutablePointer(to: &fromAddr) { fromPtr -> Int in
                fromPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    recvfrom(fd, &buffer, buffer.count, 0, sa, &fromLen)
                }
            }
            // A negative result here is almost always our SO_RCVTIMEO firing
            // (no reply yet) — keep polling until the overall deadline.
            guard received > 0 else { continue }

            let ip = String(cString: inet_ntoa(fromAddr.sin_addr))
            let text = String(decoding: buffer[0..<received], as: UTF8.self)
            responses.append(RawResponse(ip: ip, location: parseLocation(from: text)))
        }

        return dedupe(responses)
    }

    private static func dedupe(_ responses: [RawResponse]) -> [RawResponse] {
        var seen = Set<String>()
        var result: [RawResponse] = []
        for response in responses where !seen.contains(response.ip) {
            seen.insert(response.ip)
            result.append(response)
        }
        return result
    }

    /// Internal (not private) so tests can feed canned SSDP responses
    /// directly instead of needing a real network round trip.
    static func parseLocation(from text: String) -> String? {
        for line in text.components(separatedBy: "\r\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2,
                  parts[0].trimmingCharacters(in: .whitespaces).uppercased() == "LOCATION"
            else { continue }
            return parts[1].trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    // MARK: - Friendly name (best-effort)

    private static func withNames(for responses: [RawResponse]) async -> [DiscoveredTV] {
        var results: [DiscoveredTV] = []
        for response in responses {
            let name = await friendlyName(from: response.location) ?? response.ip
            results.append(DiscoveredTV(name: name, ipAddress: response.ip))
        }
        return results
    }

    /// Fetches the device-description XML the TV pointed us to and reads its
    /// `<friendlyName>`. Falls back to `nil` (caller shows the IP instead) if
    /// the fetch fails or times out — a nicer label is a bonus, not required.
    private static func friendlyName(from location: String?) async -> String? {
        guard let location, let url = URL(string: location) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 2
        guard
            let (data, _) = try? await URLSession.shared.data(for: request),
            let xml = String(data: data, encoding: .utf8)
        else { return nil }
        return extract(tag: "friendlyName", from: xml)
    }

    static func extract(tag: String, from xml: String) -> String? {
        guard
            let openRange = xml.range(of: "<\(tag)>"),
            let closeRange = xml.range(of: "</\(tag)>", range: openRange.upperBound..<xml.endIndex)
        else { return nil }
        return xml[openRange.upperBound..<closeRange.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
