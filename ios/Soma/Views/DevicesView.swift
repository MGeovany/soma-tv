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
                StatusBadge(state: vm.state)

                if vm.deviceStore.devices.isEmpty {
                    emptyState
                } else {
                    ForEach(vm.deviceStore.devices) { device in
                        row(device)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top) { header }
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

    private var header: some View {
        HStack {
            Text("TVs").font(Theme.ui(20, weight: .bold))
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
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "tv.slash")
                .font(.largeTitle)
                .foregroundColor(Theme.textSubtle)
            Text("No saved TVs")
                .font(Theme.ui(15, weight: .semibold))
                .foregroundColor(Theme.textPrimary)
            Text("Add one with its IP address to get started.")
                .font(Theme.caption(12))
                .foregroundColor(Theme.textMuted)
                .multilineTextAlignment(.center)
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
                    .font(Theme.ui(15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                Text("\(device.brand.displayName) · \(device.ipAddress) · \(device.useSecure ? "wss" : "ws")")
                    .font(Theme.mono(11))
                    .foregroundColor(Theme.textMuted)
            }
            Spacer(minLength: 0)
            Button("Connect") { vm.connect(to: device) }
                .buttonStyle(GhostButtonStyle())
            Menu {
                Button("Edit") { editing = device }
                Button("Remove", role: .destructive) { vm.deviceStore.remove(device) }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundColor(Theme.textMuted)
                    .frame(width: 32, height: 32)
            }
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
        NavigationStack {
            ZStack {
                AmbientBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Brand", selection: $device.brand) {
                            ForEach(TVBrand.allCases) { brand in
                                Text(brand.displayName).tag(brand)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        field("Name", text: $device.name)
                        field("IP address", text: $device.ipAddress, keyboard: .numbersAndPunctuation)
                        field("MAC (for Wake-on-LAN)", text: $device.macAddress)

                        Toggle("Secure connection (\(securePortLabel))", isOn: $device.useSecure)
                            .font(Theme.ui(13))
                            .tint(Theme.accentBright)
                            .padding(.top, 4)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("TV")
            .navigationBarTitleDisplayMode(.inline)
            .preferredColorScheme(.light)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(device); dismiss() }
                        .disabled(device.ipAddress.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func field(_ title: String, text: Binding<String>,
                       keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.caption(10, weight: .semibold))
                .textCase(.uppercase)
                .foregroundColor(Theme.textMuted)
            TextField("", text: text)
                .font(Theme.mono(14))
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .glassField()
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
        NavigationStack {
            ZStack {
                AmbientBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Make sure the TV is powered on and on the same Wi-Fi network.")
                            .font(Theme.caption(12))
                            .foregroundColor(Theme.textMuted)

                        if isScanning {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Scanning…")
                                    .font(Theme.mono(13))
                                    .foregroundColor(Theme.textMuted)
                            }
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                        } else if results.isEmpty {
                            Text("No LG TVs found yet.")
                                .font(Theme.mono(13))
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
                                                    .font(Theme.ui(15, weight: .semibold))
                                                    .foregroundColor(Theme.textPrimary)
                                                Text(tv.ipAddress)
                                                    .font(Theme.mono(11))
                                                    .foregroundColor(Theme.textMuted)
                                            }
                                            Spacer()
                                            Image(systemName: "plus.circle.fill")
                                                .foregroundColor(Theme.accentBright)
                                        }
                                        .padding(12)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .glassCard()
                                }
                            }
                        }

                        Button("Scan again") { scan() }
                            .buttonStyle(GhostButtonStyle())
                            .disabled(isScanning)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Scan for LG TVs")
            .navigationBarTitleDisplayMode(.inline)
            .preferredColorScheme(.light)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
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
