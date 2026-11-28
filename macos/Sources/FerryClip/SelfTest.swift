#if DEBUG
import AppKit
import SwiftUI
import FerryClipCore

/// `FerryClip --selftest`: opens the real window with an isolated data dir and drives the same model actions the
/// buttons call, reporting the longest main-thread stall after each step. No pairing, no real clipboard writes.
@MainActor
enum SelfTest {
    final class Stall: @unchecked Sendable {
        private let lock = NSLock()
        private var worst: Double = 0
        func note(_ ms: Double) { lock.lock(); worst = max(worst, ms); lock.unlock() }
        func take() -> Double { lock.lock(); defer { worst = 0; lock.unlock() }; return worst }
    }

    static func run() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferryclip-selftest-\(UUID().uuidString)")
        setenv("FERRYCLIP_DATA_DIR", dir.path, 1)
        setenv("FERRYCLIP_LOG_DIR", dir.appendingPathComponent("logs").path, 1)
        Storage.directory = dir
        // SELFTEST_PAIRED seeds one saved phone so the Devices page shows its "add another device" layout.
        let store = PeerStore()
        if ProcessInfo.processInfo.environment["SELFTEST_PAIRED"] != nil { try? store.pin(String(repeating: "B", count: 64), replacing: nil) }
        let server = SyncServer(identity: try! DeviceIdentity.generate(), store: store, port: 48999, advertise: false)
        let model = AppModel(server: server)
        model.clipboard.stop()
        for i in 0..<40 { model.historyStore.record("Sample clip \(i)", direction: i % 3 == 0 ? "Received" : "Copied") }

