import Foundation
import Network
import Security

/// mTLS 1.3 clipboard server on TCP 48653 — a port of `ClipSync.Windows/Transport/SyncServer.cs`.
///
/// Wire behaviour expected by the Android app:
/// * ALPN `clipsync-probe/1` → `INFO|<b64 host>|<pairing open 0/1>` then close.
/// * ALPN `clipsync-pair/1`  → `PAIR|<fp>`, `META|<b64 host>|<ms left>`, then up to three `CONFIRM|<code>` lines.
/// * No ALPN (sync)          → paired phones get `READY\n`, then CSP1 frames; unknown phones get `PAIR_REJECTED`.
///
/// All mutable state lives on `queue`. Callbacks are delivered asynchronously on the main queue.
public final class SyncServer {
    public static let defaultPort: UInt16 = 48653
    public static let pairProtocol = "clipsync-pair/1"
    public static let probeProtocol = "clipsync-probe/1"

    public struct Phone: Equatable {
        public var id: String, name: String, connected: Bool, enabled: Bool, paused: Bool
        public var address: String?, since: Date?, last: Date?
        public init(id: String, name: String, connected: Bool, enabled: Bool, paused: Bool, address: String?, since: Date?, last: Date?) {
            self.id = id; self.name = name; self.connected = connected; self.enabled = enabled; self.paused = paused
            self.address = address; self.since = since; self.last = last
        }
    }

    // MARK: Callbacks (main queue)
    public var onChange: (() -> Void)?
    public var onPairingCode: ((String) -> Void)?
    public var onNotice: ((String) -> Void)?
    public var onIncomingText: ((String) -> Void)?
    /// Applies received text to the local clipboard. Returning false drops the connection so the phone replays later.
    public var clipboardSink: ((String) -> Bool)?

    // MARK: State (queue only)
    let queue = DispatchQueue(label: "ferryclip.server")
    private let identity: DeviceIdentity
    private let store: PeerStore
    private let port: UInt16
    private let advertise: Bool
    private let pairingDuration: TimeInterval
    private let heartbeatInterval: TimeInterval
    private let hostLabel: String
    private var listener: NWListener?
    private var announcer: LanAnnouncer?
    private var stopped = false

    private final class Client {
        let connection: NWConnection
        var peer: String?
        var modern = false
        /// Uptime of the last frame of any kind from the phone (its PINGs and clips count, not only PONGs).
        var lastPong: UInt64 = 0
        var pingSent: UInt64 = 0
        var rttLogged = 0
        let frames = FrameReader()
        var lineBuffer = Data()
        var heartbeat: DispatchSourceTimer?
        var address: String?
        var closed = false
        init(_ c: NWConnection) { connection = c }
    }
    private var connections: [ObjectIdentifier: Client] = [:]   // every live socket (keeps strong refs)
    private var clients: [Client] = []                           // ready sync sockets
    private var peerEpochs: [String: Int] = [:]
    private var peerInfo: [String: (address: String?, since: Date?, last: Date?)] = [:]
    private var peerJournals: [String: ReconnectJournal] = [:]
    private let journal: ReconnectJournal
    private var paused = false
    private var trustGeneration = 0
    private var pairUntil = Date.distantPast
    private var pairCode: String?
    private var replacementPeer: String?
    private var pairAttempts = 0
    private var pairGeneration = 0
    private var pairRestartRequired = false
    private var pairBusy = false
    public var replayOnConnect = true
    /// A clip older than this is not pushed to a phone when it reconnects. Phones mostly reconnect when they are
    /// unlocked, so replaying a copy from hours ago overwrote whatever was on the phone with seemingly random old text.
    public var replayMaxAge: TimeInterval = 10 * 60
    /// Missed heartbeats tolerated before a phone is dropped. A phone with its screen off often answers slowly or
    /// skips a beat; dropping it after two misses left it disconnected until the next unlock.
    static let missedHeartbeatLimit = 4.0

    public var fingerprint: String { identity.fingerprint }

