import Testing
import Foundation
import Network
import Security
@testable import FerryClipCore

/// Blocking TLS 1.3 client that behaves like the Android app (ECDSA P-256 client certificate, optional ALPN).
final class PhoneClient {
    let connection: NWConnection
    private let queue: DispatchQueue
    private var buffer = Data()
    private(set) var serverFingerprint: String?
    var negotiatedALPN: String?

    init(port: UInt16, identity: DeviceIdentity, alpn: String?) {
        let queue = DispatchQueue(label: "phone")
        self.queue = queue
        let tls = NWProtocolTLS.Options()
        let sec = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(sec, .TLSv13)
        sec_protocol_options_set_max_tls_protocol_version(sec, .TLSv13)
        sec_protocol_options_set_local_identity(sec, sec_identity_create(identity.identity)!)
        if let alpn { sec_protocol_options_add_tls_application_protocol(sec, alpn) }
        var observed: String?
        sec_protocol_options_set_verify_block(sec, { _, trust, complete in
            let t = sec_trust_copy_ref(trust).takeRetainedValue()
            if let leaf = (SecTrustCopyCertificateChain(t) as? [SecCertificate])?.first { observed = Fingerprint.of(SecCertificateCopyData(leaf) as Data) }
            complete(true)
        }, queue)
        connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: NWParameters(tls: tls))
        observe = { observed }
    }
    private var observe: () -> String? = { nil }

    enum Failure: Error { case handshake(String), timeout, closed }

    func start() throws {
        let ready = DispatchSemaphore(value: 0)
        var failure: String?
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready: ready.signal()
            case .failed(let e): failure = "\(e)"; ready.signal()
            case .waiting(let e): failure = "\(e)"; ready.signal()
            default: break
            }
        }
        connection.start(queue: queue)
        guard ready.wait(timeout: .now() + 5) == .success, failure == nil else { throw Failure.handshake(failure ?? "timeout") }
        serverFingerprint = observe()
        if let md = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata {
            negotiatedALPN = sec_protocol_metadata_get_negotiated_protocol(md.securityProtocolMetadata).map { String(cString: $0) }
        }
    }

    func send(_ data: Data) { connection.send(content: data, completion: .idempotent) }
    func sendLine(_ s: String) { send(Data((s + "\n").utf8)) }
    func send(_ m: ClipMessage) throws { send(try FrameCodec.encode(m)) }

    private func fill(timeout: TimeInterval) throws {
        let done = DispatchSemaphore(value: 0)
        var closed = false
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, complete, error in
            if let data { self.buffer.append(data) }
            if (data?.isEmpty ?? true) && (complete || error != nil) { closed = true }
            done.signal()
        }
        guard done.wait(timeout: .now() + timeout) == .success else { throw Failure.timeout }
        if closed { throw Failure.closed }
    }

    func readLine(timeout: TimeInterval = 3) throws -> String {
        while true {
            if let i = buffer.firstIndex(of: 10) {
                let line = String(decoding: buffer[buffer.startIndex..<i], as: UTF8.self)
                buffer = Data(buffer[(i + 1)...]); return line
            }
            try fill(timeout: timeout)
        }
    }

    func readFrame(timeout: TimeInterval = 3) throws -> ClipMessage {
        while true {
            if buffer.count >= 9 {
                let n = Int(buffer[buffer.startIndex + 5]) << 24 | Int(buffer[buffer.startIndex + 6]) << 16 | Int(buffer[buffer.startIndex + 7]) << 8 | Int(buffer[buffer.startIndex + 8])
                if buffer.count >= 9 + n {
                    let frame = buffer.prefix(9 + n); buffer = Data(buffer.dropFirst(9 + n))
                    return try FrameCodec.decode(frame)
                }
            }
            try fill(timeout: timeout)
        }
    }

    func cancel() { connection.cancel() }
}

@Suite(.serialized) struct ServerTests {
    static let dataDir: URL = {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferryclip-tests-\(UUID().uuidString)")
        Storage.directory = dir
        setenv("FERRYCLIP_LOG_DIR", dir.appendingPathComponent("logs").path, 1)   // keep test runs out of the real log
        return dir
    }()

    final class Events {
        var codes: [String] = []
        var incoming: [String] = []
        var sinkResult = true
    }

    func makeServer(port: UInt16, pairing: TimeInterval = 120) throws -> (SyncServer, Events) {
        _ = ServerTests.dataDir
        let id = try DeviceIdentity.generate()
        let server = SyncServer(identity: id, store: PeerStore(fileName: "peers-\(port).json"), port: port, advertise: false,
                                pairingDuration: pairing, heartbeatInterval: 1, hostName: "Test Mac")
        let events = Events()
        server.onPairingCode = { events.codes.append($0) }
        server.onIncomingText = { events.incoming.append($0) }
        server.clipboardSink = { _ in events.sinkResult }
        server.start()
        Thread.sleep(forTimeInterval: 0.5)
        return (server, events)
    }

