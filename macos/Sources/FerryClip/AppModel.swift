import AppKit
import SwiftUI
import FerryClipCore

enum ConnectionState { case connected, paused, unreachable, noDevices }

enum Page: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard", devices = "Devices", history = "History", settings = "Settings", help = "Help & Docs", about = "About"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .dashboard: return "house"
        case .devices: return "iphone"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        case .help: return "questionmark.circle"
        case .about: return "info.circle"
        }
    }
}

struct ConfirmDialog: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var confirmLabel = "Confirm"
    var destructive = true
    var optionLabel: String?
    var textField: String?          // non-nil → shows a text field prefilled with this value
    var onConfirm: (_ option: Bool, _ text: String) -> Void
}

struct Toast: Equatable {
    var text: String
    var actionLabel: String?
    var id = UUID()
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

enum Links {
    static let site = "https://ferryclip.app"
    static let docs = site + "/docs.html"
    static let github = "https://github.com/Tanishktewetia/FerryClip"
    static func open(_ s: String) { if let u = URL(string: s) { NSWorkspace.shared.open(u) } }
}

/// UI-thread facade over the sync server, clipboard, history and settings (the Mac twin of `AppState.cs`).
@MainActor
final class AppModel: ObservableObject {
    static let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.1.0"

    @Published private(set) var devices: [SyncServer.Phone] = []
    @Published private(set) var paused = false
    @Published private(set) var pairingCode: String?
    @Published private(set) var pairingDeadline: Date?
    @Published private(set) var lastCodeExpired = false
    @Published private(set) var history: [HistoryEntry] = []
    @Published private(set) var historyError: String?
    @Published private(set) var historyLoaded = false
    @Published private(set) var settings: UserSettings
    @Published private(set) var launchAtLogin = LaunchAtLogin.isEnabled
    @Published var page: Page { didSet { if oldValue != page { var s = settings; s.lastPage = page.rawValue; try? s.save(); settings = s } } }
    @Published var toast: Toast?
    @Published var dialog: ConfirmDialog?
    @Published var showOnboarding = false
    @Published var historySearchRequest = 0

    let server: SyncServer
    let clipboard = ClipboardWatcher()
    let historyStore = HistoryStore()
    var onStatusChange: (() -> Void)?
    var isWindowVisible: () -> Bool = { false }
    private var toastAction: (() -> Void)?
    private var pendingPins: [UUID: Bool] = [:]

    init(server: SyncServer) {
        self.server = server
        let s = UserSettings.load()
        settings = s
        page = Page(rawValue: s.lastPage) ?? .dashboard
        historyStore.configure(s.history)

        server.onChange = { [weak self] in MainActor.assumeIsolated { self?.refresh() } }
        server.onNotice = { [weak self] text in MainActor.assumeIsolated { self?.notice(text) } }
        server.onPairingCode = { [weak self] code in MainActor.assumeIsolated { self?.pairingChanged(code) } }
        server.clipboardSink = { [weak self] text in
            MainActor.assumeIsolated {
                guard let self else { return false }
                let applied = !self.settings.autoCopyReceived || self.clipboard.write(text)
                if applied {
                    self.historyStore.record(text, direction: "Received")
                    Log.shared.info("Phone clipboard applied: text \(text.count) chars")
                }
                return applied
            }
        }
        let store = historyStore, sync = server
        clipboard.onText = { text, sensitive, source in
            store.record(text, direction: "Copied", flaggedSensitive: sensitive)
            // Password managers mark secrets as concealed: keep them on this Mac instead of pushing them to phones.
            guard !sensitive else { Log.shared.info("Clipboard not sent: marked as a password/secret (front app: \(source ?? "unknown"))"); return }
            sync.broadcast(text)
            Log.shared.info("Clipboard sent: text \(text.count) chars (front app: \(source ?? "unknown"))")
        }
        historyStore.onChange = { [weak self] in MainActor.assumeIsolated { self?.reloadHistory() } }
        refresh()
        reloadHistory()
    }

    // MARK: Derived state

    var state: ConnectionState {
        if paused { return .paused }
        if devices.contains(where: \.connected) { return .connected }
        return devices.isEmpty ? .noDevices : .unreachable
    }
    var connectedCount: Int { devices.filter(\.connected).count }
    var statusTitle: String {
        switch state { case .connected: return "Connected"; case .paused: return "Paused"; case .unreachable: return "Not connected"; case .noDevices: return "No devices" }
    }
    var statusColor: Color {
        switch state { case .paused: return Theme.paused; case .connected: return Theme.connected; case .unreachable: return Theme.danger; case .noDevices: return Theme.idle }
    }
    var deviceCountText: String { "\(connectedCount) \(connectedCount == 1 ? "device" : "devices")" }
    var tooltip: String {
        switch state {
        case .connected: return "FerryClip - Connected, \(deviceCountText)"
        case .paused: return "FerryClip - Paused"
        case .unreachable: return "FerryClip - Not connected"
        case .noDevices: return "FerryClip - No devices paired"
        }
    }
    var pairingActive: Bool { pairingCode != nil && (pairingDeadline ?? .distantPast) > Date() }

    // MARK: Refresh

    func refresh() {
        devices = server.phones
        paused = server.isPaused
        if let code = server.currentPairingCode { pairingCode = code; pairingDeadline = server.pairingExpiresAt }
        onStatusChange?()
    }

    private func pairingChanged(_ code: String) {
        if code.isEmpty {
            let before = devices.count
            pairingCode = nil; pairingDeadline = nil
            refresh()
            lastCodeExpired = devices.count <= before
        } else {
            pairingCode = code; pairingDeadline = server.pairingExpiresAt; lastCodeExpired = false
        }
    }

