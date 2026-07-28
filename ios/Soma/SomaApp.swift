import SwiftUI
import SomaCore
import UIKit

@main
struct SomaApp: App {
    @StateObject private var vm = TVControllerViewModel()

    init() { Self.configureAppearance() }

    var body: some Scene {
        WindowGroup {
            RootView(vm: vm)
        }
    }

    /// Light, translucent tab bar to match the soft UI.
    private static func configureAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialLight)
        appearance.backgroundColor = UIColor(red: 0.91, green: 0.92, blue: 0.95, alpha: 0.65)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}
