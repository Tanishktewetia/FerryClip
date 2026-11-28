import AppKit

let app = NSApplication.shared
#if DEBUG
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    MainActor.assumeIsolated {
        app.setActivationPolicy(.accessory)
        do { try Snapshot.run(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) } catch { print("snapshot failed: \(error)") }
    }
    exit(0)
}
if CommandLine.arguments.contains("--selftest") {
    MainActor.assumeIsolated { SelfTest.run() }
    app.run()
}
#endif
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
