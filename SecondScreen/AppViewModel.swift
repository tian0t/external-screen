import SwiftUI

enum DisplayMode: String, CaseIterable {
    case laptop, externalDisplay
    var title: String { self == .laptop ? "Laptop Mode" : "External Display Mode" }
    var iconName: String { self == .laptop ? "laptopcomputer" : "display" }
}

@MainActor final class AppViewModel: ObservableObject {
    @Published private(set) var liveSnapshot: PmsetSnapshot = .default
    @Published private(set) var isSwitching = false
    @Published var errorMessage = ""
    @Published private(set) var activeMode: DisplayMode? = DisplayMode(rawValue: UserDefaults.standard.string(forKey: "activeMode") ?? "")
    private let powerManager = PowerManager()
    private let queue = DispatchQueue(label: "com.secondscreen.power")
    private var powerTimer: Timer?
    init() {
        refreshSystemState()
        powerTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshSystemState() }
        }
    }
    var currentMode: DisplayMode? {
        if let activeMode = activeMode { return activeMode }
        let laptop = ModeSettings.load(.laptop)
        let external = ModeSettings.load(.externalDisplay)
        if liveSnapshot.battery == String(laptop.battery) && liveSnapshot.adapter == String(laptop.adapter) { return .laptop }
        if liveSnapshot.battery == String(external.battery) && liveSnapshot.adapter == String(external.adapter) { return .externalDisplay }
        return nil
    }
    func saveSettings(_ settings: ModeSettings, for mode: DisplayMode) {
        settings.save(mode)
        if currentMode == mode { switchTo(mode) }
    }
    func switchTo(_ mode: DisplayMode) {
        guard !isSwitching else { return }
        isSwitching = true
        queue.async { [weak self, powerManager] in
            let success = powerManager.apply(mode)
            let error = powerManager.lastError
            let snapshot = powerManager.readSnapshot()
            DispatchQueue.main.async { [weak self] in
                self?.liveSnapshot = snapshot
                if success { self?.activeMode = mode; UserDefaults.standard.set(mode.rawValue, forKey: "activeMode") }
                self?.errorMessage = error
                self?.isSwitching = false
            }
        }
    }
    func refreshSystemState() {
        guard !isSwitching else { return }
        let selectedMode = currentMode
        queue.async { [weak self, powerManager] in
            let snapshot = powerManager.readSnapshot()
            let laptop = ModeSettings.load(.laptop)
            let external = ModeSettings.load(.externalDisplay)
            let mode: DisplayMode? = selectedMode ?? (snapshot.battery == String(laptop.battery) && snapshot.adapter == String(laptop.adapter) ? .laptop : (snapshot.battery == String(external.battery) && snapshot.adapter == String(external.adapter) ? .externalDisplay : nil))
            let ok = mode.map { powerManager.updateScreenSaver(for: $0) } ?? true
            let error = ok ? "" : powerManager.lastError
            DispatchQueue.main.async { [weak self] in
                guard let self = self, !self.isSwitching else { return }
                self.liveSnapshot = snapshot
                if !error.isEmpty { self.errorMessage = error }
            }
        }
    }
    func quitApp() { NSApplication.shared.terminate(nil) }
}
