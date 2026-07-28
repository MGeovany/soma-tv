import SwiftUI
import SomaCore

/// Manage several TVs: add, edit, select, connect and remove. The current
/// selection and each TV's brand / IP / pairing credential / MAC are
/// persisted by `DeviceStore`.
struct DevicesView: View {
    @ObservedObject var vm: TVControllerViewModel

    @State private var editing: TVDevice?
    @State private var newDevice = TVDevice()
    @State private var isAdding = false
    @State private var isDiscovering = false
    @State private var pendingDiscovered: DiscoveredTV?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("TVs")
                        .font(Theme.heading(22, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Spacer()
                    Button { isDiscovering = true } label: {
                        Label("Scan", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button { newDevice = TVDevice(); isAdding = true } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                StatusBadge(state: vm.state)

                if vm.deviceStore.devices.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 8) {
                        ForEach(vm.deviceStore.devices) { device in
                            row(device)
                        }
                    }
                }
            }
            .padding(16)
        }
        .sheet(isPresented: $isAdding) {
            DeviceFormView(device: newDevice) { vm.deviceStore.add($0) }
        }
        .sheet(item: $editing) { device in
            DeviceFormView(device: device) { vm.deviceStore.update($0) }
        }
        .sheet(isPresented: $isDiscovering, onDismiss: presentAddFormForPendingDiscovery) {
            DiscoverTVsView { discovered in pendingDiscovered = discovered }
        }
    }

    /// Presenting the add-device sheet has to wait until the discovery sheet
    /// has fully dismissed — flipping both `isPresented` flags in the same
    /// tick would ask SwiftUI to present one sheet while another is still
    /// being torn down.
    private func presentAddFormForPendingDiscovery() {
        guard let discovered = pendingDiscovered else { return }
        pendingDiscovered = nil
        newDevice = TVDevice(name: discovered.name, brand: .lg, ipAddress: discovered.ipAddress)
        isAdding = true
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "tv.slash")
                .font(.largeTitle)
                .foregroundColor(Theme.textSubtle)
            Text("No saved TVs")
                .font(Theme.heading(15, weight: .semibold))
                .foregroundColor(Theme.textPrimary)
            Text("Add one with its IP address to get started.")
                .font(Theme.mono(11))
                .foregroundColor(Theme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .glassCard()
    }

    private func row(_ device: TVDevice) -> some View {
        let selected = vm.deviceStore.selectedID == device.id
        return HStack(spacing: 12) {
            Image(systemName: selected ? "checkmark.circle.fill" : "tv")
                .foregroundColor(selected ? Theme.accentBright : Theme.textMuted)
            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName)
                    .font(Theme.heading(14, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(device.brand.displayName) · \(device.ipAddress) · \(device.useSecure ? "wss" : "ws")")
                    .font(Theme.mono(10))
                    .foregroundColor(Theme.textMuted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Connect") { vm.connect(to: device) }
                .buttonStyle(GhostButtonStyle())
                .fixedSize(horizontal: true, vertical: false)
            Button { editing = device } label: { Image(systemName: "pencil") }
                .buttonStyle(.borderless)
                .foregroundColor(Theme.textMuted)
            Button { vm.deviceStore.remove(device) } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .foregroundColor(Theme.textMuted)
        }
        .padding(12)
        .glassCard(highlighted: selected)
    }
}

/// Add / edit form for a single TV.
struct DeviceFormView: View {
    @Environment(\.dismiss) private var dismiss
    @State var device: TVDevice
    let onSave: (TVDevice) -> Void

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 14) {
                Text("TV")
                    .font(Theme.heading(16, weight: .bold))
                    .foregroundColor(Theme.textPrimary)

                Picker("Brand", selection: $device.brand) {
                    ForEach(TVBrand.allCases) { brand in
                        Text(brand.displayName).tag(brand)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                field("Name", text: $device.name)
                field("IP address", text: $device.ipAddress)
                field("MAC (for Wake-on-LAN)", text: $device.macAddress)

                Toggle("Secure connection (\(securePortLabel))", isOn: $device.useSecure)
                    .font(Theme.heading(12))
                    .tint(Theme.accentBright)

                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(GhostButtonStyle())
                    Button("Save") { onSave(device); dismiss() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(device.ipAddress.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .padding(18)
        }
        .foregroundColor(Theme.textPrimary)
        .frame(width: 400)
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.heading(10, weight: .semibold))
                .textCase(.uppercase).tracking(0.6)
                .foregroundColor(Theme.textMuted)
            TextField("", text: text)
                .accessibilityLabel(Text(title))
                .font(Theme.mono(12))
                .glassField()
                .accessibilityLabel(Text(title))
        }
    }

    /// The secure-transport label shown next to the toggle — each brand uses
    /// a different fixed port for its `wss://`/`ws://` remote-control socket.
    private var securePortLabel: String {
        switch device.brand {
        case .samsung: return device.useSecure ? "wss · 8002" : "ws · 8001"
        case .lg:      return device.useSecure ? "wss · 3001" : "ws · 3000"
        }
    }
}

/// Scans the local network for LG TVs (via SSDP) and lets the user pick one
/// to prefill into the add-device form.
struct DiscoverTVsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isScanning = false
    @State private var results: [DiscoveredTV] = []
    let onSelect: (DiscoveredTV) -> Void

    var body: some View {
        ZStack {
            AmbientBackground()
            VStack(alignment: .leading, spacing: 14) {
                Text("Scan for LG TVs")
                    .font(Theme.heading(16, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Text("Make sure the TV is powered on and on the same Wi-Fi network.")
                    .font(Theme.mono(11))
                    .foregroundColor(Theme.textMuted)

                if isScanning {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Scanning…")
                            .font(Theme.mono(12))
                            .foregroundColor(Theme.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
                } else if results.isEmpty {
                    Text("No LG TVs found yet.")
                        .font(Theme.mono(12))
                        .foregroundColor(Theme.textMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                } else {
                    VStack(spacing: 8) {
                        ForEach(results) { tv in
                            Button {
                                onSelect(tv)
                                dismiss()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tv.name)
                                            .font(Theme.heading(13, weight: .semibold))
                                            .foregroundColor(Theme.textPrimary)
                                        Text(tv.ipAddress)
                                            .font(Theme.mono(10))
                                            .foregroundColor(Theme.textMuted)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(Theme.accentBright)
                                }
                                .padding(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .glassCard()
                        }
                    }
                }

                HStack {
                    Button("Scan again") { scan() }
                        .buttonStyle(GhostButtonStyle())
                        .disabled(isScanning)
                    Spacer()
                    Button("Close") { dismiss() }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(18)
        }
        .foregroundColor(Theme.textPrimary)
        .frame(width: 400)
        .task { scan() }
    }

    private func scan() {
        isScanning = true
        Task {
            results = await SSDPDiscovery.scan()
            isScanning = false
        }
    }
}
