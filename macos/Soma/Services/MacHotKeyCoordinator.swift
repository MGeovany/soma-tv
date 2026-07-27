import Foundation
import Combine
import SomaCore

/// Owns the macOS-only global keyboard shortcut settings and hot-key
/// registration, and forwards fired shortcuts to the shared view model.
///
/// This lives outside `TVControllerViewModel` (in `SomaCore`, shared with
/// iOS) because Carbon-based global hotkeys don't exist on iOS.
@MainActor
final class MacHotKeyCoordinator: ObservableObject {
    let settings: SettingsStore

    private let hotKeys = GlobalHotKeyManager()
    private weak var vm: TVControllerViewModel?
    private var cancellable: AnyCancellable?

    init(vm: TVControllerViewModel, settings: SettingsStore) {
        self.vm = vm
        self.settings = settings

        hotKeys.onAction = { [weak vm] action in
            Task { @MainActor in vm?.send(action.remoteCommand) }
        }
        cancellable = settings.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
        refresh()
    }

    /// Applies the current shortcut settings to the global hot-key manager.
    func refresh() {
        hotKeys.update(settings.globalHotKeysEnabled ? settings.hotKeys : [:])
    }
}
