import Foundation

struct PmsetSnapshot {
    var battery = "?"
    var adapter = "?"
    static let `default` = PmsetSnapshot()
    static func formatted(_ value: String) -> String { value == "0" ? "Never" : (value == "?" ? "Unavailable" : "\(value) minutes") }
}

struct ModeSettings {
    let battery: Int
    let adapter: Int
    let screensaver: Int
    static func load(_ mode: DisplayMode) -> ModeSettings {
        let defaults = UserDefaults.standard
        let prefix = "mode.\(mode.rawValue)."
        func value(_ name: String, _ fallback: Int) -> Int {
            guard defaults.object(forKey: prefix + name) != nil else { return fallback }
            return defaults.integer(forKey: prefix + name)
        }
        let external = mode == .externalDisplay
        return ModeSettings(battery: value("battery", external ? 0 : 30), adapter: value("adapter", external ? 0 : 30), screensaver: value("screensaver", external ? 0 : 20))
    }
    func save(_ mode: DisplayMode) {
        let prefix = "mode.\(mode.rawValue)."
        UserDefaults.standard.set(battery, forKey: prefix + "battery")
        UserDefaults.standard.set(adapter, forKey: prefix + "adapter")
        UserDefaults.standard.set(screensaver, forKey: prefix + "screensaver")
    }
}

final class PowerManager {
    var lastError = ""
    func readSnapshot() -> PmsetSnapshot {
        let task = Process(); let pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        task.arguments = ["-g", "custom"]; task.standardOutput = pipe
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile(); task.waitUntilExit()
            guard task.terminationStatus == 0, let raw = String(data: data, encoding: .utf8) else { return .default }
            var result = PmsetSnapshot(); var section = ""
            for line in raw.components(separatedBy: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("Battery Power") { section = "battery" }
                if trimmed.hasPrefix("AC Power") { section = "adapter" }
                let parts = trimmed.split(whereSeparator: { $0.isWhitespace })
                if parts.count >= 2 && parts[0] == "displaysleep" {
                    if section == "battery" { result.battery = String(parts[1]) }
                    if section == "adapter" { result.adapter = String(parts[1]) }
                }
            }
            return result
        } catch { return .default }
    }
    private let screensaverDomain = "com.apple.screensaver" as CFString

    func updateScreenSaver(for mode: DisplayMode) -> Bool {
        let seconds = ModeSettings.load(mode).screensaver * 60
        let key = "idleTime" as CFString
        let current = CFPreferencesCopyValue(key, screensaverDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? NSNumber
        if current?.intValue == seconds { return true }
        CFPreferencesSetValue(key, NSNumber(value: seconds), screensaverDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        guard CFPreferencesSynchronize(screensaverDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost),
              (CFPreferencesCopyValue(key, screensaverDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? NSNumber)?.intValue == seconds else {
            lastError = "Could not update the screen saver setting."
            return false
        }
        UserDefaults.standard.removeObject(forKey: "savedScreensaverIdleTime")
        return true
    }

    func apply(_ mode: DisplayMode) -> Bool {
        let battery = String(ModeSettings.load(mode).battery)
        let adapter = String(ModeSettings.load(mode).adapter)
        for (source, value) in [("-b", battery), ("-c", adapter)] {
            let task = Process(); let errors = Pipe()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            task.arguments = ["-n", "/usr/bin/pmset", source, "displaysleep", value]
            task.standardError = errors
            do {
                try task.run()
                let data = errors.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                guard task.terminationStatus == 0 else {
                    let detail = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    lastError = "Could not change system settings: \(detail). Check passwordless authorization."
                    return false
                }
            } catch { lastError = "Could not run power settings: \(error.localizedDescription)"; return false }
        }
        if mode == .laptop {
            let task = Process(); let errors = Pipe()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            task.arguments = ["-n", "/usr/bin/pmset", "-a", "disablesleep", "0"]
            task.standardError = errors
            do {
                try task.run()
                let data = errors.fileHandleForReading.readDataToEndOfFile()
                task.waitUntilExit()
                guard task.terminationStatus == 0 else {
                    lastError = "Could not restore sleep: " + (String(data: data, encoding: .utf8) ?? "Unknown error")
                    return false
                }
            } catch { lastError = error.localizedDescription; return false }
        }
        let actual = readSnapshot()
        guard actual.battery == battery && actual.adapter == adapter else { lastError = "The system settings did not update completely. Please try again."; return false }
        guard updateScreenSaver(for: mode) else { return false }
        lastError = ""
        return true
    }
}