    /// Pumps the main queue so main-queue callbacks run while the test thread blocks.
    func waitMain(_ seconds: TimeInterval = 0.3) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    @Test func identityPersistsAndParses() throws {
        _ = ServerTests.dataDir
        let url = Storage.url("identity-test.plist")
        let a = try DeviceIdentity.loadOrCreate(at: url)
        let b = try DeviceIdentity.loadOrCreate(at: url)
        #expect(a.fingerprint == b.fingerprint)
        #expect(Fingerprint.isValid(a.fingerprint))
        let perms = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        #expect(perms == 0o600)
    }

    @Test func unpairedPhoneIsRejectedWhenPairingClosed() throws {
        let (server, _) = try makeServer(port: 48801)
        defer { server.stop() }
        let phone = PhoneClient(port: 48801, identity: try .generate(), alpn: SyncServer.probeProtocol)
        #expect(throws: (any Error).self) { try phone.start(); _ = try phone.readLine() }
        phone.cancel()
    }

    @Test func fullAndroidFlow() throws {
        let (server, events) = try makeServer(port: 48802)
        defer { server.stop() }
        let phoneId = try DeviceIdentity.generate()
        let code = try server.beginPairing()

        // 1. Probe during pairing: INFO with base64 host and pairing-open flag.
        let probe = PhoneClient(port: 48802, identity: phoneId, alpn: SyncServer.probeProtocol)
        try probe.start()
        #expect(probe.negotiatedALPN == SyncServer.probeProtocol)
        #expect(try probe.readLine() == "INFO|\(Data("Test Mac".utf8).base64EncodedString())|1")
        probe.cancel()

        // 2. Pair: wrong code once, then the right code, then NAME.
        let pair = PhoneClient(port: 48802, identity: phoneId, alpn: SyncServer.pairProtocol)
        try pair.start()
        #expect(pair.negotiatedALPN == SyncServer.pairProtocol)
        #expect(try pair.readLine() == "PAIR|\(server.fingerprint)")
        #expect(pair.serverFingerprint == server.fingerprint)
        let meta = try pair.readLine().split(separator: "|")
        #expect(meta.count == 3 && meta[0] == "META" && Int(meta[2])! > 100_000)
        pair.sendLine("CONFIRM|" + (code == "000000" ? "111111" : "000000"))
        #expect(try pair.readLine() == "WRONG|2")
        pair.sendLine("CONFIRM|" + code)
        #expect(try pair.readLine().hasPrefix("PAIRED|"))
        pair.sendLine("NAME|" + Data("Pixel Test".utf8).base64EncodedString())
        Thread.sleep(forTimeInterval: 0.3)
        pair.cancel()
        waitMain()
        #expect(server.phones.map(\.name) == ["Pixel Test"])
        #expect(server.currentPairingCode == nil)

        // 3. Sync socket (no ALPN): READY, HELLO exchange, STATE both ways, PING/PONG.
        let sync = PhoneClient(port: 48802, identity: phoneId, alpn: nil)
        try sync.start()
        #expect(sync.negotiatedALPN == nil)
        #expect(try sync.readLine() == "READY")
        try sync.send(SessionProtocol.hello(latest: nil, replay: true))
        let hello = try sync.readFrame()
        #expect(hello.type == .hello && SessionProtocol.origin(hello) != nil)
        waitMain()
        #expect(server.phones.first?.connected == true)

        server.broadcast("from mac ✓")
        let pushed = try sync.readFrame()
        #expect(pushed.type == .state && pushed.text == "from mac ✓" && pushed.deviceId == server.fingerprint)

        try sync.send(ClipMessage(.state, text: "from phone 📱", lamport: pushed.lamport + 1, deviceId: "PHONE-ID"))
        Thread.sleep(forTimeInterval: 0.2); waitMain()
        #expect(events.incoming == ["from phone 📱"])

        try sync.send(ClipMessage(.ping))
        #expect(try sync.readFrame().type == .pong)

        // Server heartbeat: we answer its PINGs, so the link stays up across several intervals.
        for _ in 0..<3 {
            let m = try sync.readFrame(timeout: 2)
            if m.type == .ping { try sync.send(ClipMessage(.pong)) }
        }
        waitMain()
        #expect(server.phones.first?.connected == true)

        // 4. Pausing the phone stops delivery; forgetting it drops the socket.
        try server.setPhonePaused(phoneId.fingerprint, true)
        server.broadcast("should not arrive")
        let next = try sync.readFrame(timeout: 2)
        #expect(next.type == .ping)
        try server.forgetPhone(phoneId.fingerprint)
        #expect(throws: (any Error).self) { while true { _ = try sync.readFrame(timeout: 2) } }
        waitMain()
        #expect(server.phones.isEmpty)
    }

