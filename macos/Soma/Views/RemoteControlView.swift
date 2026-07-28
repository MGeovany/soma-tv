import SwiftUI
import SomaCore

/// The full remote — light neumorphic layout scaled for the narrow macOS pane.
struct RemoteControlView: View {
    @ObservedObject var vm: TVControllerViewModel

    @State private var showKeyboard = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                StatusBadge(state: vm.state)

                Group {
                    controlCluster
                    NavigationPadView(onKey: { vm.send($0) }, compact: true)
                    utilityRow
                }
                .disabled(!vm.isConnected)

                SectionCard("Input") {
                    TextInputBar { vm.sendText($0) }
                }
                .disabled(!vm.isConnected)
            }
            .frame(maxWidth: Theme.columnWidth)
            .padding(.horizontal, Theme.contentPaddingH)
            .padding(.vertical, 12)
        }
        .overlay(alignment: .bottom) { noticeBar }
        .sheet(isPresented: $showKeyboard) { keyboardSheet }
    }

    private var header: some View {
        HStack(alignment: .top) {
            RemoteButton(symbol: "power", tint: .power, size: 44) {
                if vm.isConnected { vm.powerOff() } else { vm.powerOn() }
            }
            .accessibilityLabel(vm.isConnected ? "Power off" : "Power on")

            Spacer(minLength: 0)

            if !vm.isConnected {
                Button(vm.state.isBusy ? "Connecting…" : "Connect") { vm.toggleConnection() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(vm.deviceStore.selected == nil || vm.state.isBusy)
                    .padding(.top, 6)
                Spacer(minLength: 0)
            }

            deviceMenu
        }
    }

    private var deviceMenu: some View {
        Menu {
            ForEach(vm.deviceStore.devices) { device in
                Button {
                    vm.connect(to: device)
                } label: {
                    if vm.deviceStore.selectedID == device.id {
                        Label(device.displayName, systemImage: "checkmark")
                    } else {
                        Text(device.displayName)
                    }
                }
            }
            if vm.isConnected {
                Divider()
                Button("Disconnect", role: .destructive) { vm.toggleConnection() }
            }
        } label: {
            Image(systemName: "tv")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(GlassButtonBackground(tint: .neutral, circular: true))
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(vm.isConnected ? Theme.success : Theme.textSubtle)
                        .frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(Theme.canvas, lineWidth: 1.5))
                        .offset(x: -1, y: 1)
                }
        }
        .menuStyle(.borderlessButton)
        .disabled(vm.deviceStore.devices.isEmpty)
        .accessibilityLabel("TV: \(vm.deviceStore.selected?.displayName ?? "none")")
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
            RemoteButton(symbol: "keyboard", label: "Keys", size: 44) { showKeyboard = true }
            RemoteButton(symbol: "arrow.up.right.square", label: "Source", size: 44) { vm.send(.source) }
            RemoteButton(symbol: "playpause.fill", label: "Play", size: 44) { vm.send(.playPause) }
            RemoteButton(symbol: "line.3.horizontal", label: "Menu", size: 44) { vm.send(.menu) }
        }
        .frame(maxWidth: .infinity)
    }

    private var keyboardSheet: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 12) {
                Text("Send text to the TV")
                    .font(Theme.ui(15, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                TextInputBar { vm.sendText($0) }
                Spacer(minLength: 0)
            }
            .padding(18)
        }
        .frame(width: 320, height: 180)
    }

    @ViewBuilder
    private var noticeBar: some View {
        if !vm.notice.isEmpty {
            Text(vm.notice)
                .font(Theme.caption(11, weight: .medium))
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(colors: [Theme.faceTop, Theme.faceBottom],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing)
                        )
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.9), lineWidth: 1))
                        .softShadow()
                )
                .padding(.bottom, 10)
        }
    }
}
