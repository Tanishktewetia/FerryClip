import Foundation

/// CSP1 framing, a byte-for-byte port of `ClipSync.Core/Protocol.cs` and the Android `core` module.
public enum MessageType: UInt8 {
    case text = 1, hello = 2, ack = 3, ping = 4, image = 5, state = 6, pong = 7
}

public struct ClipMessage: Equatable {
    public var type: MessageType
    public var text: String?
    public var bytes: Data?
    public var lamport: Int64
    public var deviceId: String?

    public init(_ type: MessageType, text: String? = nil, bytes: Data? = nil, lamport: Int64 = 0, deviceId: String? = nil) {
        self.type = type; self.text = text; self.bytes = bytes; self.lamport = lamport; self.deviceId = deviceId
    }
}

public enum ProtocolError: Error, Equatable {
    case badMagic, unknownType, oversizeLength, invalidHello, invalidLength, invalidState, invalidClock, clipboardLimit
}

enum BigEndian {
    static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }
    static func read<T: FixedWidthInteger>(_ type: T.Type, _ data: Data, at offset: Int) -> T {
        var value: T = 0
        for i in 0..<MemoryLayout<T>.size { value = (value << 8) | T(data[data.startIndex + offset + i]) }
        return value
    }
}

public enum FrameCodec {
    public static let headerSize = 9
    public static let maxPayloadLength = 16 * 1024 * 1024
    static let magic = Data("CSP1".utf8)

    public static func encode(_ m: ClipMessage) throws -> Data {
        let payload: Data
        switch m.type {
        case .state: payload = try SessionProtocol.encodeState(m)
        case .text: payload = Data((m.text ?? "").utf8)
        case .image: payload = m.bytes ?? Data()
        case .hello: payload = hello(m)
        default: payload = Data()
        }
        guard payload.count <= maxPayloadLength else { throw ProtocolError.oversizeLength }
        var out = Data(capacity: headerSize + payload.count)
        out.append(magic)
        out.append(m.type.rawValue)
        BigEndian.append(Int32(payload.count), to: &out)
        out.append(payload)
        return out
    }

    private static func hello(_ m: ClipMessage) -> Data {
        let id = Data((m.deviceId ?? "").utf8)
        var p = Data(capacity: 10 + id.count)
        BigEndian.append(m.lamport, to: &p)
        BigEndian.append(UInt16(truncatingIfNeeded: id.count), to: &p)
        p.append(id)
        return p
    }

    public static func decode(_ frame: Data) throws -> ClipMessage {
        let f = Data(frame) // re-base indices at 0
        guard f.count >= headerSize, f.prefix(4) == magic else { throw ProtocolError.badMagic }
        guard let type = MessageType(rawValue: f[4]) else { throw ProtocolError.unknownType }
        let n = Int(BigEndian.read(Int32.self, f, at: 5))
        guard n >= 0, n <= maxPayloadLength else { throw ProtocolError.oversizeLength }
        guard f.count == headerSize + n else { throw ProtocolError.invalidLength }
        let q = Data(f.suffix(from: headerSize))
        if type == .hello {
            guard q.count >= 10, q.count == 10 + Int(BigEndian.read(UInt16.self, q, at: 8)) else { throw ProtocolError.invalidHello }
        }
        switch type {
        case .state: return try SessionProtocol.decodeState(q)
        case .text: return ClipMessage(.text, text: String(decoding: q, as: UTF8.self))
        case .image: return ClipMessage(.image, bytes: q)
        case .hello: return ClipMessage(.hello, lamport: BigEndian.read(Int64.self, q, at: 0), deviceId: String(decoding: q.suffix(from: 10), as: UTF8.self))
        default: return ClipMessage(type)
        }
    }
}

/// Accumulates stream bytes and yields complete frames.
public final class FrameReader {
    private var buffer = Data()
    public init() {}
    public func push(_ bytes: Data) throws -> [ClipMessage] {
        buffer.append(bytes)
        var out: [ClipMessage] = []
        while buffer.count >= FrameCodec.headerSize {
            let n = Int(BigEndian.read(Int32.self, buffer, at: 5))
            guard n >= 0, n <= FrameCodec.maxPayloadLength else { throw ProtocolError.oversizeLength }
            guard buffer.count >= FrameCodec.headerSize + n else { break }
            let frame = buffer.prefix(FrameCodec.headerSize + n)
            buffer = Data(buffer.dropFirst(FrameCodec.headerSize + n))
            out.append(try FrameCodec.decode(frame))
        }
        return out
    }
}

