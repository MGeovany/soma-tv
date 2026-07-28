import SwiftUI

/// High-level connection / authorization state with a UI-friendly presentation.
///
/// The view layer never inspects raw socket state — it only reads this enum,
/// so connection, authorization and error conditions are always shown clearly
/// instead of failing silently.
public enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case awaitingAuthorization
    case connected
    case unauthorized
    case error(String)

    public var title: String {
        switch self {
        case .disconnected:          return "Disconnected"
        case .connecting:            return "Connecting…"
        case .awaitingAuthorization: return "Waiting for authorization on the TV…"
        case .connected:             return "Connected"
        case .unauthorized:          return "Not authorized — accept the prompt on the TV"
        case .error(let message):    return "Error: \(message)"
        }
    }

    public var symbolName: String {
        switch self {
        case .disconnected:                        return "tv.slash"
        case .connecting, .awaitingAuthorization:  return "dot.radiowaves.left.and.right"
        case .connected:                           return "tv"
        case .unauthorized:                        return "lock.trianglebadge.exclamationmark"
        case .error:                               return "exclamationmark.triangle"
        }
    }

    public var tint: Color {
        switch self {
        case .connected:                           return .green
        case .connecting, .awaitingAuthorization:  return .orange
        case .unauthorized, .error:                return .red
        case .disconnected:                        return .secondary
        }
    }

    public var isConnected: Bool { self == .connected }

    /// True while a connection attempt is in progress (show a spinner).
    public var isBusy: Bool {
        switch self {
        case .connecting, .awaitingAuthorization: return true
        default:                                  return false
        }
    }
}
