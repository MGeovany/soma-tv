import Foundation

/// A launchable Smart TV app, identified by its brand-specific app id —
/// Samsung's Tizen application id (launched over its REST API) or LG's
/// webOS app id (launched via `ssap://system.launcher/launch`).
public struct TVApp: Identifiable, Hashable, Sendable {
    public var id: String { appID }
    public let name: String
    public let appID: String
    public let symbolName: String

    public init(name: String, appID: String, symbolName: String) {
        self.name = name
        self.appID = appID
        self.symbolName = symbolName
    }

    /// Common apps and their Tizen ids. Ids are stable across most models,
    /// but if one isn't installed the TV replies with an error we surface.
    public static let samsungPresets: [TVApp] = [
        TVApp(name: "YouTube",     appID: "111299001912",  symbolName: "play.rectangle.fill"),
        TVApp(name: "Netflix",     appID: "11101200001",   symbolName: "film.fill"),
        TVApp(name: "Prime Video", appID: "3201512006785", symbolName: "play.tv.fill"),
        TVApp(name: "Disney+",     appID: "3201901017640", symbolName: "sparkles.tv.fill"),
        TVApp(name: "HBO Max",     appID: "3201601007230", symbolName: "h.square.fill"),
        TVApp(name: "Spotify",     appID: "3201606009684", symbolName: "music.note"),
    ]

    /// Common apps and their webOS ids. Ids are stable across most models,
    /// but if one isn't installed the TV replies with an error we surface.
    public static let lgPresets: [TVApp] = [
        TVApp(name: "YouTube",     appID: "youtube.leanback.v4",         symbolName: "play.rectangle.fill"),
        TVApp(name: "Netflix",     appID: "netflix",                     symbolName: "film.fill"),
        TVApp(name: "Prime Video", appID: "amazon",                      symbolName: "play.tv.fill"),
        TVApp(name: "Disney+",     appID: "com.disney.disneyplus-prod",  symbolName: "sparkles.tv.fill"),
        TVApp(name: "HBO Max",     appID: "hbomax",                      symbolName: "h.square.fill"),
        TVApp(name: "Spotify",     appID: "spotify-beehive",             symbolName: "music.note"),
    ]

    public static func presets(for brand: TVBrand) -> [TVApp] {
        switch brand {
        case .samsung: return samsungPresets
        case .lg:      return lgPresets
        }
    }
}
