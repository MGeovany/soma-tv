import Foundation

/// Talks to an LG Smart TV over the local webOS WebSocket protocol.
///
/// webOS uses two sockets: a "control" socket for `register` (pairing) and
/// `ssap://` request/response commands, and a separate "pointer/button"
/// socket (its address handed to us by `getPointerInputSocket`) for d-pad
/// and other button presses, using a lightweight plain-text framing instead
/// of JSON. The first pairing makes the TV show an on-screen authorization
/// prompt; once accepted, the TV returns a reusable `client-key` we hand back
/// so the caller can persist it and avoid re-prompting.
///
/// A handful of `RemoteCommand` cases (`source`, `channelList`, `preChannel`,
/// `previous`, `next`, `tv`, `hdmi1`–`hdmi4`) have no confidently-documented
/// webOS equivalent reachable from a single request, so they surface a clear
/// "not supported" message instead of guessing at protocol details that
/// can't be verified without physical LG hardware to test against.
@MainActor
public final class LGTVClient: NSObject, TVClient {

    public var onStateChange: ((ConnectionState) -> Void)?
    public var onCredential: ((String) -> Void)?
    public var onMessage: ((String) -> Void)?

    private var control: WebSocketTransport?
    private var pointer: PointerSocketState = .closed
    private let transportFactory: ((URL) -> WebSocketTransport)?
    private let trustPolicy = LGTVTrustPolicy()
    private lazy var session: URLSession = {
        URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }()

    private var device: TVDevice?
    private var registerRequestID: String?
    private var nextID = 0
    private var pendingRequests: [String: (LGResult) -> Void] = [:]

    /// A lighter-weight stand-in for `Result` — the failure side is just a
    /// human-readable message from the TV, not a real `Error`.
    private enum LGResult {
        case success([String: Any])
        case failure(String)
    }

    private var shouldReconnect = false
    private var reconnectAttempts = 0
    private var reconnectTask: Task<Void, Never>?
    private let maxReconnectDelay: TimeInterval = 30

    private var state: ConnectionState = .disconnected {
        didSet { onStateChange?(state) }
    }

    private enum PointerSocketState {
        case closed
        case opening(pending: [String])
        case open(WebSocketTransport)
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
        openControlSocket()
    }

    public func disconnect() {
        shouldReconnect = false
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectAttempts = 0
        closeSockets()
        state = .disconnected
    }

    private func openControlSocket() {
        guard let device else { return }
        let ip = device.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let scheme = device.useSecure ? "wss" : "ws"
        let port = device.useSecure ? 3001 : 3000

        guard let url = URL(string: "\(scheme)://\(ip):\(port)") else {
            state = .error("Invalid URL")
            return
        }

        closeSockets()
        trustPolicy.setAllowedHost(device.useSecure ? ip : nil)
        state = (device.credential?.isEmpty ?? true) ? .awaitingAuthorization : .connecting

        let transport = transportFactory?(url) ?? URLSessionWebSocketTransport(task: session.webSocketTask(with: url))
        control = transport
        receive(on: transport)
        register(existingCredential: device.credential)
    }

    private func closeSockets() {
        control?.cancel()
        control = nil
        if case .open(let transport) = pointer { transport.cancel() }
        pointer = .closed
        pendingRequests.removeAll()
        trustPolicy.setAllowedHost(nil)
    }

    // MARK: - Pairing

