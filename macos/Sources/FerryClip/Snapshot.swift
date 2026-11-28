#if DEBUG
import AppKit
import SwiftUI
import FerryClipCore

/// `FerryClip --snapshot <dir>`: renders every screen with sample data to PNGs. No networking, isolated data dir.
@MainActor
enum Snapshot {
    static func run(to dir: URL) throws {
        Storage.directory = FileManager.default.temporaryDirectory.appendingPathComponent("ferryclip-snapshot-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let server = SyncServer(identity: try DeviceIdentity.generate(), advertise: false)
        let model = AppModel(server: server)
        let now = Date()
        let phone = SyncServer.Phone(id: String(repeating: "A", count: 64), name: "motorola edge 20 pro", connected: true, enabled: true, paused: false,
                                     address: "192.168.1.43", since: now.addingTimeInterval(-20), last: now.addingTimeInterval(-20))
        let clips = [
            HistoryEntry(id: UUID(), text: "Hello users 😄", direction: "Received", at: now.addingTimeInterval(-10)),
            HistoryEntry(id: UUID(), text: "Hello users 👋", direction: "Copied", at: now.addingTimeInterval(-40), pinned: true),
            HistoryEntry(id: UUID(), text: "482913", direction: "Received", at: now.addingTimeInterval(-3600 * 26), sensitive: true),
            HistoryEntry(id: UUID(), text: "https://ferryclip.app/docs.html#setup — a longer clip that should wrap onto a second line in the history list so we can check truncation behaviour with lots of text.", direction: "Copied", at: now.addingTimeInterval(-3600 * 30)),
        ]
        func shot(_ name: String, _ setup: () -> Void, view: AnyView? = nil) {
            setup()
            let host = NSHostingView(rootView: (view ?? AnyView(RootView())).environmentObject(model))
            host.frame = NSRect(x: 0, y: 0, width: 1280, height: 820)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .darkAqua)
            window.contentView = host
            window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            host.layoutSubtreeIfNeeded()
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(name + ".png"))
            window.orderOut(nil)
        }
        shot("01-dashboard-empty") { model.debugSet(devices: [], history: []); model.page = .dashboard }
        shot("02-dashboard-code") { model.debugSet(devices: [], history: [], code: "410150") }
        shot("03-dashboard-connected") { model.debugSet(devices: [phone], history: clips) }
        shot("04-devices") { model.page = .devices }
        shot("05-history") { model.page = .history }
        shot("06-history-dialog") { model.confirmClearHistory() }
        shot("07-settings") { model.dialog = nil; model.page = .settings }
        shot("08-help") { model.page = .help }
        shot("09-about") { model.page = .about }
        shot("10-paused") { model.debugSet(devices: [phone], history: clips, paused: true); model.page = .dashboard }
        for step in 0..<5 {
            shot("1\(step + 1)-onboarding-\(step + 1)", { model.debugSet(devices: step == 2 ? [] : [phone], history: []) },
                 view: AnyView(ZStack { Theme.base; OnboardingView(startStep: step) }.preferredColorScheme(.dark)))
        }
        try? FileManager.default.removeItem(at: Storage.directory)
    }
}
#endif
