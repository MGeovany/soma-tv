import XCTest
@testable import SomaCore

@MainActor
final class SamsungTVClientTests: XCTestCase {

    func testRemoteCommandMapsToSamsungKeyCodes() {
        XCTAssertEqual(RemoteKey(.volumeUp), .volumeUp)
        XCTAssertEqual(RemoteKey(.home)?.rawValue, "KEY_HOME")
        XCTAssertEqual(RemoteKey(.digit("5"))?.rawValue, "KEY_5")
        XCTAssertEqual(RemoteKey(.power)?.rawValue, "KEY_POWER")
    }

    func testHandshakeSuccessConnectsAndReportsCredential() async {
        let spy = TransportSpy()
        let client = SamsungTVClient(transportFactory: spy.make)
        var states: [ConnectionState] = []
        var credential: String?
        client.onStateChange = { states.append($0) }
        client.onCredential = { credential = $0 }

        let device = TVDevice(name: "Living Room", brand: .samsung, ipAddress: "10.0.0.4", useSecure: true)
        client.connect(to: device)
        await settle()

        XCTAssertEqual(spy.created.count, 1)

        spy.created[0].simulateReceive(
            "{\"event\":\"ms.channel.connect\",\"data\":{\"token\":\"tok-123\"}}"
        )
        await settle()

        XCTAssertEqual(credential, "tok-123")
        XCTAssertEqual(states.last, .connected)
    }

    func testUnauthorizedMessageSetsUnauthorizedState() async {
        let spy = TransportSpy()
        let client = SamsungTVClient(transportFactory: spy.make)
        var states: [ConnectionState] = []
        client.onStateChange = { states.append($0) }

        client.connect(to: TVDevice(brand: .samsung, ipAddress: "10.0.0.4"))
        await settle()

        spy.created[0].simulateReceive("{\"event\":\"ms.channel.unauthorized\"}")
        await settle()

        XCTAssertEqual(states.last, .unauthorized)
    }

    func testSendBeforeConnectedReportsNotConnected() {
        let client = SamsungTVClient()
        var message: String?
        client.onMessage = { message = $0 }
        client.send(.volumeUp)
        XCTAssertEqual(message, "Not connected")
    }
}
