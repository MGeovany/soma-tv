import Foundation
import Combine

/// Coordinates the client, stores, Wake-on-LAN and sleep timer, exposing a
/// small surface for the SwiftUI views. All UI state flows through here so
/// views never touch the transport directly.
///
/// Platform-only concerns (macOS global keyboard shortcuts) live outside this
/// type — it has no dependency on AppKit/Carbon, so it's usable unchanged
/// from both the macOS and iOS targets.
@MainActor
public final class TVControllerViewModel: ObservableObject {

    @Published public private(set) var state: ConnectionState = .disconnected
    /// A short, transient message for the UI (auto-clears).
    @Published public private(set) var notice: String = ""

    public let deviceStore: DeviceStore
    public let sleepTimer = SleepTimer()

    private var client: TVClient
    private var noticeClearTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    public init(deviceStore: DeviceStore? = nil) {
        let store = deviceStore ?? DeviceStore()
        self.deviceStore = store
        self.client = Self.makeClient(for: store.selected?.brand ?? .samsung)
        forwardChanges()
        wireClient()
    }

    /// The device store is a nested ObservableObject; SwiftUI only observes
    /// this view model, so re-publish its changes here — otherwise the
    /// device list and selection never refresh in the UI.
    private func forwardChanges() {
        deviceStore.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    public var isConnected: Bool { state.isConnected }

    // MARK: - Wiring

    private static func makeClient(for brand: TVBrand) -> TVClient {
        switch brand {
        case .samsung: return SamsungTVClient()
        case .lg:      return LGTVClient()
        }
    }

    private func wireClient() {
        client.onStateChange = { [weak self] state in self?.state = state }
        client.onMessage = { [weak self] message in self?.flash(message) }
        client.onCredential = { [weak self] credential in
            guard let self, let id = self.deviceStore.selected?.id else { return }
            self.deviceStore.updateCredential(credential, for: id)
        }
    }

    // MARK: - Connection

    public func connectSelected() {
        guard let device = deviceStore.selected else {
            flash("Add a TV first")
            return
        }
        connect(to: device)
    }

    public func connect(to device: TVDevice) {
        // Disconnect the previous client before discarding it — otherwise its
        // socket keeps running and its (still-wired) closures can go on
        // updating `state`/`notice` or persisting a credential onto whichever
        // device happens to be selected once its events arrive.
        client.disconnect()
        deviceStore.select(device)
        client = Self.makeClient(for: device.brand)
        wireClient()
        client.connect(to: device)
    }

    public func disconnect() { client.disconnect() }

    public func toggleConnection() {
        isConnected ? disconnect() : connectSelected()
    }

    // MARK: - Commands

    public func send(_ command: RemoteCommand) { client.send(command) }

    public func sendText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        client.sendText(trimmed)
        flash("Text sent")
    }

    public func launch(_ app: TVApp) { client.launchApp(app) }

    /// Types a channel number digit by digit and confirms with OK.
    public func enterChannel(_ number: String) {
        let digits = number.filter { $0.isNumber }
        guard !digits.isEmpty else { return }
        for character in digits { client.send(.digit(character)) }
        client.send(.ok)
    }

    // MARK: - Power

    /// Turns the TV on via Wake-on-LAN (needs the MAC address).
    public func powerOn() {
        guard let device = deviceStore.selected else {
            flash("Add a TV first")
            return
        }
        guard !device.macAddress.trimmingCharacters(in: .whitespaces).isEmpty else {
            flash("Add the TV's MAC address to power it on over the network")
            return
        }
        if WakeOnLAN.send(mac: device.macAddress) {
            flash("Power-on signal sent")
        } else {
            flash("Invalid MAC address")
        }
    }

    public func powerOff() { client.send(.power) }

    // MARK: - Sleep timer

    public func startSleepTimer(minutes: Int) {
        sleepTimer.start(minutes: minutes) { [weak self] in self?.powerOff() }
        flash("TV will turn off in \(minutes) min")
    }

    public func cancelSleepTimer() { sleepTimer.cancel() }

    // MARK: - Notices

    private func flash(_ message: String) {
        notice = message
        noticeClearTask?.cancel()
        noticeClearTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.notice = ""
        }
    }
}
