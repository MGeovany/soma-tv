import Foundation

/// A thin seam over `URLSessionWebSocketTask` so `TVClient` implementations
/// can be unit tested against a fake transport instead of a real socket.
@MainActor
public protocol WebSocketTransport: AnyObject {
    func send(_ text: String, completion: @escaping (Error?) -> Void)
    func receive(completion: @escaping (Result<String, Error>) -> Void)
    func cancel()
}

/// The real transport, backed by `URLSessionWebSocketTask`.
final class URLSessionWebSocketTransport: WebSocketTransport {
    private let task: URLSessionWebSocketTask

    init(task: URLSessionWebSocketTask) {
        self.task = task
        task.resume()
    }

    func send(_ text: String, completion: @escaping (Error?) -> Void) {
        task.send(.string(text), completionHandler: completion)
    }

    func receive(completion: @escaping (Result<String, Error>) -> Void) {
        task.receive { result in
            switch result {
            case .success(let message):
                if case let .string(text) = message {
                    completion(.success(text))
                } else {
                    completion(.success(""))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func cancel() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
