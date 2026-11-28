import Foundation

public enum Storage {
    /// `~/Library/Application Support/FerryClip`, or `$FERRYCLIP_DATA_DIR` for isolated test runs.
    public static var directory: URL = {
        if let custom = ProcessInfo.processInfo.environment["FERRYCLIP_DATA_DIR"], !custom.isEmpty { return URL(fileURLWithPath: custom, isDirectory: true) }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("FerryClip", isDirectory: true)
    }()

    public static func url(_ name: String) -> URL { directory.appendingPathComponent(name) }

    public static func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    /// Atomic write readable only by the current user.
    public static func writeSecret(_ data: Data, to url: URL) throws {
        try ensureDirectory()
        let temp = url.appendingPathExtension("tmp")
        FileManager.default.createFile(atPath: temp.path, contents: nil, attributes: [.posixPermissions: 0o600])
        try data.write(to: temp)
        _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public static func loadJSON<T: Decodable>(_ type: T.Type, _ name: String) throws -> T? {
        let u = url(name)
        guard FileManager.default.fileExists(atPath: u.path) else { return nil }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: u))
    }

    public static func saveJSON<T: Encodable>(_ value: T, _ name: String) throws {
        try writeSecret(try JSONEncoder().encode(value), to: url(name))
    }
}

/// Plain-text log at `~/Library/Logs/FerryClip/ferryclip.log`. Never logs clipboard contents.
public final class Log {
    public static let shared = Log()
    private let queue = DispatchQueue(label: "ferryclip.log")
    private let url: URL
    private let formatter: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    public var echo = ProcessInfo.processInfo.environment["FERRYCLIP_LOG_STDERR"] != nil

    public var folder: URL { url.deletingLastPathComponent() }

    private init() {
        let dir = ProcessInfo.processInfo.environment["FERRYCLIP_LOG_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/FerryClip", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("ferryclip.log")
        if let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size > 2_000_000 {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent("ferryclip.1.log"))
            try? FileManager.default.moveItem(at: url, to: dir.appendingPathComponent("ferryclip.1.log"))
        }
    }

    public func info(_ message: String) { write("INFO", message) }
    public func warn(_ message: String) { write("WARN", message) }

    private func write(_ level: String, _ message: String) {
        let line = "\(formatter.string(from: Date())) [\(level)] \(message)\n"
        queue.async { [url, echo] in
            if echo { FileHandle.standardError.write(Data(line.utf8)) }
            if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
            else { try? Data(line.utf8).write(to: url) }
        }
    }
}
