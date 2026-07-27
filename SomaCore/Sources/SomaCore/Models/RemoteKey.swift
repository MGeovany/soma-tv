import Foundation

/// Samsung remote key codes — the `DataOfCmd` value of a `SendRemoteKey`
/// command. Only the keys the UI uses are listed; add more as needed.
enum RemoteKey: String {
    // Navigation
    case up    = "KEY_UP"
    case down  = "KEY_DOWN"
    case left  = "KEY_LEFT"
    case right = "KEY_RIGHT"
    case ok    = "KEY_ENTER"

    // System
    case home   = "KEY_HOME"
    case back   = "KEY_RETURN"
    case menu   = "KEY_MENU"
    case exit   = "KEY_EXIT"
    case source = "KEY_SOURCE"

    // Media
    case playPause   = "KEY_PLAY_BACK"   // toggles on most Tizen TVs
    case stop        = "KEY_STOP"
    case rewind      = "KEY_REWIND"       // seek backward (hold-style)
    case fastForward = "KEY_FF"           // seek forward (hold-style)
    case previous    = "KEY_PREVIOUS"     // skip to previous track/chapter
    case next        = "KEY_NEXT"         // skip to next track/chapter

    // Volume
    case volumeUp   = "KEY_VOLUP"
    case volumeDown = "KEY_VOLDOWN"
    case mute       = "KEY_MUTE"

    // Channels
    case channelUp   = "KEY_CHUP"
    case channelDown = "KEY_CHDOWN"
    case channelList = "KEY_CH_LIST"
    case preChannel  = "KEY_PRECH"

    // Power
    case power = "KEY_POWER"

    // Sources
    case tv    = "KEY_TV"
    case hdmi1 = "KEY_HDMI1"
    case hdmi2 = "KEY_HDMI2"
    case hdmi3 = "KEY_HDMI3"
    case hdmi4 = "KEY_HDMI4"

    // Digits (direct channel entry)
    case digit0 = "KEY_0"
    case digit1 = "KEY_1"
    case digit2 = "KEY_2"
    case digit3 = "KEY_3"
    case digit4 = "KEY_4"
    case digit5 = "KEY_5"
    case digit6 = "KEY_6"
    case digit7 = "KEY_7"
    case digit8 = "KEY_8"
    case digit9 = "KEY_9"

    /// Maps a brand-agnostic command to its Samsung key code, if Samsung
    /// supports it directly (digits always do — `KEY_0` … `KEY_9`).
    init?(_ command: RemoteCommand) {
        switch command {
        case .up:            self = .up
        case .down:          self = .down
        case .left:          self = .left
        case .right:         self = .right
        case .ok:            self = .ok
        case .home:          self = .home
        case .back:          self = .back
        case .menu:          self = .menu
        case .exit:          self = .exit
        case .source:        self = .source
        case .playPause:     self = .playPause
        case .stop:          self = .stop
        case .rewind:        self = .rewind
        case .fastForward:   self = .fastForward
        case .previous:      self = .previous
        case .next:          self = .next
        case .volumeUp:      self = .volumeUp
        case .volumeDown:    self = .volumeDown
        case .mute:          self = .mute
        case .channelUp:     self = .channelUp
        case .channelDown:   self = .channelDown
        case .channelList:   self = .channelList
        case .preChannel:    self = .preChannel
        case .power:         self = .power
        case .tv:            self = .tv
        case .hdmi1:         self = .hdmi1
        case .hdmi2:         self = .hdmi2
        case .hdmi3:         self = .hdmi3
        case .hdmi4:         self = .hdmi4
        case .digit(let character):
            guard character.isNumber, let key = RemoteKey(rawValue: "KEY_\(character)") else { return nil }
            self = key
        }
    }
}