    func reloadHistory() {
        historyStore.list { [weak self] entries, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                // A reload that was already in flight must not flip a clip back while its pin change is still being saved.
                var entries = entries
                for i in entries.indices {
                    guard let want = self.pendingPins[entries[i].id] else { continue }
                    if entries[i].pinned == want { self.pendingPins[entries[i].id] = nil } else { entries[i].pinned = want }
                }
                self.history = entries; self.historyError = error; self.historyLoaded = true
            }
        }
    }

    // MARK: Actions

    func beginPairing() { perform { try self.server.beginPairing() } }

    /// Closing the pairing panel ends its code; it is not reported as expired.
    func cancelPairing() {
        server.cancelPairing()
        pairingCode = nil; pairingDeadline = nil; lastCodeExpired = false
    }

    func setPaused(_ value: Bool) { server.isPaused = value; refresh() }

    func setDeviceSync(_ id: String, _ enabled: Bool) { perform { try self.server.setPhonePaused(id, !enabled) } }

    func rename(_ device: SyncServer.Phone) {
        dialog = ConfirmDialog(title: "Rename device", message: "Choose a name for this phone.", confirmLabel: "Rename", destructive: false, textField: device.name) { [weak self] _, name in
            guard let self else { return }
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (1...48).contains(trimmed.count) else { self.notify("Use a name between 1 and 48 characters."); return }
            self.perform { try self.server.renamePhone(device.id, trimmed); self.notify("Device renamed") }
        }
    }

    func forget(_ device: SyncServer.Phone) {
        dialog = ConfirmDialog(title: "Forget this device?", message: "Forget \(device.name)? To sync with it again, you will need to pair it with a new code.", confirmLabel: "Forget") { [weak self] _, _ in
            self?.perform { try self?.server.forgetPhone(device.id); self?.notify("Device forgotten") }
        }
    }

    func copyPairingCode() {
        guard pairingActive, let code = pairingCode else { notify("Pairing code expired."); return }
        clipboard.write(code); notify("Code copied")
    }

    func copyClip(_ e: HistoryEntry) { clipboard.write(e.text); notify("Copied") }
    /// Toggles from the model's current state (not the row's possibly older copy) and updates the list at once,
    /// so rapid clicks always alternate and the icon never lags the saved state.
    func pin(_ e: HistoryEntry) {
        guard let i = history.firstIndex(where: { $0.id == e.id }) else { return }
        let value = !history[i].pinned
        history[i].pinned = value
        pendingPins[e.id] = value
        historyStore.pin(e.id, value)
    }
    func delete(_ e: HistoryEntry) {
        historyStore.delete(e.id)
        notify("Clip deleted", action: "Undo") { [weak self] in self?.historyStore.restore(e); self?.notify("Clip restored") }
    }

    func confirmClearHistory() {
        dialog = ConfirmDialog(title: "Clear clipboard history?", message: "Remove saved clips? Pinned clips are kept unless selected below.", optionLabel: "Also remove pinned") { [weak self] includePinned, _ in
            self?.historyStore.clear(includePinned: includePinned)
            self?.notify(includePinned ? "Clipboard history cleared" : "Clipboard history cleared. Pinned items were kept.")
        }
    }

    func update(_ change: (inout UserSettings) -> Void) {
        var s = settings; change(&s)
        do { try s.save(); settings = s; historyStore.configure(s.history); reloadHistory() }
        catch { notify("Settings could not be saved.") }
    }

    /// SMAppService calls are synchronous XPC and can take seconds (or wait on a system prompt), so never run them on the UI thread.
    func setLaunchAtLogin(_ on: Bool) {
        launchAtLogin = on
        DispatchQueue.global(qos: .userInitiated).async {
            var failure: Error?
            do { try LaunchAtLogin.set(on) } catch { failure = error }
            let enabled = LaunchAtLogin.isEnabled
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.launchAtLogin = enabled
                if let failure {
                    Log.shared.warn("Login item change failed: \(failure)")
                    self.notify(on ? "Could not add FerryClip to Login Items. Move FerryClip to Applications and try again." : "Could not remove FerryClip from Login Items.")
                }
            }
        }
    }

    func completeOnboarding() {
        showOnboarding = false
        if !settings.onboardingCompleted { update { $0.onboardingCompleted = true } }
    }

    var appInfo: String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        return "FerryClip \(AppModel.version)\nmacOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)\nConnection: \(statusTitle)"
    }
    func copyAppInfo() { clipboard.write(appInfo); notify("App info copied. It was not added to FerryClip history or synced.") }

    #if DEBUG
    /// Snapshot harness only: replaces live state with sample data.
    func debugSet(devices: [SyncServer.Phone], history: [HistoryEntry], code: String? = nil, paused: Bool = false) {
        self.devices = devices; self.history = history; self.historyLoaded = true; self.paused = paused
        pairingCode = code; pairingDeadline = code == nil ? nil : Date().addingTimeInterval(117)
    }
    #endif

    // MARK: Feedback

    func notify(_ text: String, action: String? = nil, perform: (() -> Void)? = nil) {
        let t = Toast(text: text, actionLabel: action)
        toast = t; toastAction = perform
        DispatchQueue.main.asyncAfter(deadline: .now() + (action == nil ? 2.5 : 5)) { [weak self] in
            if self?.toast == t { self?.toast = nil; self?.toastAction = nil }
        }
    }
    func runToastAction() { let a = toastAction; toast = nil; toastAction = nil; a?() }

    private func notice(_ text: String) {
        if isWindowVisible() { notify(text) } else { SystemNotice.post(text) }
    }

    private func perform(_ work: () throws -> Void) {
        do { try work() } catch { notify((error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again.") }
    }
}
