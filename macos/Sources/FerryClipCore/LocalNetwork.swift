import Foundation
import Darwin

public struct IPv4Link: Equatable {
    public var interface: String
    public var address: in_addr
    public var mask: in_addr
    public var addressString: String { LocalNetwork.string(address) }
    public var broadcast: in_addr { in_addr(s_addr: address.s_addr | ~mask.s_addr) }
    public static func == (a: IPv4Link, b: IPv4Link) -> Bool { a.interface == b.interface && a.address.s_addr == b.address.s_addr && a.mask.s_addr == b.mask.s_addr }
}

public enum LocalNetwork {
    public static func string(_ a: in_addr) -> String {
        var a = a; var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        inet_ntop(AF_INET, &a, &buf, socklen_t(INET_ADDRSTRLEN))
        return String(cString: buf)
    }

    /// RFC1918 only, matching `LanAnnouncement.IsPrivate` on Windows and the Android hint parser.
    public static func isRFC1918(_ b: [UInt8]) -> Bool {
        b.count == 4 && (b[0] == 10 || (b[0] == 172 && (16...31).contains(b[1])) || (b[0] == 192 && b[1] == 168))
    }

    /// Accepts loopback, RFC1918, CGNAT/VPN (100.64/10), link-local, and IPv6 ULA/link-local, like `SyncServer.IsLocalAddress`.
    public static func isLocalPeer(_ bytes: [UInt8]) -> Bool {
        if bytes.count == 16 {
            if bytes[0..<10].allSatisfy({ $0 == 0 }) && bytes[10] == 0xFF && bytes[11] == 0xFF { return isLocalPeer(Array(bytes[12...])) }
            if bytes[0..<15].allSatisfy({ $0 == 0 }) && bytes[15] == 1 { return true }
            return (bytes[0] == 0xFE && (bytes[1] & 0xC0) == 0x80) || (bytes[0] & 0xFE) == 0xFC
        }
        guard bytes.count == 4 else { return false }
        return bytes[0] == 127 || isRFC1918(bytes) || (bytes[0] == 100 && (64...127).contains(bytes[1])) || (bytes[0] == 169 && bytes[1] == 254)
    }

    /// Up, non-loopback IPv4 interfaces with a private address.
    public static func privateIPv4Links() -> [IPv4Link] {
        var head: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&head) == 0, let first = head else { return [] }
        defer { freeifaddrs(head) }
        var links: [IPv4Link] = []
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = p.pointee
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET), let mask = ifa.ifa_netmask,
                  ifa.ifa_flags & UInt32(IFF_UP) != 0, ifa.ifa_flags & UInt32(IFF_LOOPBACK) == 0 else { continue }
            let a = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
            let m = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
            let bytes = withUnsafeBytes(of: a.s_addr) { Array($0) }
            guard isRFC1918(bytes) else { continue }
            let link = IPv4Link(interface: String(cString: ifa.ifa_name), address: a, mask: m)
            if !links.contains(link) { links.append(link) }
        }
        return links
    }

    /// User-visible computer name ("Tanishk's MacBook Air"), sent to Android as the PC name.
    public static var computerName: String {
        if let name = Host.current().localizedName, !name.isEmpty { return name }
        return ProcessInfo.processInfo.hostName
    }
}

/// UDP discovery hint every 1.5 s: `FERRYCLIP-LAN/1|<ip>|<port>` to each private subnet broadcast on port 48653.
/// Hints never establish trust; Android still authenticates with TLS + the pinned fingerprint or the pairing code.
public final class LanAnnouncer {
    private let port: UInt16
    private let timer: DispatchSourceTimer
    public static let udpPort: UInt16 = 48653

    public init(port: UInt16) {
        self.port = port
        timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "ferryclip.lan"))
        timer.schedule(deadline: .now(), repeating: 1.5)
        timer.setEventHandler { [weak self] in self?.announce() }
        timer.resume()
    }

    private func announce() {
        for link in LocalNetwork.privateIPv4Links() {
            let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { continue }
            defer { close(fd) }
            var on: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &on, socklen_t(MemoryLayout<Int32>.size))
            var local = sockaddr_in(); local.sin_family = sa_family_t(AF_INET); local.sin_len = UInt8(MemoryLayout<sockaddr_in>.size); local.sin_addr = link.address
            let bound = withUnsafePointer(to: &local) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            guard bound == 0 else { continue }
            var target = sockaddr_in(); target.sin_family = sa_family_t(AF_INET); target.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            target.sin_port = LanAnnouncer.udpPort.bigEndian; target.sin_addr = link.broadcast
            let payload = Array("FERRYCLIP-LAN/1|\(link.addressString)|\(port)".utf8)
            let sent = withUnsafePointer(to: &target) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(fd, payload, payload.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            let result: Int32 = sent < 0 ? errno : 0
            if result != lastResult[link.addressString] {
                lastResult[link.addressString] = result
                if result == 0 { Log.shared.info("LAN announcement sent from \(link.addressString)") }
                else { Log.shared.warn("LAN announcement from \(link.addressString) failed: \(String(cString: strerror(result))) (errno \(result))\(result == EHOSTUNREACH ? ". Local Network access is probably denied in System Settings > Privacy & Security > Local Network" : "")") }
            }
        }
    }
    private var lastResult: [String: Int32] = [:]

    public func stop() { timer.cancel() }
    deinit { timer.cancel() }
}
