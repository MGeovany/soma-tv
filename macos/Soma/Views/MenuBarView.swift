import SwiftUI
import SomaCore
import AppKit

/// Compact remote shown from the macOS menu bar.
struct MenuBarView: View {
    @ObservedObject var vm: TVControllerViewModel
    @Environment(\.openWindow) private var openWindow

    @State private var showTextInput = false

    var body: some View {
        ZStack {
            MinimalPanelBackground()

            ScrollView {
                VStack(spacing: 14) {
                    headerBar
                    StatusBadge(state: vm.state)

                    Group {
                        controlCluster
                        NavigationPadView(onKey: { vm.send($0) }, compact: true)
                        utilityRow
                    }
                    .disabled(!vm.isConnected)

                    if !vm.notice.isEmpty {
                        Text(vm.notice)
                            .font(Theme.caption(10))
                            .foregroundColor(Theme.textMuted)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    footer
                }
                .padding(12)
            }
        }
        .foregroundColor(Theme.textPrimary)
        .tint(Theme.accent)
        .preferredColorScheme(.light)
        .frame(width: Theme.contentPaneWidth, height: 640)
        .fixedSize()
        .sheet(isPresented: $showTextInput) {
            TextInputModal { vm.sendText($0) }
        }
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            RemoteButton(symbol: "power", tint: .power, size: 40) {
                if vm.isConnected { vm.powerOff() } else { vm.powerOn() }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(vm.deviceStore.selected?.displayName ?? "No device")
                    .font(Theme.ui(12, weight: .semibold))
                    .lineLimit(1)
                if !vm.state.isConnected {
                    Text(vm.state.title)
                        .font(Theme.caption(9))
                        .foregroundColor(Theme.textMuted)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            if !vm.isConnected {
                Button("Connect") { vm.toggleConnection() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(vm.deviceStore.selected == nil)
            }
        }
    }

    private var controlCluster: some View {
        HStack(alignment: .center, spacing: 8) {
            VolumeRocker { vm.send($0) }

            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    PillButton(symbol: "speaker.slash.fill", label: "Mute") { vm.send(.mute) }
                    PillButton(symbol: "escape", label: "Exit") { vm.send(.exit) }
                }
                HStack(spacing: 6) {
                    PillButton(symbol: "arrow.uturn.backward", label: "Back") { vm.send(.back) }
                    PillButton(symbol: "house.fill", label: "Home") { vm.send(.home) }
                }
            }
            .frame(maxWidth: .infinity)

            ChannelRocker { vm.send($0) }
        }
        .frame(height: 138)
    }

    private var utilityRow: some View {
        HStack(spacing: 8) {
            RemoteButton(symbol: "keyboard", label: "Keys", size: 44) { showTextInput = true }
            RemoteButton(symbol: "arrow.up.right.square", label: "Source", size: 44) { vm.send(.source) }
            RemoteButton(symbol: "playpause.fill", label: "Play", size: 44) { vm.send(.playPause) }
            RemoteButton(symbol: "line.3.horizontal", label: "Menu", size: 44) { vm.send(.menu) }
        }
        .frame(maxWidth: .infinity)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Rectangle()
                .fill(Theme.shadowDark.opacity(0.15))
                .frame(height: 1)

            HStack {
                Button("Open window") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.plain)
                .font(Theme.caption(11))
                .foregroundColor(Theme.textMuted)

                Spacer()

                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.textMuted)
            }
        }
    }
}

private struct TextInputModal: View {
    @Environment(\.dismiss) private var dismiss
    let onSend: (String) -> Void

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 14) {
                Text("Send text")
                    .font(Theme.ui(15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                TextInputBar { text in
                    onSend(text)
                    dismiss()
                }
                Button("Close") { dismiss() }
                    .buttonStyle(GhostButtonStyle())
                    .frame(maxWidth: .infinity)
            }
            .padding(18)
        }
        .foregroundColor(Theme.textPrimary)
        .tint(Theme.accent)
        .preferredColorScheme(.light)
        .frame(width: 320)
    }
}
