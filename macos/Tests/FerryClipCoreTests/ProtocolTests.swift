import Testing
import Foundation
@testable import FerryClipCore

@Suite struct ProtocolTests {
    @Test func stateGoldenBytes() throws {
        // Matches C# FrameCodec.Encode(new ClipMessage(State, "hi", Lamport: 1, DeviceId: "A")).
        let frame = try FrameCodec.encode(ClipMessage(.state, text: "hi", lamport: 1, deviceId: "A"))
        #expect([UInt8](frame) == [0x43, 0x53, 0x50, 0x31, 6, 0, 0, 0, 13, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0x41, 0x68, 0x69])
        #expect(try FrameCodec.decode(frame) == ClipMessage(.state, text: "hi", lamport: 1, deviceId: "A"))
    }

    @Test func helloRoundTrip() throws {
        let hello = SessionProtocol.hello(latest: ClipMessage(.state, text: "x", lamport: 7, deviceId: "PC"), replay: true)
        #expect(hello.deviceId == "cs7|PC|1")
        let decoded = try FrameCodec.decode(try FrameCodec.encode(hello))
        #expect(decoded.lamport == 7)
        #expect(SessionProtocol.origin(decoded) == "PC")
        #expect(SessionProtocol.replay(decoded))
        #expect(SessionProtocol.origin(ClipMessage(.hello, deviceId: "cs7||0")) == "")
    }

    @Test func readerHandlesSplitAndCoalescedFrames() throws {
        let a = try FrameCodec.encode(ClipMessage(.text, text: "héllo 👋"))
        let b = try FrameCodec.encode(ClipMessage(.ping))
        let all = a + b
        let reader = FrameReader()
        #expect(try reader.push(all.prefix(5)).isEmpty)
        let rest = try reader.push(all.dropFirst(5))
        #expect(rest.map(\.type) == [.text, .ping])
        #expect(rest[0].text == "héllo 👋")
    }

    @Test func rejectsBadFrames() {
        #expect(throws: ProtocolError.badMagic) { try FrameCodec.decode(Data("XXXX\u{1}\0\0\0\0".utf8)) }
        #expect(throws: ProtocolError.unknownType) { try FrameCodec.decode(Data([0x43, 0x53, 0x50, 0x31, 99, 0, 0, 0, 0])) }
        #expect(throws: ProtocolError.invalidState) { try SessionProtocol.decodeState(Data([0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 65])) }
    }

    @Test func ordinalMatchesUTF16() {
        #expect(ordinalCompare("B", "a") < 0)       // uppercase before lowercase
        #expect(ordinalCompare("ab", "a") > 0)
        #expect(ordinalCompare("\u{FF5E}", "😀") > 0) // U+FF5E > high surrogate D83D in UTF-16
    }

    @Test func journalOrdering() throws {
        let j = ReconnectJournal(deviceId: "MAC")
        let first = try j.local("one")
        #expect(first.lamport == 1)
        #expect(try j.accept(ClipMessage(.state, text: "phone", lamport: 5, deviceId: "PHONE")))
        #expect(try !j.accept(ClipMessage(.state, text: "old", lamport: 2, deviceId: "PHONE")))
        let next = try j.local("two")
        #expect(next.lamport > 5)
    }
}
