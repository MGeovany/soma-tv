import SwiftUI
import SomaCore

/// Main window shell: a narrow neumorphic navigation rail and the selected screen.
struct ContentView: View {
    @ObservedObject var vm: TVControllerViewModel
    @ObservedObject var hotKeys: MacHotKeyCoordinator
    @State private var section: Section = .control

    enum Section: String, CaseIterable, Identifiable {
        case control, apps, devices, settings
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .control:  return "av.remote"
            case .apps:     return "square.grid.2x2"
            case .devices:  return "tv"
            case .settings: return "gearshape"
            }
        }
        var title: String {
            switch self {
            case .control:  return "Remote"
            case .apps:     return "Apps"
            case .devices:  return "Devices"
            case .settings: return "Settings"
            }
        }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            HStack(spacing: 0) {
                rail
                content
            }
        }
        .foregroundColor(Theme.textPrimary)
        .tint(Theme.accent)
        .preferredColorScheme(.light)
        .frame(width: activeWindowWidth)
        .frame(minHeight: 580, idealHeight: 640)
        .fixedSize(horizontal: true, vertical: false)
        .background(WindowWidthSync(width: activeWindowWidth))
    }

    private var activeContentWidth: CGFloat {
        switch section {
        case .control: Theme.contentPaneWidth
        case .apps, .devices, .settings: Theme.wideContentPaneWidth
        }
    }

    private var activeWindowWidth: CGFloat {
        Theme.railWidth + activeContentWidth
    }

    // MARK: - Navigation rail

    private var rail: some View {
        VStack(spacing: 6) {
            ForEach(Section.allCases) { item in
                railButton(item)
            }
            Spacer(minLength: 0)
            LiveDot(color: vm.state.isConnected ? Theme.success : Theme.textSubtle)
        }
        .padding(.horizontal, 8)
        .padding(.top, 32)
        .padding(.bottom, 14)
        .frame(width: Theme.railWidth)
        .background(GlassRailBackground())
    }

    private func railButton(_ item: Section) -> some View {
        let selected = section == item
        return Button {
            section = item
        } label: {
            Image(systemName: item.symbol)
                .font(.system(size: 15, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(selected ? Theme.accent : Theme.textMuted)
                .frame(width: 36, height: 36)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                               startPoint: .topLeading,
                                               endPoint: .bottomTrailing)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                            )
                            .softShadow()
                    }
                }
        }
        .buttonStyle(.plain)
        .help(item.title)
        .accessibilityLabel(Text(item.title))
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        Group {
            switch section {
            case .control:  RemoteControlView(vm: vm)
            case .apps:     AppsScreen(vm: vm)
            case .devices:  DevicesView(vm: vm)
            case .settings: SettingsView(vm: vm, hotKeys: hotKeys)
            }
        }
        .frame(width: activeContentWidth)
    }
}

private struct AppsScreen: View {
    @ObservedObject var vm: TVControllerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Apps")
                    .font(Theme.heading(20, weight: .bold))
                    .foregroundColor(Theme.textPrimary)

                StatusBadge(state: vm.state)

                AppsGridView(brand: vm.deviceStore.selected?.brand ?? .samsung) { vm.launch($0) }
                    .disabled(!vm.isConnected)
            }
            .padding(16)
            .frame(maxWidth: Theme.wideColumnWidth)
            .frame(maxWidth: .infinity)
        }
    }
}
