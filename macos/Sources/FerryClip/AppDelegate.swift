import AppKit
import SwiftUI
import Combine
import FerryClipCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var model: AppModel!
    private var server: SyncServer!
    private var statusItem: NSStatusItem!
    /// Keeps App Nap from throttling the 0.3 s clipboard poll and the sync queue while FerryClip sits in the menu bar.
    private var noNap: NSObjectProtocol?
    private var window: NSWindow?
    private var launchedAsLoginItem = false
    private var cancellables = Set<AnyCancellable>()

    func applicationWillFinishLaunching(_ notification: Notification) {
        if let event = NSAppleEventManager.shared().currentAppleEvent,
           event.eventID == kAEOpenApplication,
           event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem {
            launchedAsLoginItem = true
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        noNap = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Clipboard sync")
        // Single instance: hand over to the running copy (which reopens its window) and exit.
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0 != .current }) {
            if let url = other.bundleURL { NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
            NSApp.terminate(nil); return
        }
        Log.shared.info("FerryClip v\(AppModel.version) for macOS starting")
        HangWatch.start()
        do {
            let identity = try DeviceIdentity.loadOrCreate(at: Storage.url("identity.plist"))
            server = SyncServer(identity: identity)
        } catch {
            Log.shared.warn("Identity could not be loaded: \(error)")
            let alert = NSAlert()
            alert.messageText = "FerryClip could not load its secure identity"
            alert.informativeText = "Check that ~/Library/Application Support/FerryClip is readable. Details are in ~/Library/Logs/FerryClip."
            alert.runModal(); NSApp.terminate(nil); return
        }
        model = AppModel(server: server)
        model.isWindowVisible = { [weak self] in self?.window?.isVisible == true && NSApp.isActive }
        model.onStatusChange = { [weak self] in self?.updateStatusItem() }
        model.$paused.sink { [weak self] _ in DispatchQueue.main.async { self?.updateStatusItem() } }.store(in: &cancellables)

        buildMainMenu()
        buildStatusItem()
        server.start()

        let paired = !model.devices.isEmpty
        if paired && !model.settings.onboardingCompleted { model.completeOnboarding() }
        if !model.settings.onboardingCompleted && !paired {
            model.showOnboarding = true
            showWindow()
        } else if !launchedAsLoginItem {
            showWindow()
        } else {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow(); return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        Log.shared.info("FerryClip shutting down")
        model?.clipboard.stop()
        server?.stop()
    }

    // MARK: Window

    func showWindow(page: Page? = nil) {
        if let page { model.showOnboarding = false; model.page = page }
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 780),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "FerryClip"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.appearance = NSAppearance(named: .darkAqua)
            w.backgroundColor = NSColor(Theme.base)
            w.isReleasedWhenClosed = false
            w.minSize = NSSize(width: 960, height: 640)
            w.contentView = FirstClickHostingView(rootView: RootView().environmentObject(model))
            w.delegate = self
            w.setFrameAutosaveName("FerryClipMain")
            if !w.setFrameUsingName("FerryClipMain") { w.center() }
            window = w
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if model.showOnboarding { model.completeOnboarding() }
        if model.settings.closeToMenuBar {
            sender.orderOut(nil)
            NSApp.setActivationPolicy(.accessory)
        } else {
            NSApp.terminate(nil)
        }
        return false
    }

    // MARK: Menu bar item (click → Dashboard, right-click → menu, like the Windows tray icon)

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateStatusItem()
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button, let model else { return }
        let symbol: String
        switch model.state {
        case .connected: symbol = "doc.on.clipboard.fill"
        case .paused: symbol = "pause.circle"
        default: symbol = "doc.on.clipboard"
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: model.tooltip)
        image?.isTemplate = true
        button.image = image
        button.toolTip = model.tooltip
        button.appearsDisabled = model.state == .unreachable || model.state == .noDevices
    }

    @objc private func statusClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            let menu = statusMenu()
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            showWindow(page: .dashboard)
        }
    }

    private func statusMenu() -> NSMenu {
        let menu = NSMenu()
        let status = NSMenuItem(title: model.tooltip.replacingOccurrences(of: "FerryClip - ", with: ""), action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())
        menu.addItem(item("Open FerryClip", #selector(openDashboard)))
        menu.addItem(item(model.paused ? "Resume sync" : "Pause sync", #selector(togglePause)))
        menu.addItem(item("Pair new device", #selector(pairNewDevice)))
        menu.addItem(.separator())
        menu.addItem(item("Quit FerryClip", #selector(quit), key: "q"))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key); i.target = self; return i
    }

    @objc private func openDashboard() { showWindow(page: .dashboard) }
    @objc private func togglePause() { model.setPaused(!model.paused) }
    @objc private func pairNewDevice() { showWindow(page: .dashboard); model.beginPairing() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func openSettings() { showWindow(page: .settings) }
    @objc private func findInHistory() { showWindow(page: .history); model.historySearchRequest += 1 }
    @objc private func showAbout() { showWindow(page: .about) }

    // MARK: Main menu (needed for ⌘C/⌘V/⌘A in text fields and ⌘F search)

    private func buildMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let app = NSMenu()
        app.addItem(item("About FerryClip", #selector(showAbout)))
        app.addItem(.separator())
        app.addItem(item("Settings…", #selector(openSettings), key: ","))
        app.addItem(.separator())
        app.addItem(NSMenuItem(title: "Hide FerryClip", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        app.addItem(item("Quit FerryClip", #selector(quit), key: "q"))
        appItem.submenu = app

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        edit.addItem(NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"))
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        edit.addItem(.separator())
        edit.addItem(item("Find in History", #selector(findInHistory), key: "f"))
        editItem.submenu = edit

        let windowItem = NSMenuItem(); main.addItem(windowItem)
        let win = NSMenu(title: "Window")
        win.addItem(NSMenuItem(title: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        win.addItem(NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowItem.submenu = win
        NSApp.windowsMenu = win
        NSApp.mainMenu = main
    }
}