/// C# `string.CompareOrdinal` / Kotlin `String.compareTo`: UTF-16 code-unit order.
public func ordinalCompare(_ a: String, _ b: String) -> Int {
    var ia = a.utf16.makeIterator(), ib = b.utf16.makeIterator()
    while true {
        switch (ia.next(), ib.next()) {
        case (nil, nil): return 0
        case (nil, _): return -1
        case (_, nil): return 1
        case let (x?, y?): if x != y { return x < y ? -1 : 1 }
        }
    }
}

/// CSP1 extension negotiated by HELLO `cs7|<origin>|<replay>`.
public enum SessionProtocol {
    public static let maxText = FrameCodec.maxPayloadLength - 266

    public static func hello(latest: ClipMessage?, replay: Bool) -> ClipMessage {
        ClipMessage(.hello, lamport: latest?.lamport ?? 0, deviceId: "cs7|\(latest?.deviceId ?? "")|\(replay ? 1 : 0)")
    }
    public static func origin(_ m: ClipMessage) -> String? {
        guard let parts = m.deviceId?.split(separator: "|", omittingEmptySubsequences: false), parts.count == 3, parts[0] == "cs7" else { return nil }
        return String(parts[1])
    }
    public static func replay(_ m: ClipMessage) -> Bool { m.deviceId?.hasSuffix("|1") == true }
    public static func newer(_ m: ClipMessage, clock: Int64, origin: String) -> Bool {
        m.lamport > clock || (m.lamport == clock && ordinalCompare(m.deviceId ?? "", origin) > 0)
    }

    public static func encodeState(_ m: ClipMessage) throws -> Data {
        let id = Data((m.deviceId ?? "").utf8), text = Data((m.text ?? "").utf8)
        guard m.lamport > 0, m.lamport < Int64.max - 1, (1...256).contains(id.count), text.count <= maxText else { throw ProtocolError.invalidState }
        var p = Data(capacity: 10 + id.count + text.count)
        BigEndian.append(m.lamport, to: &p)
        BigEndian.append(UInt16(id.count), to: &p)
        p.append(id); p.append(text)
        return p
    }

    public static func decodeState(_ payload: Data) throws -> ClipMessage {
        let p = Data(payload)
        guard p.count >= 11 else { throw ProtocolError.invalidState }
        let clock = BigEndian.read(Int64.self, p, at: 0)
        let size = Int(BigEndian.read(UInt16.self, p, at: 8))
        guard clock > 0, clock < Int64.max - 1, (1...256).contains(size), p.count >= 10 + size, p.count - 10 - size <= maxText else { throw ProtocolError.invalidState }
        let id = String(decoding: p[10..<(10 + size)], as: UTF8.self)
        let text = String(decoding: p[(10 + size)...], as: UTF8.self)
        return ClipMessage(.state, text: text, lamport: clock, deviceId: id)
    }
}

/// Single newest-clip slot with a Lamport clock. Not thread-safe: owned by the server queue.
public final class ReconnectJournal {
    private let deviceId: String
    private var clock: Int64 = 0
    public private(set) var latest: ClipMessage? { didSet { latestAt = latest == nil ? nil : Date() } }
    /// When `latest` was last set, so stale clips can be left out of a reconnect replay.
    public private(set) var latestAt: Date?
    public init(deviceId: String) { self.deviceId = deviceId }

    public func local(_ text: String) throws -> ClipMessage {
        guard text.utf8.count <= SessionProtocol.maxText, clock < Int64.max - 1 else { throw ProtocolError.clipboardLimit }
        clock += 1
        let m = ClipMessage(.state, text: text, lamport: clock, deviceId: deviceId)
        latest = m
        return m
    }
    @discardableResult
    public func accept(_ m: ClipMessage) throws -> Bool {
        guard m.lamport > 0, m.lamport < Int64.max - 1, clock < Int64.max - 1 else { throw ProtocolError.invalidClock }
        clock = max(clock, m.lamport) + 1
        if let current = latest, !SessionProtocol.newer(m, clock: current.lamport, origin: current.deviceId ?? "") { return false }
        latest = m
        return true
    }
    public func observe(_ value: Int64) throws {
        guard value >= 0, value < Int64.max - 1, clock < Int64.max - 1 else { throw ProtocolError.invalidClock }
        clock = max(clock, value) + 1
    }
    public func clear() { latest = nil }
}
