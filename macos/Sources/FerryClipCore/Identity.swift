import Foundation
import Security
import CryptoKit

/// Minimal DER writer: just enough to build one self-signed X.509 v3 certificate.
enum DER {
    static func tlv(_ tag: UInt8, _ body: Data) -> Data {
        var out = Data([tag])
        let n = body.count
        if n < 0x80 { out.append(UInt8(n)) } else {
            var len = withUnsafeBytes(of: UInt32(n).bigEndian) { Data($0) }
            while len.first == 0 { len.removeFirst() }
            out.append(0x80 | UInt8(len.count)); out.append(len)
        }
        out.append(body)
        return out
    }
    static func seq(_ parts: Data...) -> Data { tlv(0x30, parts.reduce(Data(), +)) }
    static func set(_ parts: Data...) -> Data { tlv(0x31, parts.reduce(Data(), +)) }
    static func integer(_ bytes: Data) -> Data {
        var b = bytes
        while b.count > 1, b.first == 0, (b[b.startIndex + 1] & 0x80) == 0 { b.removeFirst() }
        if let first = b.first, first & 0x80 != 0 { b.insert(0, at: 0) }
        return tlv(0x02, b)
    }
    static func integer(_ value: Int) -> Data { integer(Data([UInt8(value)])) }
    static func bitString(_ bytes: Data) -> Data { tlv(0x03, Data([0]) + bytes) }
    static func octetString(_ bytes: Data) -> Data { tlv(0x04, bytes) }
    static func utf8(_ s: String) -> Data { tlv(0x0C, Data(s.utf8)) }
    static func explicit(_ n: UInt8, _ body: Data) -> Data { tlv(0xA0 | n, body) }
    static func utcTime(_ date: Date) -> Data {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyMMddHHmmss'Z'"
        return tlv(0x17, Data(f.string(from: date).utf8))
    }
    static func oid(_ dotted: String) -> Data {
        let arcs = dotted.split(separator: ".").map { UInt64($0)! }
        var body = Data([UInt8(arcs[0] * 40 + arcs[1])])
        for arc in arcs.dropFirst(2) {
            var chunk = [UInt8(arc & 0x7F)]; var v = arc >> 7
            while v > 0 { chunk.insert(UInt8(v & 0x7F) | 0x80, at: 0); v >>= 7 }
            body.append(contentsOf: chunk)
        }
        return tlv(0x06, body)
    }
}

public enum IdentityError: Error { case keyGeneration(String), signing(String), certificate, identity, corrupt }

/// The Mac's long-lived TLS identity (ECDSA P-256, self-signed, CN=ClipSync).
/// Android pins it by SHA-256 of the certificate DER, exactly like the Windows RSA identity.
public final class DeviceIdentity {
    public let certificateDER: Data
    public let certificate: SecCertificate
    public let privateKey: SecKey
    public let identity: SecIdentity
    public var fingerprint: String { Fingerprint.of(certificateDER) }

    private struct Stored: Codable { var certificate: Data; var privateKey: Data }

    init(certificateDER: Data, privateKey: SecKey) throws {
        guard let cert = SecCertificateCreateWithData(nil, certificateDER as CFData) else { throw IdentityError.certificate }
        guard let identity = makeIdentity(cert, privateKey) else { throw IdentityError.identity }
        self.certificateDER = certificateDER; self.certificate = cert; self.privateKey = privateKey; self.identity = identity
    }

    /// Loads `identity.plist` or creates it (0600, inside a 0700 directory).
    public static func loadOrCreate(at url: URL) throws -> DeviceIdentity {
        if FileManager.default.fileExists(atPath: url.path) {
            let stored = try PropertyListDecoder().decode(Stored.self, from: Data(contentsOf: url))
            var error: Unmanaged<CFError>?
            guard let key = SecKeyCreateWithData(stored.privateKey as CFData, [
                kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeyClass: kSecAttrKeyClassPrivate, kSecAttrKeySizeInBits: 256,
            ] as CFDictionary, &error) else { throw IdentityError.corrupt }
            return try DeviceIdentity(certificateDER: stored.certificate, privateKey: key)
        }
        let created = try generate()
        var error: Unmanaged<CFError>?
        guard let raw = SecKeyCopyExternalRepresentation(created.privateKey, &error) as Data? else { throw IdentityError.keyGeneration("export") }
        let data = try PropertyListEncoder().encode(Stored(certificate: created.certificateDER, privateKey: raw))
        try Storage.writeSecret(data, to: url)
        return created
    }

    public static func generate(commonName: String = "ClipSync") throws -> DeviceIdentity {
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateRandomKey([kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits: 256] as CFDictionary, &error),
              let pub = SecKeyCopyPublicKey(key),
              let point = SecKeyCopyExternalRepresentation(pub, &error) as Data? else {
            throw IdentityError.keyGeneration(String(describing: error?.takeRetainedValue()))
        }
        let ecdsaSHA256 = DER.seq(DER.oid("1.2.840.10045.4.3.2"))
        let name = DER.seq(DER.set(DER.seq(DER.oid("2.5.4.3"), DER.utf8(commonName))))
        var serial = Data((0..<16).map { _ in UInt8.random(in: 0...255) }); serial[0] &= 0x7F; serial[0] |= 0x01
        let now = Date()
        let spki = DER.seq(DER.seq(DER.oid("1.2.840.10045.2.1"), DER.oid("1.2.840.10045.3.1.7")), DER.bitString(point))
        let basicConstraints = DER.seq(DER.oid("2.5.29.19"), DER.octetString(DER.seq()))
        let keyUsage = DER.seq(DER.oid("2.5.29.15"), DER.octetString(DER.tlv(0x03, Data([0x07, 0x80]))))
        let tbs = DER.seq(
            DER.explicit(0, DER.integer(2)), DER.integer(serial), ecdsaSHA256, name,
            DER.seq(DER.utcTime(now.addingTimeInterval(-300)), DER.utcTime(now.addingTimeInterval(5 * 365 * 86400))),
            name, spki, DER.explicit(3, DER.seq(basicConstraints, keyUsage)))
        guard let signature = SecKeyCreateSignature(key, .ecdsaSignatureMessageX962SHA256, tbs as CFData, &error) as Data? else {
            throw IdentityError.signing(String(describing: error?.takeRetainedValue()))
        }
        return try DeviceIdentity(certificateDER: DER.seq(tbs, ecdsaSHA256, DER.bitString(signature)), privateKey: key)
    }
}

// SecIdentityCreate is exported by Security.framework on macOS (SecIdentityPriv.h). It pairs a certificate with an
// in-memory key, so the identity never has to be imported into the login keychain (no ACL prompts on rebuilds).
@_silgen_name("SecIdentityCreate")
private func _SecIdentityCreate(_ allocator: CFAllocator?, _ certificate: SecCertificate, _ privateKey: SecKey) -> Unmanaged<SecIdentity>?
private func makeIdentity(_ cert: SecCertificate, _ key: SecKey) -> SecIdentity? { _SecIdentityCreate(nil, cert, key)?.takeRetainedValue() }

public enum Fingerprint {
    /// Uppercase hex SHA-256, identical to Windows `Convert.ToHexString` and Android `hash()`.
    public static func of(_ der: Data) -> String { SHA256.hash(data: der).map { String(format: "%02X", $0) }.joined() }
    public static func isValid(_ s: String) -> Bool { s.count == 64 && s.allSatisfy(\.isHexDigit) }
}