    public init(identity: DeviceIdentity, store: PeerStore = PeerStore(), port: UInt16 = SyncServer.defaultPort, advertise: Bool = true,
                pairingDuration: TimeInterval = 120, heartbeatInterval: TimeInterval = 15, hostName: String = LocalNetwork.computerName) {
        self.identity = identity; self.store = store; self.port = port; self.advertise = advertise
        self.pairingDuration = pairingDuration; self.heartbeatInterval = heartbeatInterval
        self.hostLabel = Data(String(hostName.prefix(80)).utf8).base64EncodedString()
        journal = ReconnectJournal(deviceId: identity.fingerprint)
    }

    // MARK: Lifecycle

    public func start() { queue.async { self.startListener() } }

    public func stop() {
        queue.sync {
            stopped = true
            listener?.cancel(); listener = nil
            announcer?.stop(); announcer = nil
            for c in Array(connections.values) { close(c, notify: false) }
        }
    }

    private func startListener() {
        guard !stopped else { return }
        do {
            let params = NWParameters(tls: makeTLSOptions(), tcp: {
                let t = NWProtocolTCP.Options(); t.noDelay = true; t.connectionTimeout = 10; return t
            }())
            params.allowLocalEndpointReuse = true
            params.includePeerToPeer = false
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: port)!)
            if advertise { l.service = NWListener.Service(name: "FerryClip-\(ProcessInfo.processInfo.processIdentifier)", type: "_clipsync._tcp") }
            l.newConnectionHandler = { [weak self] c in self?.accept(c) }
            l.stateUpdateHandler = { [weak self] state in self?.listenerState(state) }
            listener = l
            l.start(queue: queue)
        } catch {
            Log.shared.warn("Listener could not be created: \(error)")
            retryListener()
        }
    }

    private func listenerState(_ state: NWListener.State) {
        switch state {
        case .ready:
            Log.shared.info("mTLS sync server listening on Wi-Fi/LAN port \(port)")
            if advertise, announcer == nil { announcer = LanAnnouncer(port: port) }
        case .failed(let error):
            Log.shared.warn("Listener failed: \(error)")
            if case .posix(let code) = error, code == .EADDRINUSE {
                notice("Port \(port) is in use. Quit any other FerryClip copy; retrying…")
            }
            listener?.cancel(); listener = nil
            retryListener()
        default: break
        }
    }

    private func retryListener() {
        queue.asyncAfter(deadline: .now() + 5) { [weak self] in self?.startListener() }
    }

    private func makeTLSOptions() -> NWProtocolTLS.Options {
        let tls = NWProtocolTLS.Options()
        let sec = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(sec, .TLSv13)
        sec_protocol_options_set_max_tls_protocol_version(sec, .TLSv13)
        sec_protocol_options_set_local_identity(sec, sec_identity_create(identity.identity)!)
        sec_protocol_options_add_tls_application_protocol(sec, SyncServer.pairProtocol)
        sec_protocol_options_add_tls_application_protocol(sec, SyncServer.probeProtocol)
        sec_protocol_options_set_peer_authentication_required(sec, true)
        // Certificates are trusted by exact pin (or an open pairing window), never by CA/expiry/hostname.
        sec_protocol_options_set_verify_block(sec, { [weak self] _, trust, complete in
            guard let self, let fp = SyncServer.leafFingerprint(sec_trust_copy_ref(trust).takeRetainedValue()) else { complete(false); return }
            complete(self.validatePeer(fp))
        }, queue)
        return tls
    }

    private static func leafFingerprint(_ trust: SecTrust) -> String? {
        guard let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first else { return nil }
        return Fingerprint.of(SecCertificateCopyData(leaf) as Data)
    }

    private func validatePeer(_ fp: String) -> Bool {
        store.find(fp)?.enabled == true || Date() < pairUntil
    }

    // MARK: Connections

    private func accept(_ connection: NWConnection) {
        guard !stopped else { connection.cancel(); return }
        guard let remote = SyncServer.remoteAddress(connection.endpoint), LocalNetwork.isLocalPeer(remote.bytes) else {
            Log.shared.warn("Remote peer rejected: outside local private/VPN address space")
            connection.cancel(); return
        }
        let c = Client(connection)
        c.address = remote.text
        Log.shared.info("Incoming connection from \(remote.text)")
        connections[ObjectIdentifier(c)] = c
        let generation = trustGeneration
        connection.stateUpdateHandler = { [weak self, weak c] state in
            guard let self, let c else { return }
            switch state {
            case .ready: self.ready(c, trustGeneration: generation)
            case .failed(let e):
                Log.shared.warn("Client connection ended: \(SyncServer.describe(e))")
                self.close(c)
            case .cancelled: self.close(c)
            case .waiting(let e): Log.shared.warn("Client connection waiting: \(SyncServer.describe(e))")
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 10) { [weak self, weak c] in
            guard let self, let c, !c.closed, c.peer == nil else { return }
            Log.shared.warn("TLS handshake timed out")
            self.close(c)
        }
    }

    private func ready(_ c: Client, trustGeneration generation: Int) {
        guard generation == trustGeneration, let (peer, alpn) = tlsInfo(c.connection) else { close(c); return }
        c.peer = peer
        if alpn == SyncServer.pairProtocol || alpn == SyncServer.probeProtocol {
            handleControl(c, peer: peer, probe: alpn == SyncServer.probeProtocol, trustGeneration: generation)
            return
        }
        guard store.find(peer) != nil else {
            // Plain sync sockets never establish trust: only the code-entry ALPN flow can.
            Log.shared.warn("Unpaired legacy sync handshake rejected; explicit mobile code entry is required")
            sendLine(c, "PAIR_REJECTED") { [weak self] in self?.close(c) }
            return
        }
        let epoch = peerEpochs[peer, default: 0]
        guard store.find(peer)?.enabled == true else { close(c); return }
        for old in clients where old.peer == peer { close(old, notify: false) }
        send(c, Data("READY\n".utf8))
        clients.append(c)
        let now = Date()
        peerInfo[peer] = (c.address, now, now)
        Log.shared.info("Phone connected from \(c.address ?? "?")")
        changed()
        startHeartbeat(c)
        receiveFrames(c, peer: peer, epoch: epoch, generation: generation)
    }

    private func receiveFrames(_ c: Client, peer: String, epoch: Int, generation: Int) {
        c.connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self, weak c] data, _, complete, error in
            guard let self, let c, !c.closed else { return }
            if let data, !data.isEmpty {
                c.lastPong = DispatchTime.now().uptimeNanoseconds   // any traffic proves the phone is alive
                do {
                    for m in try c.frames.push(data) {
                        guard try self.handleFrame(m, c, peer: peer, epoch: epoch, generation: generation) else { return }
                    }
                } catch {
                    Log.shared.warn("Client connection ended: protocol error \(error)")
                    self.close(c); return
                }
            }
            if complete || error != nil { self.close(c); return }
            self.receiveFrames(c, peer: peer, epoch: epoch, generation: generation)
        }
    }

    /// Returns false when the connection was closed.
    private func handleFrame(_ m: ClipMessage, _ c: Client, peer: String, epoch: Int, generation: Int) throws -> Bool {
        guard generation == trustGeneration, clients.contains(where: { $0 === c }), epoch == peerEpochs[peer, default: 0], store.find(peer)?.enabled == true else {
            close(c); return false
        }
        let peerJournal = journalFor(peer)
        var incoming: String?
        var accepted: ClipMessage?
        if m.type == .hello, let origin = SessionProtocol.origin(m), !c.modern {
            c.modern = true
            try peerJournal.observe(m.lamport); try journal.observe(m.lamport)
            c.lastPong = DispatchTime.now().uptimeNanoseconds
            send(c, try FrameCodec.encode(SessionProtocol.hello(latest: peerJournal.latest, replay: replayOnConnect && !peerPaused(peer))))
            if !peerPaused(peer), SessionProtocol.replay(m), let newest = peerJournal.latest, SessionProtocol.newer(newest, clock: m.lamport, origin: origin) {
                if let at = peerJournal.latestAt, Date().timeIntervalSince(at) > replayMaxAge {
                    Log.shared.info("Reconnect replay skipped: newest clip is older than \(Int(replayMaxAge / 60)) min")
                } else {
                    send(c, try FrameCodec.encode(newest))
                }
            }
        } else if m.type == .ping, c.modern {
            send(c, try FrameCodec.encode(ClipMessage(.pong)))
        } else if m.type == .pong {
            c.lastPong = DispatchTime.now().uptimeNanoseconds
            if c.pingSent > 0 {
                let ms = Double(c.lastPong - c.pingSent) / 1e6
                if c.rttLogged < 3 || ms > 500 { c.rttLogged += 1; Log.shared.info(String(format: "Heartbeat round trip %.0f ms", ms)) }
                c.pingSent = 0
            }
        } else if !peerPaused(peer), m.type == .state, c.modern {
            try journal.observe(m.lamport)
            if try peerJournal.accept(m) { accepted = m; incoming = m.text ?? "" }
        } else if !peerPaused(peer), m.type == .text {
            let text = m.text ?? ""
            let local = try peerJournal.local(text)
            try journal.observe(local.lamport)
            accepted = local; incoming = text
        }
        if let text = incoming {
            peerInfo[peer]?.last = Date()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.clipboardSink?(text) == false {
                    self.queue.async {
                        if peerJournal.latest == accepted { peerJournal.clear() }
                        Log.shared.warn("Clipboard apply failed; reconnect for latest replay")
                        self.close(c)
                    }
                } else {
                    self.onIncomingText?(text)
                }
            }
        }
        return true
    }

    private func startHeartbeat(_ c: Client) {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + heartbeatInterval, repeating: heartbeatInterval)
        timer.setEventHandler { [weak self, weak c] in
            guard let self, let c, !c.closed, self.clients.contains(where: { $0 === c }) else { return }
            guard c.modern else { return }
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - c.lastPong) / 1e9
            if elapsed >= self.heartbeatInterval * SyncServer.missedHeartbeatLimit {
                Log.shared.warn("Phone silent for \(Int(elapsed)) s (\(Int(SyncServer.missedHeartbeatLimit)) heartbeats); closing stale connection")
                self.close(c); return
            }
            if let ping = try? FrameCodec.encode(ClipMessage(.ping)) { c.pingSent = DispatchTime.now().uptimeNanoseconds; self.send(c, ping) }
        }
        c.heartbeat = timer
        timer.resume()
    }

    // MARK: Pairing / probe control sockets (never carry clipboard data)

    private func handleControl(_ c: Client, peer: String, probe: Bool, trustGeneration generation: Int) {
        let epoch = peerEpochs[peer, default: 0]
        if probe {
            Log.shared.info("Status check answered (pairing \(Date() < pairUntil && pairCode != nil ? "open" : "closed"))")
            sendLine(c, "INFO|\(hostLabel)|\(Date() < pairUntil && pairCode != nil ? 1 : 0)") { [weak self] in self?.close(c) }
            return
        }
        if pairBusy {
            notice("Pairing rejected: another request is already being confirmed.")
            Log.shared.info("Pairing request refused: another phone is confirming")
            sendLine(c, "PAIR_BUSY") { [weak self] in self?.close(c) }
            return
        }
        guard let code = pairCode, !pairRestartRequired, Date() < pairUntil else {
            Log.shared.info("Pairing request refused: no active code on this Mac")
            sendLine(c, "PAIR_CLOSED") { [weak self] in self?.close(c) }
            return
        }
        pairBusy = true
        let deadline = pairUntil, pairGen = pairGeneration
        var done = false
        func finish() {
            guard !done else { return }
            done = true; pairBusy = false
            close(c)
        }
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, !done else { return }
            self.notice("Pairing timed out. Generate code to connect for a new code.")
            self.sendLine(c, "PAIR_TIMEOUT") { finish() }
            self.queue.asyncAfter(deadline: .now() + 0.5) { finish() }
        }
        queue.asyncAfter(deadline: .now() + max(0, deadline.timeIntervalSinceNow), execute: timeout)

        sendLine(c, "PAIR|\(identity.fingerprint)")
        sendLine(c, "META|\(hostLabel)|\(max(1, Int64(deadline.timeIntervalSinceNow * 1000)))")

        func attempt(_ n: Int) {
            readLine(c) { [weak self] result in
                guard let self, !done else { return }
                guard case .success(let line) = result else { timeout.cancel(); finish(); return }
                if line == "CANCEL" { timeout.cancel(); finish(); return }
                if line != "CONFIRM|" + code {
                    guard pairGen == self.pairGeneration, self.pairCode != nil else { timeout.cancel(); finish(); return }
                    self.pairAttempts += 1
                    let remaining = 3 - self.pairAttempts
                    if remaining <= 0 {
                        self.pairUntil = .distantPast; self.pairCode = nil; self.pairRestartRequired = true
                        timeout.cancel()
                        self.sendLine(c, "PAIR_REJECTED") { finish() }
                        self.notice("Three incorrect codes. Generate code to connect to generate another code.")
                        self.pairingCode("")
                        return
                    }
                    Log.shared.info("Wrong pairing code entered (\(remaining) tries left)")
                    self.sendLine(c, "WRONG|\(remaining)")
                    if n < 3 { attempt(n + 1) } else { timeout.cancel(); finish() }
                    return
                }
                guard epoch == self.peerEpochs[peer, default: 0], generation == self.trustGeneration, Date() < deadline,
                      pairGen == self.pairGeneration, self.pairCode == code else { timeout.cancel(); finish(); return }
                let replacement = self.replacementPeer
                do { try self.store.pin(peer, replacing: replacement) } catch {
                    Log.shared.warn("Could not save paired phone: \(error)")
                    timeout.cancel(); finish(); return
                }
                if let replacement, replacement.caseInsensitiveCompare(peer) != .orderedSame { self.revokePhone(replacement) }
                self.replacementPeer = nil; self.pairUntil = .distantPast; self.pairCode = nil; self.pairRestartRequired = false
                timeout.cancel()
                Log.shared.info("Phone paired by explicit code entry")
                self.sendLine(c, "PAIRED|\(self.hostLabel)")
                self.readLine(c, timeout: 0.7) { [weak self] nameResult in
                    guard let self else { return }
                    if case .success(let nameLine) = nameResult, nameLine.hasPrefix("NAME|"),
                       let data = Data(base64Encoded: String(nameLine.dropFirst(5))), let name = String(data: data, encoding: .utf8),
                       epoch == self.peerEpochs[peer, default: 0], generation == self.trustGeneration,
                       self.store.find(peer)?.name == PeerStore.defaultName {
                        try? self.store.rename(peer, String(name.prefix(48)))
                    }
                    self.pairingCode("")
                    self.changed()
                    finish()
                }
            }
        }
        attempt(1)
    }

    private enum LineError: Error { case closed, invalid, timeout }

    /// Reads one ASCII bootstrap line (≤256 bytes), mirroring `SyncServer.ReadLineAsync`.
    private func readLine(_ c: Client, timeout: TimeInterval? = nil, _ completion: @escaping (Result<String, Error>) -> Void) {
        var finished = false
        let finish: (Result<String, Error>) -> Void = { r in if !finished { finished = true; completion(r) } }
        if let timeout { queue.asyncAfter(deadline: .now() + timeout) { finish(.failure(LineError.timeout)) } }
        func step() {
            if let nl = c.lineBuffer.firstIndex(of: 10) {
                let line = c.lineBuffer[c.lineBuffer.startIndex..<nl]
                c.lineBuffer = Data(c.lineBuffer[(nl + 1)...])
                guard line.allSatisfy({ ($0 >= 32 && $0 <= 126) || $0 == 13 }) else { finish(.failure(LineError.invalid)); return }
                var text = String(decoding: line, as: UTF8.self)
                while text.hasSuffix("\r") { text.removeLast() }
                finish(.success(text)); return
            }
            if c.lineBuffer.count >= 256 { finish(.failure(LineError.invalid)); return }
            c.connection.receive(minimumIncompleteLength: 1, maximumLength: 512) { data, _, complete, error in
                guard !finished else { if let data { c.lineBuffer.append(data) }; return }
                if let data { c.lineBuffer.append(data) }
                if c.lineBuffer.contains(10) { step(); return }
                if complete || error != nil || c.closed { finish(.failure(LineError.closed)); return }
                step()
            }
        }
        step()
    }

    private func sendLine(_ c: Client, _ line: String, then: (() -> Void)? = nil) {
        send(c, Data((line + "\n").utf8), then: then)
    }

    private func send(_ c: Client, _ data: Data, then: (() -> Void)? = nil) {
        guard !c.closed else { then?(); return }
        c.connection.send(content: data, completion: .contentProcessed { [weak self] error in
            if error != nil { self?.close(c) }
            then?()
        })
    }

    private func close(_ c: Client, notify: Bool = true) {
        guard !c.closed else { return }
        c.closed = true
        c.heartbeat?.cancel(); c.heartbeat = nil
        c.connection.stateUpdateHandler = nil
        c.connection.cancel()
        connections[ObjectIdentifier(c)] = nil
        let wasClient = clients.contains { $0 === c }
        clients.removeAll { $0 === c }
        if let peer = c.peer, wasClient, !clients.contains(where: { $0.peer == peer }), let info = peerInfo[peer] {
            peerInfo[peer] = (info.address, nil, Date())
        }
        if wasClient {
            Log.shared.info("Phone disconnected")
            if notify { changed() }
        }
    }

    private func journalFor(_ peer: String) -> ReconnectJournal {
        if let j = peerJournals[peer] { return j }
        let j = ReconnectJournal(deviceId: identity.fingerprint); peerJournals[peer] = j; return j
    }

    private func peerPaused(_ peer: String) -> Bool { paused || store.find(peer)?.paused != false }

    private func revokePhone(_ id: String) {
        journalFor(id).clear()
        if let info = peerInfo[id] { peerInfo[id] = (info.address, nil, info.last) }
        peerEpochs[id, default: 0] += 1
        for c in clients where c.peer?.caseInsensitiveCompare(id) == .orderedSame { close(c, notify: false) }
    }

    // MARK: Public API (any thread)

    public var phones: [Phone] {
        queue.sync {
            store.peers.map { p in
                let info = peerInfo[p.fingerprint]
                return Phone(id: p.fingerprint, name: p.name, connected: clients.contains { $0.peer == p.fingerprint },
                             enabled: p.enabled, paused: p.paused, address: info?.address, since: info?.since, last: info?.last)
            }
        }
    }

    public var isPaused: Bool {
        get { queue.sync { paused } }
        set { queue.sync { paused = newValue; if newValue { journal.clear() } }; changed() }
    }

    public var pairingExpiresAt: Date? { queue.sync { pairCode == nil ? nil : pairUntil } }
    public var currentPairingCode: String? { queue.sync { pairCode != nil && Date() < pairUntil ? pairCode : nil } }

    @discardableResult
    public func beginPairing(replacing replacement: String? = nil) throws -> String {
        let code = String(format: "%06d", Int.random(in: 0..<1_000_000))
        let generation: Int = try queue.sync {
            if let replacement, store.find(replacement) == nil { throw PeerStoreError.notPaired }
            replacementPeer = replacement
            pairUntil = Date().addingTimeInterval(pairingDuration)
            pairCode = code; pairAttempts = 0; pairRestartRequired = false
            pairGeneration += 1
            return pairGeneration
        }
        Log.shared.info("Explicit one-time pairing code opened")
        pairingCode(code)
        queue.asyncAfter(deadline: .now() + pairingDuration) { [weak self] in
            guard let self, generation == self.pairGeneration, self.pairUntil != .distantPast else { return }
            self.pairUntil = .distantPast; self.pairCode = nil
            self.notice("Pairing timed out. Generate code to connect for a new code.")
            self.pairingCode("")
        }
        return code
    }

    /// Closes an open pairing window at once, so its code stops working. Returns false if none was open.
    @discardableResult
    public func cancelPairing() -> Bool {
        let wasOpen: Bool = queue.sync {
            guard pairCode != nil else { return false }
            pairUntil = .distantPast; pairCode = nil; pairAttempts = 0
            return true
        }
        if wasOpen { Log.shared.info("Pairing code closed by the user") ; changed() }
        return wasOpen
    }

    public func renamePhone(_ id: String, _ name: String) throws {
        try queue.sync { try store.rename(id, name) }
        changed()
    }

    public func setPhonePaused(_ id: String, _ value: Bool) throws {
        try queue.sync {
            try store.update(id) { $0.paused = value }
            if value { journalFor(id).clear() }
        }
        changed()
    }

    public func forgetPhone(_ id: String) throws {
        try queue.sync {
            try store.forget(id)
            revokePhone(id)
            peerInfo[id] = nil
        }
        changed()
    }

    /// Sends local clipboard text to every connected, enabled, unpaused phone.
    public func broadcast(_ text: String) {
        guard text.utf8.count <= SessionProtocol.maxText else { Log.shared.warn("Clipboard skipped: exceeds current CSP1 text limit"); return }
        queue.async { [self] in
            guard !paused, let message = try? journal.local(text) else { return }
            for p in store.peers where p.enabled && !p.paused { _ = try? journalFor(p.fingerprint).accept(message) }
            for c in clients {
                guard let peer = c.peer, !peerPaused(peer), store.find(peer)?.enabled == true else { continue }
                _ = try? journalFor(peer).accept(message)
                if let frame = try? FrameCodec.encode(c.modern ? message : ClipMessage(.text, text: text)) { send(c, frame) }
            }
        }
    }

    // MARK: Helpers

    private func changed() { DispatchQueue.main.async { [weak self] in self?.onChange?() } }
    private func notice(_ m: String) { DispatchQueue.main.async { [weak self] in self?.onNotice?(m); self?.onChange?() } }
    private func pairingCode(_ code: String) { DispatchQueue.main.async { [weak self] in self?.onPairingCode?(code); self?.onChange?() } }

    private func tlsInfo(_ connection: NWConnection) -> (String, String?)? {
        guard let md = connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata else { return nil }
        let sec = md.securityProtocolMetadata
        var fp: String?
        _ = sec_protocol_metadata_access_peer_certificate_chain(sec) { cert in
            if fp == nil { fp = Fingerprint.of(SecCertificateCopyData(sec_certificate_copy_ref(cert).takeRetainedValue()) as Data) }
        }
        guard let fp else { return nil }
        let alpn = sec_protocol_metadata_get_negotiated_protocol(sec).map { String(cString: $0) }
        return (fp, alpn)
    }

    static func remoteAddress(_ endpoint: NWEndpoint) -> (bytes: [UInt8], text: String)? {
        guard case .hostPort(let host, _) = endpoint else { return nil }
        switch host {
        case .ipv4(let a): let b = [UInt8](a.rawValue); return (b, b.map(String.init).joined(separator: "."))
        case .ipv6(let a):
            let b = [UInt8](a.rawValue)
            if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 0xFF && b[11] == 0xFF { let v4 = Array(b[12...]); return (v4, v4.map(String.init).joined(separator: ".")) }
            return (b, "\(a)".components(separatedBy: "%").first ?? "\(a)")
        default: return nil
        }
    }

    static func describe(_ e: NWError) -> String {
        switch e {
        case .tls(let s): return "TLS \(s)"
        case .posix(let p): return "POSIX \(p.rawValue)"
        case .dns(let d): return "DNS \(d)"
        default: return "\(e)"
        }
    }
}