    private func register(existingCredential: String?) {
        let id = issueID()
        registerRequestID = id
        let manifest: [String: Any] = [
            "manifestVersion": 1,
            "appId": "com.soma.tvremote",
            "vendor": "Soma",
            "permissions": [
                "LAUNCH", "LAUNCH_WEBAPP", "APP_TO_APP", "CLOSE",
                "CONTROL_AUDIO", "CONTROL_INPUT_TEXT", "CONTROL_INPUT_MEDIA_RECORDING",
                "CONTROL_INPUT_MEDIA_PLAYBACK", "CONTROL_INPUT_TV", "CONTROL_POWER",
                "READ_APP_STATUS", "READ_CURRENT_CHANNEL", "READ_INPUT_DEVICE_LIST",
                "READ_NETWORK_STATE", "READ_RUNNING_APPS", "READ_TV_CHANNEL_LIST",
                "WRITE_NOTIFICATION_TOAST",
            ],
        ]
        var payload: [String: Any] = [
            "forcePairing": false,
            "pairingType": "PROMPT",
            "manifest": manifest,
        ]
        if let existingCredential, !existingCredential.isEmpty {
            payload["client-key"] = existingCredential
        }
        sendJSON(["type": "register", "id": id, "payload": payload])
    }

    // MARK: - Commands

    public func send(_ command: RemoteCommand) {
        guard state.isConnected else {
            onMessage?("Not connected")
            return
        }
        switch action(for: command) {
        case .button(let name):
            sendButton(name)
        case .ssap(let uri):
            request(uri, payload: [:])
        case .unsupported:
            onMessage?("Not supported on this TV")
        }
    }

    /// Sends text to the field currently focused on the TV.
    public func sendText(_ text: String) {
        guard state.isConnected else {
            onMessage?("Not connected")
            return
        }
        request("ssap://com.webos.service.ime/insertText", payload: ["text": text, "replace": 0])
    }

    /// Launches a Smart TV app by id. Reports a clear message if the TV
    /// rejects it or the app isn't installed — never fails silently.
    public func launchApp(_ app: TVApp) {
        guard state.isConnected else {
            onMessage?("Not connected")
            return
        }
        request("ssap://system.launcher/launch", payload: ["id": app.appID]) { [weak self] result in
            switch result {
            case .success:
                self?.onMessage?("Opening \(app.name)…")
            case .failure(let message):
                self?.onMessage?("Couldn't open \(app.name): \(message)")
            }
        }
    }

    /// Internal (not private) so tests can verify the command mapping
    /// directly instead of only through the socket frames it produces.
    enum CommandAction: Equatable {
        case button(String)
        case ssap(uri: String)
        case unsupported
    }

    func action(for command: RemoteCommand) -> CommandAction {
        switch command {
        case .up:            return .button("UP")
        case .down:          return .button("DOWN")
        case .left:          return .button("LEFT")
        case .right:         return .button("RIGHT")
        case .ok:            return .button("ENTER")
        case .home:          return .button("HOME")
        case .back:          return .button("BACK")
        case .menu:          return .button("MENU")
        case .exit:          return .button("EXIT")
        case .mute:          return .button("MUTE")
        case .playPause:     return .ssap(uri: "ssap://media.controls/play")
        case .stop:          return .ssap(uri: "ssap://media.controls/stop")
        case .rewind:        return .ssap(uri: "ssap://media.controls/rewind")
        case .fastForward:   return .ssap(uri: "ssap://media.controls/fastForward")
        case .volumeUp:      return .ssap(uri: "ssap://audio/volumeUp")
        case .volumeDown:    return .ssap(uri: "ssap://audio/volumeDown")
        case .channelUp:     return .ssap(uri: "ssap://tv/channelUp")
        case .channelDown:   return .ssap(uri: "ssap://tv/channelDown")
        case .power:         return .ssap(uri: "ssap://system/turnOff")
        case .digit(let character) where character.isNumber:
            return .button(String(character))
        case .source, .channelList, .preChannel, .previous, .next,
             .tv, .hdmi1, .hdmi2, .hdmi3, .hdmi4, .digit:
            return .unsupported
        }
    }

    // MARK: - ssap:// request/response (control socket)

    private func request(_ uri: String,
                          payload: [String: Any],
                          completion: ((LGResult) -> Void)? = nil) {
        guard let control else {
            onMessage?("Not connected")
            return
        }
        let id = issueID()
        if let completion { pendingRequests[id] = completion }
        var message: [String: Any] = ["type": "request", "id": id, "uri": uri]
        if !payload.isEmpty { message["payload"] = payload }
        sendJSON(message, on: control)
    }

