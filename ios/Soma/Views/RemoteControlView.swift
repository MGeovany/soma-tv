import SwiftUI
import SomaCore

/// The full remote — light neumorphic layout: power + device up top, VOL/CH
/// rockers around the system pills, a switchable navigation pad and a row of
/// utility keys.
struct RemoteControlView: View {
    @ObservedObject var vm: TVControllerViewModel

    @State private var showKeyboard = false

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                header

                StatusBadge(state: vm.state)

                Group {
                    controlCluster
                    NavigationPadView { vm.send($0) }
                    utilityRow
                }
                .disabled(!vm.isConnected)
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)
            .padding(.bottom, 30)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay(alignment: .bottom) { noticeBar }
        .sheet(isPresented: $showKeyboard) { keyboardSheet }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            RemoteButton(symbol: "power", tint: .power, size: 54) {
                if vm.isConnected { vm.powerOff() } else { vm.powerOn() }
            }
            .accessibilityLabel(vm.isConnected ? "Power off" : "Power on")

            Spacer(minLength: 0)

            if !vm.isConnected {
                Button(vm.state.isBusy ? "Connecting…" : "Connect") { vm.toggleConnection() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(vm.deviceStore.selected == nil || vm.state.isBusy)
                    .padding(.top, 8)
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
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 54, height: 54)
                .background(GlassButtonBackground(tint: .neutral, circular: true))
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(vm.isConnected ? Theme.success : Theme.textSubtle)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(Theme.canvas, lineWidth: 2))
                        .offset(x: -2, y: 2)
                }
        }
        .disabled(vm.deviceStore.devices.isEmpty)
        .accessibilityLabel("TV: \(vm.deviceStore.selected?.displayName ?? "none")")
    }

    // MARK: Rockers + system pills

    private var controlCluster: some View {
        HStack(alignment: .center, spacing: 16) {
            VolumeRocker { vm.send($0) }

            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    PillButton(symbol: "speaker.slash.fill", label: "Mute") { vm.send(.mute) }
                    PillButton(symbol: "escape", label: "Exit") { vm.send(.exit) }
                }
                HStack(spacing: 12) {
                    PillButton(symbol: "arrow.uturn.backward", label: "Back") { vm.send(.back) }
                    PillButton(symbol: "house.fill", label: "Home") { vm.send(.home) }
                }
            }
            .frame(maxWidth: .infinity)

            ChannelRocker { vm.send($0) }
        }
        .frame(height: 168)
    }

    // MARK: Utility keys

    private var utilityRow: some View {
        HStack(spacing: 14) {
            RemoteButton(symbol: "keyboard", label: "Keyboard") { showKeyboard = true }
            RemoteButton(symbol: "arrow.up.right.square", label: "Source") { vm.send(.source) }
            RemoteButton(symbol: "playpause.fill", label: "Play") { vm.send(.playPause) }
            RemoteButton(symbol: "line.3.horizontal", label: "Menu") { vm.send(.menu) }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Keyboard sheet

    private var keyboardSheet: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 14) {
                Text("Send text to the TV")
                    .font(Theme.ui(16, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                TextInputBar { vm.sendText($0) }
                Spacer(minLength: 0)
            }
            .padding(22)
        }
        .presentationDetents([.height(230)])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.light)
    }

    // MARK: Notice

    @ViewBuilder
    private var noticeBar: some View {
        if !vm.notice.isEmpty {
            Text(vm.notice)
                .font(Theme.ui(12, weight: .medium))
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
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
                .padding(.bottom, 12)
                .transition(.opacity)
        }
    }
}
