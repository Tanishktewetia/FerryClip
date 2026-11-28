import Foundation
import FerryClipCore

// Development harness: runs the real SyncServer headless with an isolated data dir.
// Usage: FERRYCLIP_DATA_DIR=/tmp/x FerryClipDevServer [port]
setvbuf(stdout, nil, _IOLBF, 0)
Log.shared.echo = true
let port = UInt16(CommandLine.arguments.dropFirst().first ?? "") ?? 48653
let identity = try DeviceIdentity.loadOrCreate(at: Storage.url("identity.plist"))
print("FINGERPRINT \(identity.fingerprint)")
let server = SyncServer(identity: identity, port: port, advertise: false, heartbeatInterval: 5)
server.onPairingCode = { print("CODE \($0)") }
server.onNotice = { print("NOTICE \($0)") }
server.onIncomingText = { print("INCOMING \($0)") }
server.clipboardSink = { _ in true }
server.onChange = { print("PHONES \(server.phones.map { "\($0.name)|connected=\($0.connected)" })") }
server.start()
DispatchQueue.global().async {
    while let line = readLine() {
        if line == "pair" { _ = try? server.beginPairing() }
        else if line.hasPrefix("send ") { server.broadcast(String(line.dropFirst(5))) }
        else if line == "quit" { exit(0) }
    }
}
dispatchMain()
