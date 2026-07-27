import SwiftUI
import SomaCore

@main
struct SomaApp: App {
    // Single source of truth shared by the menu-bar remote and the main window.
    @StateObject private var vm: TVControllerViewModel
    // macOS-only: global keyboard shortcut settings and registration.
    @StateObject private var hotKeys: MacHotKeyCoordinator

    init() {
        let vm = TVControllerViewModel()
        _vm = StateObject(wrappedValue: vm)
        _hotKeys = StateObject(wrappedValue: MacHotKeyCoordinator(vm: vm, settings: SettingsStore()))
    }

    var body: some Scene {
        // Compact remote that lives in the macOS menu bar (top-right).
        MenuBarExtra {
            MenuBarView(vm: vm)
        } label: {
            Image(systemName: vm.state.isConnected ? "av.remote.fill" : "av.remote")
        }
        .menuBarExtraStyle(.window)

        // Main window for configuration and device selection.
        Window("Soma TV Remote", id: "main") {
            ContentView(vm: vm, hotKeys: hotKeys)
        }
        .defaultSize(width: Theme.windowWidth, height: 620)
        .windowResizability(.contentSize)
    }
}
