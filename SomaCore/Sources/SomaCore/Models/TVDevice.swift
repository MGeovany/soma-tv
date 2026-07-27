import Foundation

/// The brand of TV a `TVDevice` talks to, and therefore which `TVClient`
/// implementation and command set applies to it.
public enum TVBrand: String, Codable, CaseIterable, Identifiable {
    case samsung
    case lg

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .samsung: return "Samsung"
        case .lg:      return "LG"
        }
    }
}

/// A single TV the user has configured. Persisted to disk so the app
/// remembers the brand, IP, pairing credential and MAC (for Wake-on-LAN).
public struct TVDevice: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var name: String
    public var brand: TVBrand
    public var ipAddress: String
    /// MAC address for Wake-on-LAN, e.g. "AA:BB:CC:DD:EE:FF". Optional.
    public var macAddress: String
    /// Use the secure `wss://` transport (Samsung port 8002, LG port 3001)
    /// rather than plain `ws://` (Samsung 8001, LG 3000).
    public var useSecure: Bool
    /// Pairing credential returned by the TV once authorized — Samsung's
    /// reusable token, or LG's `client-key`. Kept so we don't re-prompt.
    public var credential: String?

    public init(id: UUID = UUID(),
                name: String = "",
                brand: TVBrand = .samsung,
                ipAddress: String = "",
                macAddress: String = "",
                useSecure: Bool = true,
                credential: String? = nil) {
        self.id = id
        self.name = name
        self.brand = brand
        self.ipAddress = ipAddress
        self.macAddress = macAddress
        self.useSecure = useSecure
        self.credential = credential
    }

    public var displayName: String {
        name.trimmingCharacters(in: .whitespaces).isEmpty ? ipAddress : name
    }

    // MARK: - Codable

    /// Older, pre-LG-support installs persisted this type without `brand`
    /// and with the credential stored under the key `token`. Decode
    /// tolerantly so upgrading users keep their saved TVs (as Samsung,
    /// with their existing token carried over as `credential`).
    private enum CodingKeys: String, CodingKey {
        case id, name, brand, ipAddress, macAddress, useSecure, credential, token
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        brand = try container.decodeIfPresent(TVBrand.self, forKey: .brand) ?? .samsung
        ipAddress = try container.decode(String.self, forKey: .ipAddress)
        macAddress = try container.decode(String.self, forKey: .macAddress)
        useSecure = try container.decode(Bool.self, forKey: .useSecure)
        if let credential = try container.decodeIfPresent(String.self, forKey: .credential) {
            self.credential = credential
        } else {
            self.credential = try container.decodeIfPresent(String.self, forKey: .token)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(brand, forKey: .brand)
        try container.encode(ipAddress, forKey: .ipAddress)
        try container.encode(macAddress, forKey: .macAddress)
        try container.encode(useSecure, forKey: .useSecure)
        try container.encode(credential, forKey: .credential)
    }
}