        // Same window setup as AppDelegate.showWindow.
        let w = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1180, height: 780), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.appearance = NSAppearance(named: .darkAqua)
        w.backgroundColor = NSColor(Theme.base)
        w.contentView = FirstClickHostingView(rootView: RootView().environmentObject(model))
        NSApp.setActivationPolicy(.regular)
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Watchdog: ping the main queue every 20 ms and record how late each ping runs.
        let stall = Stall()
        Thread.detachNewThread {
            while true {
                let sent = DispatchTime.now().uptimeNanoseconds
                let done = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { stall.note(Double(DispatchTime.now().uptimeNanoseconds - sent) / 1e6); done.signal() }
                if done.wait(timeout: .now() + 5) == .timedOut { stall.note(5000); print("!! main thread blocked > 5 s"); fflush(stdout) }
                usleep(20_000)
            }
        }

        let shots = ProcessInfo.processInfo.environment["SELFTEST_SHOTS"].map { URL(fileURLWithPath: $0) }
        func shot(_ name: String) {
            guard let shots, let view = w.contentView else { return }
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: shots.appendingPathComponent(name + ".png"))
            print("   shot \(name) \(Int(view.bounds.width))x\(Int(view.bounds.height))")
        }
        /// Click at a point given in top-left-origin content coordinates (as measured on the screenshot).
        func click(_ x: CGFloat, _ y: CGFloat) {
            if ProcessInfo.processInfo.environment["SELFTEST_CG"] != nil {
                // Route through the window server like a real mouse: screen coords (top-left origin of main display).
                let frame = w.frame, screenH = NSScreen.screens[0].frame.height
                let content = w.contentRect(forFrameRect: frame)
                let pt = CGPoint(x: content.minX + x, y: screenH - (content.maxY - y))
                let src = CGEventSource(stateID: .hidSystemState)
                for (type, delay) in [(CGEventType.mouseMoved, 0.0), (.leftMouseDown, 0.05), (.leftMouseUp, 0.12)] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        let e = CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: pt, mouseButton: .left)
                        e?.postToPid(getpid())
                    }
                }
                return
            }
            let h = w.contentView!.bounds.height
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: h - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)!
                NSApp.postEvent(e, atStart: false)
            }
        }
        NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { n in
            print("   (menu began tracking: \((n.object as? NSMenu)?.items.map(\.title) ?? []))"); fflush(stdout)
            let menu = n.object as? NSMenu
            if let pick = ProcessInfo.processInfo.environment["SELFTEST_MENU_PICK"].flatMap(Int.init), let menu {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { menu.cancelTracking(); menu.performActionForItem(at: pick) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { print("   dialog after pick: \(model.dialog?.title ?? "none")"); fflush(stdout) }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { menu?.cancelTracking() }
            }
        }
        NotificationCenter.default.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: nil) { _ in print("   (menu ended tracking)"); fflush(stdout) }
        let clicks: [(String, CGFloat, CGFloat)] = (ProcessInfo.processInfo.environment["SELFTEST_CLICKS"] ?? "").split(separator: ";").compactMap {
            let f = $0.split(separator: ","); guard f.count == 4 else { return nil }
            return (String(f[0]) + ":" + String(f[1]), CGFloat(Double(f[2])!), CGFloat(Double(f[3])!))
        }
        if !clicks.isEmpty {
            let phone = SyncServer.Phone(id: String(repeating: "A", count: 64), name: "Test phone", connected: true, enabled: true, paused: false, address: "192.168.1.36", since: Date(), last: Date())
            model.debugSet(devices: [phone], history: model.history)
            var clickSteps: [(String, () -> Void)] = [("settle", {})]
            for c in clicks {
                let parts = c.0.split(separator: ":"); let page = Page.allCases.first { "\($0)" == parts[0] } ?? .settings
                clickSteps.append(("click \(parts[1]) on \(page)", {
                    if model.page != page { model.page = page }
                    let rapid = parts[1].hasPrefix("rapid")
                    for k in 0..<(rapid ? 20 : 1) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4 + Double(k) * 0.12) { click(c.1, c.2) } }
                    if rapid { DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { print("   pinned: \(model.history.filter(\.pinned).map(\.text))"); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { shot("after-rapid-late") } } }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { shot("after-\(parts[1])") }
                }))
            }
            runSteps(clickSteps, stall: stall, dir: dir)
            return
        }
        if shots != nil {
            let phone = SyncServer.Phone(id: String(repeating: "A", count: 64), name: "Test phone", connected: true, enabled: true, paused: false, address: "192.168.1.36", since: Date(), last: Date())
            model.debugSet(devices: [phone], history: model.history)
            runSteps([("settle", {}), ("settings", { model.page = .settings }), ("shot", { shot("settings") }), ("devices", { model.page = .devices }), ("shot", { shot("devices") }),
                      ("history", { model.page = .history }), ("shot", { shot("history") })], stall: stall, dir: dir)
            return
        }

        var steps: [(String, () -> Void)] = [
            ("settle", {}),
            ("page settings", { model.page = .settings }),
            ("toggle closeToMenuBar", { model.update { $0.closeToMenuBar.toggle() } }),
            ("toggle autoCopy", { model.update { $0.autoCopyReceived.toggle() } }),
            ("toggle history.save off", { model.update { $0.history.save = false } }),
            ("toggle history.save on", { model.update { $0.history.save = true } }),
            ("limit 100", { model.update { $0.history.limit = 100 } }),
            ("retention 24h", { model.update { $0.history.retentionHours = 24 } }),
            ("skipSensitive", { model.update { $0.history.skipSensitive.toggle() } }),
            ("pause", { model.setPaused(true) }),
            ("resume", { model.setPaused(false) }),
            ("clear dialog", { model.confirmClearHistory() }),
            ("dismiss dialog", { model.dialog = nil }),
            ("page history", { model.page = .history }),
        ]
        steps.append(("rapid pin x30 (stale row value)", {
            guard let first = model.history.first else { print("   no history!"); return }
            for k in 0..<30 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.03) { model.pin(model.history.first(where: { $0.id == first.id }) ?? first) } }
        }))
        steps.append(("after rapid pin", {
            let pinned = model.history.filter(\.pinned).count
            print("   pinned now: \(pinned), history: \(model.history.count)")
        }))
        steps += [("page devices", { model.page = .devices }), ("page dashboard", { model.page = .dashboard }), ("page settings again", { model.page = .settings })]

        runSteps(steps, stall: stall, dir: dir)
    }

    static func runSteps(_ steps: [(String, () -> Void)], stall: Stall, dir: URL) {
        var index = 0
        func next() {
            let worst = stall.take()
            if index > 0 { print(String(format: "%-34@ worst main stall %6.0f ms", steps[index - 1].0 as NSString, worst)); fflush(stdout) }
            guard index < steps.count else { try? FileManager.default.removeItem(at: dir); exit(0) }
            let step = steps[index]; index += 1
            step.1()
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: next)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: next)
    }
}
#endif
