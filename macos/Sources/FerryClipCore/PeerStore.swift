import Foundation

/// A paired phone. JSON keys match the Windows `paired-phones.json` record.
public struct Peer: Codable, Equatable {
    public var fingerprint: String
    public var name: String
    public var enabled: Bool = true
    public var paused: Bool = false

    enum CodingKeys: String, CodingKey { case fingerprint = "Fingerprint", name = "Name", enabled = "Enabled", paused = "Paused" }
    public init(fingerprint: String, name: String, enabled: Bool = true, paused: Bool = false) {
        self.fingerprint = fingerprint; self.name = name; self.enabled = enabled; self.paused = paused
    }
}

public enum PeerStoreError: LocalizedError {
    case invalidFingerprint, notPaired, invalidName
    public var errorDescription: String? {
        switch self {
        case .invalidFingerprint: return "Invalid certificate fingerprint"
        case .notPaired: return "Phone is not paired"
        case .invalidName: return "Use a name between 1 and 48 printable characters."
        }
    }
}

/// Persistent paired-phone list. Not thread-safe: owned by the server queue.
public final class PeerStore {
    public static let defaultName = "Paired phone"
    private let fileName: String
    public private(set) var peers: [Peer]

    public init(fileName: String = "paired-phones.json") {
        self.fileName = fileName
        let loaded = (try? Storage.loadJSON([Peer].self, fileName)) ?? []
        // Drop malformed or duplicate identities instead of trusting them.
        var seen = Set<String>()
        peers = loaded.compactMap { p in
            let fp = p.fingerprint.uppercased()
            guard Fingerprint.isValid(fp), !p.name.trimmingCharacters(in: .whitespaces).isEmpty, seen.insert(fp).inserted else { return nil }
            var copy = p; copy.fingerprint = fp; return copy
        }
    }

    public func find(_ fp: String) -> Peer? { peers.first { $0.fingerprint.caseInsensitiveCompare(fp) == .orderedSame } }

    private func save() throws { try Storage.saveJSON(peers, fileName) }

    public func update(_ fp: String, _ change: (inout Peer) -> Void) throws {
        guard let i = peers.firstIndex(where: { $0.fingerprint.caseInsensitiveCompare(fp) == .orderedSame }) else { throw PeerStoreError.notPaired }
        var copy = peers; change(&copy[i]); peers = copy
        try save()
    }

    public func rename(_ fp: String, _ raw: String) throws {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...48).contains(name.count), !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else { throw PeerStoreError.invalidName }
        try update(fp) { $0.name = name }
    }

    public func forget(_ fp: String) throws {
        peers.removeAll { $0.fingerprint.caseInsensitiveCompare(fp) == .orderedSame }
        try save()
    }

    /// Adds a newly paired phone, or swaps a replaced phone's identity while keeping its name and settings.
    public func pin(_ fp: String, replacing replacement: String?) throws {
        guard Fingerprint.isValid(fp) else { throw PeerStoreError.invalidFingerprint }
        let upper = fp.uppercased()
        var next = peers
        if let replacement {
            guard let old = find(replacement) else { throw PeerStoreError.notPaired }
            next.removeAll { $0.fingerprint.caseInsensitiveCompare(replacement) == .orderedSame || $0.fingerprint == upper }
            var moved = old; moved.fingerprint = upper; next.append(moved)
        } else if find(upper) == nil {
            next.append(Peer(fingerprint: upper, name: PeerStore.defaultName))
        }
        peers = next
        try save()
    }
}
