import SwiftUI
import SomaCore

/// Root tab bar: Remote, Apps, Devices and Settings — the mobile shell.
struct RootView: View {
    @ObservedObject var vm: TVControllerViewModel

    var body: some View {
        TabView {
            screen { RemoteControlView(vm: vm) }
                .tabItem { Label("Remote", systemImage: "av.remote.fill") }

            screen { AppsScreen(vm: vm) }
                .tabItem { Label("Apps", systemImage: "square.grid.2x2.fill") }

            screen { DevicesView(vm: vm) }
                .tabItem { Label("Devices", systemImage: "tv") }

            screen { SettingsView(vm: vm) }
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.light)
    }

    /// Wraps a screen with the ambient background behind a safe-area-aware body.
    private func screen<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            AmbientBackground()
            content()
        }
    }
}

/// Launchable Smart TV apps, as its own tab.
private struct AppsScreen: View {
    @ObservedObject var vm: TVControllerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Apps")
                    .font(Theme.ui(22, weight: .bold))
                    .foregroundColor(Theme.textPrimary)

                StatusBadge(state: vm.state)

                AppsGridView(brand: vm.deviceStore.selected?.brand ?? .samsung) { vm.launch($0) }
                    .disabled(!vm.isConnected)
            }
            .padding(20)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }
}
