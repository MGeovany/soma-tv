import Foundation
import Combine

/// Persists the list of configured TVs and the current selection to
/// `UserDefaults` as JSON. Single responsibility: storage of devices.
@MainActor
public final class DeviceStore: ObservableObject {
    @Published public private(set) var devices: [TVDevice] = []
    @Published public private(set) var selectedID: UUID?

    private let defaults: UserDefaults
    private let devicesKey = "soma.devices"
    private let selectionKey = "soma.selectedDevice"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    /// The active device, falling back to the first one if the stored
    /// selection is missing.
    public var selected: TVDevice? {
        if let selectedID, let match = devices.first(where: { $0.id == selectedID }) {
            return match
        }
        return devices.first
    }

    public func add(_ device: TVDevice) {
        devices.append(device)
        if selectedID == nil { selectedID = device.id }
        save()
    }

    public func update(_ device: TVDevice) {
        guard let index = devices.firstIndex(where: { $0.id == device.id }) else { return }
        devices[index] = device
        save()
    }

    public func remove(_ device: TVDevice) {
        devices.removeAll { $0.id == device.id }
        if selectedID == device.id { selectedID = devices.first?.id }
        save()
    }

    public func select(_ device: TVDevice) {
        selectedID = device.id
        save()
    }

    /// Persist a freshly issued pairing credential (Samsung token or LG
    /// client-key) onto a device.
    public func updateCredential(_ credential: String, for id: UUID) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        guard devices[index].credential != credential else { return }
        devices[index].credential = credential
        save()
    }

    // MARK: - Persistence

    private func load() {
        if let data = defaults.data(forKey: devicesKey),
           let saved = try? JSONDecoder().decode([TVDevice].self, from: data) {
            devices = saved
        }
        if let idString = defaults.string(forKey: selectionKey) {
            selectedID = UUID(uuidString: idString)
        }
        normalizeSelection()
    }

    private func normalizeSelection() {
        guard !devices.isEmpty else {
            selectedID = nil
            return
        }
        if let selectedID, devices.contains(where: { $0.id == selectedID }) {
            return
        }
        selectedID = devices.first?.id
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(devices) {
            defaults.set(data, forKey: devicesKey)
        }
        defaults.set(selectedID?.uuidString, forKey: selectionKey)
    }
}
