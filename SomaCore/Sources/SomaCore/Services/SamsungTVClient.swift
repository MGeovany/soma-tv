import Foundation

/// Talks to a Samsung Smart TV over the local WebSocket remote-control
/// protocol (Tizen, `api/v2`) and launches apps over the REST API.
///
/// The first connection makes the TV show an on-screen authorization prompt.
/// Once the user accepts it, key commands work and — on `wss://` — the TV
/// returns a token we hand back so the caller can persist it and avoid
/// re-prompting.
///
/// This type owns only the transport and command encoding. It reports state
/// through closures instead of driving the UI, so the view model stays the
/// single source of truth (and the client stays easy to reason about / test).
@MainActor
public final class SamsungTVClient: NSObject, TVClient {

    public var onStateChange: ((ConnectionState) -> Void)?
    public var onCredential: ((String) -> Void)?
    public var onMessage: ((String) -> Void)?

    private var transport: WebSocketTransport?
    private let transportFactory: ((URL) -> WebSocketTransport)?
    private let trustPolicy = SamsungTVTrustPolicy()
    private lazy var session: URLSession = {
        // A delegate is required to accept the TV's self-signed cert on wss.
        URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }()

    // Name shown on the TV's authorization prompt. Sent Base64-encoded.
    private let appName = "Soma TV Remote"
    private var device: TVDevice?

    // Automatic reconnection with capped exponential backoff.
    private var shouldReconnect = false
    private var reconnectAttempts = 0
    private var reconnectTask: Task<Void, Never>?
    private let maxReconnectDelay: TimeInterval = 30

    private var state: ConnectionState = .disconnected {
        didSet { onStateChange?(state) }
    }

    /// `transportFactory` is a test seam — pass one to inject a fake
    /// transport instead of opening a real socket. Production callers should
    /// omit it.
    public init(transportFactory: ((URL) -> WebSocketTransport)? = nil) {
        self.transportFactory = transportFactory
        super.init()
    }

    // MARK: - Connection lifecycle

    public func connect(to device: TVDevice) {
        let ip = device.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ip.isEmpty else {
            state = .error("Enter the TV IP address")
            return
        }
        self.device = device
        shouldReconnect = true
        reconnectAttempts = 0
        openSocket()
    }

    public func disconnect() {
        shouldReconnect = false
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempts = 0
        cancelTransport()
        state = .disconnected
    }

    private func openSocket() {
        guard let device else { return }
        let ip = device.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)

        // The app name must be Base64 encoded in the `name` query parameter.
        let encodedName = Data(appName.utf8).base64EncodedString()
        let scheme = device.useSecure ? "wss" : "ws"
        let port   = device.useSecure ? 8002 : 8001

        var urlString = "\(scheme)://\(ip):\(port)/api/v2/channels/samsung.remote.control?name=\(encodedName)"
        if let credential = device.credential, !credential.isEmpty {
            urlString += "&token=\(credential)"
        }
        guard let url = URL(string: urlString) else {
            state = .error("Invalid URL")
            return
        }

        cancelTransport()
        trustPolicy.setAllowedHost(device.useSecure ? ip : nil, port: port)
        state = (device.credential?.isEmpty ?? true) ? .awaitingAuthorization : .connecting

