import XCTest
@testable import SomaCore

@MainActor
final class LGTVClientTests: XCTestCase {

    private func makeDevice(credential: String? = nil) -> TVDevice {
        TVDevice(name: "Living Room", brand: .lg, ipAddress: "10.0.0.5",
                 useSecure: true, credential: credential)
    }

    func testHandshakeSuccessConnectsAndReportsCredential() async {
        let spy = TransportSpy()
        let client = LGTVClient(transportFactory: spy.make)
        var states: [ConnectionState] = []
        var credential: String?
        client.onStateChange = { states.append($0) }
        client.onCredential = { credential = $0 }

        client.connect(to: makeDevice())
        await settle()

        XCTAssertEqual(spy.created.count, 1)
        let registerFrame = spy.created[0].sent.first
        XCTAssertNotNil(registerFrame)
        XCTAssertTrue(registerFrame!.contains("\"type\":\"register\""))
        let id = try! XCTUnwrap(requestID(from: registerFrame!))

        spy.created[0].simulateReceive(
            "{\"type\":\"registered\",\"id\":\"\(id)\",\"payload\":{\"client-key\":\"abc123\"}}"
        )
        await settle()

        XCTAssertEqual(credential, "abc123")
        XCTAssertEqual(states.last, .connected)
    }

    func testDeclinedPairingBecomesUnauthorized() async throws {
        let spy = TransportSpy()
        let client = LGTVClient(transportFactory: spy.make)
        var states: [ConnectionState] = []
        client.onStateChange = { states.append($0) }

        client.connect(to: makeDevice())
        await settle()

        let id = try XCTUnwrap(requestID(from: spy.created[0].sent.first!))
        spy.created[0].simulateReceive(
            "{\"type\":\"error\",\"id\":\"\(id)\",\"error\":\"access denied\"}"
        )
        await settle()

        XCTAssertEqual(states.last, .unauthorized)
    }

    func testExistingCredentialIsSentOnRegister() async {
        let spy = TransportSpy()
        let client = LGTVClient(transportFactory: spy.make)
        client.connect(to: makeDevice(credential: "saved-key"))
        await settle()

        XCTAssertTrue(spy.created[0].sent.first!.contains("saved-key"))
    }

    func testCommandMapping() {
        let client = LGTVClient()
        XCTAssertEqual(client.action(for: .volumeUp), .ssap(uri: "ssap://audio/volumeUp"))
        XCTAssertEqual(client.action(for: .home), .button("HOME"))
        XCTAssertEqual(client.action(for: .digit("7")), .button("7"))
        XCTAssertEqual(client.action(for: .power), .ssap(uri: "ssap://system/turnOff"))
        XCTAssertEqual(client.action(for: .source), .unsupported)
        XCTAssertEqual(client.action(for: .hdmi1), .unsupported)
    }

    /// A d-pad/button command needs the separate pointer socket. The first
    /// press should request it once (via `getPointerInputSocket`); a second
    /// press before the response arrives should queue rather than request
    /// again, and both should flush onto the same pointer transport.
    func testPointerSocketOpensOnceAndQueuesUntilReady() async throws {
        let spy = TransportSpy()
        let client = LGTVClient(transportFactory: spy.make)
        client.connect(to: makeDevice(credential: "saved-key"))
        await settle()

        let registerID = try XCTUnwrap(requestID(from: spy.created[0].sent.first!))
        spy.created[0].simulateReceive(
            "{\"type\":\"registered\",\"id\":\"\(registerID)\",\"payload\":{\"client-key\":\"saved-key\"}}"
        )
        await settle()

        client.send(.up)
        client.send(.down)
        await settle()

        // Only one getPointerInputSocket request, even though two button
        // presses were sent before the pointer socket was ready.
        let pointerRequests = spy.created[0].sent.filter { $0.contains("getPointerInputSocket") }
        XCTAssertEqual(pointerRequests.count, 1)
        XCTAssertEqual(spy.created.count, 1, "pointer socket not opened until the response arrives")

        let pointerRequestID = try XCTUnwrap(requestID(from: pointerRequests[0]))
        spy.created[0].simulateReceive(
            "{\"type\":\"response\",\"id\":\"\(pointerRequestID)\",\"payload\":{\"socketPath\":\"wss://10.0.0.5:9999/resource\"}}"
        )
        await settle()

        XCTAssertEqual(spy.created.count, 2, "pointer socket opened after getPointerInputSocket resolved")
        XCTAssertEqual(spy.created[1].sent, [
            "type:button\nname:UP\n\n",
            "type:button\nname:DOWN\n\n",
        ])

        // A third press, with the pointer socket already open, should reuse
        // it directly rather than requesting it again.
        client.send(.ok)
        await settle()
        XCTAssertEqual(spy.created.count, 2)
        XCTAssertEqual(spy.created[1].sent.last, "type:button\nname:ENTER\n\n")
    }
}
