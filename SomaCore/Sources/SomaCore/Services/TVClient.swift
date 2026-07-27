import Foundation

/// The brand-agnostic surface `TVControllerViewModel` talks to. Each brand
/// (Samsung, LG) has its own concrete implementation that owns the transport
/// and command encoding, reporting back through closures so the view model
/// stays the single source of truth for UI state.
@MainActor
public protocol TVClient: AnyObject {
    /// Connection / authorization state changes.
    var onStateChange: ((ConnectionState) -> Void)? { get set }
    /// A freshly issued pairing credential (Samsung token or LG client-key).
    var onCredential: ((String) -> Void)? { get set }
    /// Non-fatal, transient notices (e.g. "app not available", "reconnecting").
    var onMessage: ((String) -> Void)? { get set }

    func connect(to device: TVDevice)
    func disconnect()
    func send(_ command: RemoteCommand)
    func sendText(_ text: String)
    func launchApp(_ app: TVApp)
}