    private func sendJSON(_ payload: [String: Any]) {
        guard let control else { return }
        sendJSON(payload, on: control)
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

    private func issueID() -> String {
        nextID += 1
        return "soma_\(nextID)"
    }

    // MARK: - Pointer/button socket

    private func sendButton(_ name: String) {
        switch pointer {
        case .open(let transport):
            sendButtonFrame(name, on: transport)
        case .opening(let pending):
            pointer = .opening(pending: pending + [name])
        case .closed:
            pointer = .opening(pending: [name])
            request("ssap://com.webos.service.networkinput/getPointerInputSocket", payload: [:]) { [weak self] result in
                self?.handlePointerSocketResponse(result)
            }
        }
    }

    private func handlePointerSocketResponse(_ result: LGResult) {
        guard case .opening(let pending) = pointer else { return }
        switch result {
        case .failure(let message):
            pointer = .closed
            onMessage?("Couldn't open input socket: \(message)")
        case .success(let payload):
            guard
                let socketPath = payload["socketPath"] as? String,
                let url = URL(string: socketPath)
            else {
                pointer = .closed
                onMessage?("Couldn't open input socket")
                return
            }
            let transport = transportFactory?(url) ?? URLSessionWebSocketTransport(task: session.webSocketTask(with: url))
            pointer = .open(transport)
            receive(on: transport, isPointerSocket: true)
            for name in pending { sendButtonFrame(name, on: transport) }
        }
    }

    private func sendButtonFrame(_ name: String, on transport: WebSocketTransport) {
        transport.send("type:button\nname:\(name)\n\n") { [weak self] error in
            guard let error else { return }
            Task { @MainActor in self?.onMessage?("Send error: \(error.localizedDescription)") }
        }
    }

    // MARK: - Receiving

    private func receive(on transport: WebSocketTransport, isPointerSocket: Bool = false) {
        transport.receive { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let text):
                    if !isPointerSocket { self.handleMessage(text) }
                    self.receive(on: transport, isPointerSocket: isPointerSocket)
                case .failure(let error):
                    if isPointerSocket {
                        self.pointer = .closed
                    } else {
                        self.handleControlFailure(error)
                    }
                }
            }
        }
    }

    private func handleMessage(_ text: String) {
        guard
            let data = text.data(using: .utf8),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = root["type"] as? String,
            let id = root["id"] as? String
        else { return }

        switch type {
        case "registered":
            reconnectAttempts = 0
            state = .connected
            if let payload = root["payload"] as? [String: Any], let key = payload["client-key"] as? String {
                onCredential?(key)
            }
        case "response":
            let payload = (root["payload"] as? [String: Any]) ?? [:]
            pendingRequests.removeValue(forKey: id)?(.success(payload))
        case "error":
            let message = (root["error"] as? String) ?? "Unknown error"
            if id == registerRequestID {
                state = .unauthorized
            }
            pendingRequests.removeValue(forKey: id)?(.failure(message))
        default:
            break
        }
    }

    private func handleControlFailure(_ error: Error) {
        control = nil
        pendingRequests.removeAll()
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
            self.openControlSocket()
        }
    }
}

// MARK: - Self-signed certificate handling (wss)

extension LGTVClient: URLSessionDelegate {
    nonisolated public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        // webOS TVs use a self-signed certificate on the secure ports.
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

/// Unlike Samsung's fixed port 8002, LG's pointer socket is handed to us on
/// a TV-chosen port, so this only pins the host, not the port.
private final class LGTVTrustPolicy: @unchecked Sendable {
    private let lock = NSLock()
    private var allowedHost: String?

    func setAllowedHost(_ host: String?) {
        lock.lock()
        allowedHost = host
        lock.unlock()
    }

    func allows(_ protectionSpace: URLProtectionSpace) -> Bool {
        lock.lock()
        let host = allowedHost
        lock.unlock()
        return host != nil && host == protectionSpace.host
    }
}
