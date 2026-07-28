import Foundation
@testable import SomaCore

/// A fake `WebSocketTransport` that records outgoing frames and lets tests
/// push simulated server messages/failures instead of opening a real socket.
@MainActor
final class FakeWebSocketTransport: WebSocketTransport {
    private(set) var sent: [String] = []
    private(set) var isCancelled = false
    private var receiveHandler: ((Result<String, Error>) -> Void)?

    func send(_ text: String, completion: @escaping (Error?) -> Void) {
        sent.append(text)
        completion(nil)
    }

    func receive(completion: @escaping (Result<String, Error>) -> Void) {
        receiveHandler = completion
    }

    func cancel() {
        isCancelled = true
    }

    func simulateReceive(_ text: String) {
        let handler = receiveHandler
        receiveHandler = nil
        handler?(.success(text))
    }

    struct DummyError: Error {}

    func simulateFailure(_ error: Error = DummyError()) {
        let handler = receiveHandler
        receiveHandler = nil
        handler?(.failure(error))
    }
}

/// Hands out fake transports in call order and remembers each one, so a test
/// can distinguish LG's control socket (created first) from its
/// lazily-opened pointer/button socket (created second).
@MainActor
final class TransportSpy {
    private(set) var created: [FakeWebSocketTransport] = []

    func make(_ url: URL) -> WebSocketTransport {
        let transport = FakeWebSocketTransport()
        created.append(transport)
        return transport
    }
}

/// Lets a queued `Task { @MainActor in ... }` (as used by the production
/// transport's receive callback) actually run before assertions — a fake
/// transport's `simulateReceive` invokes the client's completion directly,
/// but the client itself hops through a `Task` before touching state.
@MainActor
func settle() async {
    for _ in 0..<5 { await Task.yield() }
}

/// Pulls the JSON `"id"` field out of a request frame — tests need it to
/// build a matching `registered`/`error`/`response` reply.
func requestID(from json: String) -> String? {
    guard
        let data = json.data(using: .utf8),
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return nil }
    return object["id"] as? String
}