        let transport = transportFactory?(url) ?? URLSessionWebSocketTransport(task: session.webSocketTask(with: url))
        self.transport = transport
        receive()
    }

    private func cancelTransport() {
        transport?.cancel()
        transport = nil
        trustPolicy.setAllowedHost(nil, port: nil)
    }

    // MARK: - Commands

    public func send(_ command: RemoteCommand) {
        guard let key = RemoteKey(command) else {
            onMessage?("Not supported on this TV")
            return
        }
        guard let transport, state.isConnected else {
            onMessage?("Not connected")
            return
        }
        let payload: [String: Any] = [
            "method": "ms.remote.control",
            "params": [
                "Cmd": "Click",
                "DataOfCmd": key.rawValue,
                "Option": "false",
                "TypeOfRemote": "SendRemoteKey",
            ],
        ]
        sendJSON(payload, on: transport)
    }

    /// Sends a string to the field currently focused on the TV.
    public func sendText(_ text: String) {
        guard let transport, state.isConnected else {
            onMessage?("Not connected")
            return
        }
        let encoded = Data(text.utf8).base64EncodedString()
        let payload: [String: Any] = [
            "method": "ms.remote.control",
            "params": [
                "Cmd": encoded,
                "DataOfCmd": "base64",
                "TypeOfRemote": "SendInputString",
            ],
        ]
        sendJSON(payload, on: transport)
    }

    private func sendJSON(_ payload: [String: Any], on transport: WebSocketTransport) {
        guard
            let data = try? JSONSerialization.data(withJSONObject: payload),
            let json = String(data: data, encoding: .utf8)
        else {
            onMessage?("Couldn't encode the command")
            return
        }
        transport.send(json) { [weak self] error in
            guard let error else { return }
            Task { @MainActor in self?.onMessage?("Send error: \(error.localizedDescription)") }
        }
    }

    // MARK: - App launch (REST)

    /// Launches a Smart TV app by id. Reports a clear message if the TV
    /// rejects it or the app isn't installed — never fails silently.
    public func launchApp(_ app: TVApp) {
        guard let device else {
            onMessage?("Not connected")
            return
        }
        let ip = device.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: "http://\(ip):8001/api/v2/applications/\(app.appID)") else {
            onMessage?("Invalid app URL")
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 5

        session.dataTask(with: request) { [weak self] _, response, error in
            Task { @MainActor in
                if let error {
                    self?.onMessage?("Couldn't open \(app.name): \(error.localizedDescription)")
                } else if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                    self?.onMessage?("\(app.name) isn't available on this TV")
                } else {
                    self?.onMessage?("Opening \(app.name)…")
                }
            }
        }.resume()
    }

    // MARK: - Receiving

    private func receive() {
        transport?.receive { [weak self] result in
            // The completion may run off the main actor; hop back before
            // touching any state and before scheduling the next receive.
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let text):
                    self.handleMessage(text)
                    self.receive() // keep listening
                case .failure(let error):
                    self.handleFailure(error)
                }
            }
        }
    }

    private func handleMessage(_ text: String) {
        // The TV emits `ms.channel.connect` once authorized and ready; on
        // secure connections that payload also carries a reusable token.
        if text.contains("ms.channel.connect") {
            reconnectAttempts = 0
            state = .connected
            extractCredential(from: text)
        } else if text.contains("ms.channel.unauthorized") {
            state = .unauthorized
        }
    }

    private func handleFailure(_ error: Error) {
        transport = nil
        guard shouldReconnect else {
            state = .disconnected
            return
        }
        scheduleReconnect()
    }

    private func scheduleReconnect() {
        reconnectAttempts += 1
        let delay = min(maxReconnectDelay, pow(2.0, Double(min(reconnectAttempts, 5))))
        state = .connecting
        onMessage?("Connection lost. Reconnecting… (attempt \(reconnectAttempts))")

        reconnectTask?.cancel()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, !Task.isCancelled, self.shouldReconnect else { return }
            self.openSocket()
        }
    }

    private func extractCredential(from text: String) {
        guard
            let data = text.data(using: .utf8),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let payload = root["data"] as? [String: Any],
            let token = payload["token"] as? String
        else { return }
        onCredential?(token)
    }
}

// MARK: - Self-signed certificate handling (wss)

extension SamsungTVClient: URLSessionDelegate {
    nonisolated public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        // Samsung TVs use a self-signed certificate on the secure remote port.
        // Accept it only for the selected TV, not for every URLSession request.
        guard
            challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
            let trust = challenge.protectionSpace.serverTrust,
            trustPolicy.allows(challenge.protectionSpace)
        else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}

private final class SamsungTVTrustPolicy: @unchecked Sendable {
    private let lock = NSLock()
    private var allowedHost: String?
    private var allowedPort: Int?

    func setAllowedHost(_ host: String?, port: Int?) {
        lock.lock()
        allowedHost = host
        allowedPort = port
        lock.unlock()
    }

    func allows(_ protectionSpace: URLProtectionSpace) -> Bool {
        lock.lock()
        let host = allowedHost
        let port = allowedPort
        lock.unlock()

        return host == protectionSpace.host && port == protectionSpace.port && port == 8002
    }
}
