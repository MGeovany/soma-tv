import XCTest
@testable import SomaCore

final class TVDeviceMigrationTests: XCTestCase {

    /// Pre-LG-support installs persisted `TVDevice` without `brand` and with
    /// the credential under the key `token`. Upgrading users must keep their
    /// saved TVs, correctly typed as Samsung, with the old token preserved.
    func testDecodingOldJSONWithoutBrandDefaultsToSamsungAndMigratesToken() throws {
        let json = """
        {
            "id": "8B1E7D2E-3B34-4B7B-9C7B-9E9F6B6B6B6B",
            "name": "Living Room",
            "ipAddress": "10.0.0.4",
            "macAddress": "AA:BB:CC:DD:EE:FF",
            "useSecure": true,
            "token": "legacy-token"
        }
        """
        let device = try JSONDecoder().decode(TVDevice.self, from: Data(json.utf8))

        XCTAssertEqual(device.brand, .samsung)
        XCTAssertEqual(device.credential, "legacy-token")
        XCTAssertEqual(device.ipAddress, "10.0.0.4")
    }

    func testRoundTripPreservesBrandAndCredential() throws {
        let original = TVDevice(name: "Bedroom", brand: .lg, ipAddress: "10.0.0.9",
                                 useSecure: true, credential: "client-key-1")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(TVDevice.self, from: data)

        XCTAssertEqual(decoded, original)
    }

    func testDecodingCurrentJSONIgnoresStaleTokenKeyInFavorOfCredential() throws {
        let json = """
        {
            "id": "8B1E7D2E-3B34-4B7B-9C7B-9E9F6B6B6B6B",
            "name": "Office",
            "brand": "lg",
            "ipAddress": "10.0.0.7",
            "macAddress": "",
            "useSecure": true,
            "credential": "current-key",
            "token": "should-be-ignored"
        }
        """
        let device = try JSONDecoder().decode(TVDevice.self, from: Data(json.utf8))

        XCTAssertEqual(device.brand, .lg)
        XCTAssertEqual(device.credential, "current-key")
    }
}