    @Test func unknownPhoneOnSyncSocketGetsRejectedLine() throws {
        let (server, _) = try makeServer(port: 48803)
        defer { server.stop() }
        _ = try server.beginPairing() // window open lets the handshake complete…
        let sync = PhoneClient(port: 48803, identity: try .generate(), alpn: nil)
        try sync.start()
        #expect(try sync.readLine() == "PAIR_REJECTED") // …but sync sockets never establish trust.
        sync.cancel()
    }

    @Test func threeWrongCodesClosePairing() throws {
        let (server, _) = try makeServer(port: 48804)
        defer { server.stop() }
        let code = try server.beginPairing()
        let wrong = code == "123456" ? "654321" : "123456"
        let pair = PhoneClient(port: 48804, identity: try .generate(), alpn: SyncServer.pairProtocol)
        try pair.start()
        _ = try pair.readLine(); _ = try pair.readLine()
        pair.sendLine("CONFIRM|" + wrong); #expect(try pair.readLine() == "WRONG|2")
        pair.sendLine("CONFIRM|" + wrong); #expect(try pair.readLine() == "WRONG|1")
        pair.sendLine("CONFIRM|" + wrong); #expect(try pair.readLine() == "PAIR_REJECTED")
        #expect(server.currentPairingCode == nil)
    }

    @Test func cancelPairingClosesTheCode() throws {
        let (server, _) = try makeServer(port: 48806)
        defer { server.stop() }
        let code = try server.beginPairing()
        #expect(server.currentPairingCode == code)
        #expect(server.cancelPairing())
        #expect(server.currentPairingCode == nil)
        #expect(server.pairingExpiresAt == nil)
        #expect(!server.cancelPairing())
        // A new phone is refused once the window is closed, exactly as when pairing was never opened.
        let pair = PhoneClient(port: 48806, identity: try .generate(), alpn: SyncServer.pairProtocol)
        #expect(throws: (any Error).self) { try pair.start(); _ = try pair.readLine() }
        pair.cancel()
    }

    @Test func replayOnReconnectDeliversNewestClip() throws {
        let (server, _) = try makeServer(port: 48805)
        defer { server.stop() }
        let phoneId = try DeviceIdentity.generate()
        let code = try server.beginPairing()
        let pair = PhoneClient(port: 48805, identity: phoneId, alpn: SyncServer.pairProtocol)
        try pair.start(); _ = try pair.readLine(); _ = try pair.readLine()
        pair.sendLine("CONFIRM|" + code); _ = try pair.readLine(); pair.cancel()
        Thread.sleep(forTimeInterval: 0.9)

        server.broadcast("copied while phone was away")
        Thread.sleep(forTimeInterval: 0.2)
        let sync = PhoneClient(port: 48805, identity: phoneId, alpn: nil)
        try sync.start()
        #expect(try sync.readLine() == "READY")
        try sync.send(SessionProtocol.hello(latest: nil, replay: true))
        #expect(try sync.readFrame().type == .hello)
        let replayed = try sync.readFrame()
        #expect(replayed.type == .state && replayed.text == "copied while phone was away")
        sync.cancel()
    }

    @Test func reconnectDoesNotReplayStaleClip() throws {
        let (server, _) = try makeServer(port: 48807)
        defer { server.stop() }
        server.replayMaxAge = 0.3
        let phoneId = try DeviceIdentity.generate()
        let code = try server.beginPairing()
        let pair = PhoneClient(port: 48807, identity: phoneId, alpn: SyncServer.pairProtocol)
        try pair.start(); _ = try pair.readLine(); _ = try pair.readLine()
        pair.sendLine("CONFIRM|" + code); _ = try pair.readLine(); pair.cancel()
        Thread.sleep(forTimeInterval: 0.9)

        server.broadcast("copied long before the phone came back")
        Thread.sleep(forTimeInterval: 0.6)   // older than replayMaxAge
        let sync = PhoneClient(port: 48807, identity: phoneId, alpn: nil)
        try sync.start()
        #expect(try sync.readLine() == "READY")
        try sync.send(SessionProtocol.hello(latest: nil, replay: true))
        #expect(try sync.readFrame().type == .hello)
        #expect(try sync.readFrame(timeout: 2).type == .ping)   // heartbeat, not the stale clip
        sync.cancel()
    }
}
