import Foundation

/// A brand-agnostic remote command. The UI and view model only ever deal in
/// `RemoteCommand` — each `TVClient` maps it to its own brand's wire format
/// (Samsung's `KEY_*` codes, LG's `ssap://` requests and button names).
public enum RemoteCommand: Equatable {
    // Navigation
    case up, down, left, right, ok

    // System
    case home, back, menu, exit, source

    // Media
    case playPause, stop, rewind, fastForward, previous, next

    // Volume
    case volumeUp, volumeDown, mute

    // Channels
    case channelUp, channelDown, channelList, preChannel

    // Power
    case power

    // Sources
    case tv, hdmi1, hdmi2, hdmi3, hdmi4

    /// A numeric command (0…9) for direct channel entry. Callers are expected
    /// to have already verified `character.isNumber`.
    case digit(Character)
}
