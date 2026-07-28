import SwiftUI
import SomaCore

/// A grid of launchable Smart TV apps (YouTube, Netflix, Prime Video, …).
struct AppsGridView: View {
    var brand: TVBrand = .samsung
    let onLaunch: (TVApp) -> Void

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(TVApp.presets(for: brand)) { app in
                RemoteButton(symbol: app.symbolName, label: app.name) { onLaunch(app) }
            }
        }
    }
}
