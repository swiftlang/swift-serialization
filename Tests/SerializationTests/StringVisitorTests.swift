//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

import Testing
import Serialization
import SerializationJSON

@Suite("String visiting")
struct StringVisitorTests {
    let backslash = "\\"
    func u(_ hex: String) -> String { backslash + "u" + hex }          // `u("0041")` is the JSON escape for "A"
    func quoted(_ body: String) -> String { "\"" + body + "\"" }

    // MARK: - Visitors

    enum Entry: Equatable { case borrowed, pieces, other }

    struct Received: Equatable {
        var entry: Entry
        var pieces: [[UInt8]]       // empty unless the string arrived in pieces
        var text: String
    }

    protocol ProbeVisitor: DeserializationStringVisitor {
        init()
    }

    /// Records how the string arrived, and what it contained.
    struct RecordingVisitor: ProbeVisitor {
        typealias DeserializedValue = Received
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> Received {
            Received(entry: .other, pieces: [], text: String(copying: buffer))
        }
        func visitBorrowedUTF8Bytes(_ span: UTF8Span) throws(DeserializationError) -> Received {
            Received(entry: .borrowed, pieces: [], text: String(copying: span))
        }
        func visitUTF8Bytes(_ iterator: inout some (DeserializationUTF8Iterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> Received {
            var pieces = [[UInt8]]()
            while let piece = try iterator.nextChunk() {
                let span = piece.span
                var chunk = [UInt8]()
                for i in 0..<span.count { chunk.append(span[i]) }
                pieces.append(chunk)
            }
            return Received(entry: .pieces, pieces: pieces, text: String(decoding: pieces.flatMap { $0 }, as: UTF8.self))
        }
    }

    /// Implements only the required method, so it relies on the default implementations to receive the whole string.
    struct RequiredMethodVisitor: ProbeVisitor {
        typealias DeserializedValue = String
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> String { String(copying: buffer) }
    }

    /// Reads at most one piece and returns the first Unicode scalar of the string. Whatever the pieces are, the first
    /// scalar of the first non-empty one is the first scalar of the string.
    struct FirstScalarVisitor: ProbeVisitor {
        typealias DeserializedValue = String
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> String {
            String(copying: buffer).unicodeScalars.first.map { String($0) } ?? ""
        }
        func visitUTF8Bytes(_ iterator: inout some (DeserializationUTF8Iterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> String {
            while let piece = try iterator.nextChunk() {
                if let first = String(copying: piece).unicodeScalars.first { return String(first) }
            }
            return ""
        }
    }

    /// Deserializes a string by handing it to a visitor of type `V`.
    struct Probe<V: ProbeVisitor>: CommonDeserializable where V.DeserializedValue: Copyable & Escapable {
        var value: V.DeserializedValue
        static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Self {
            Self(value: try deserializer.deserializeString(V()))
        }
    }

    func bytes(_ json: String) -> [UInt8] { Array(json.utf8) }

    func run<V: ProbeVisitor>(_ visitor: V.Type, _ json: String) throws -> V.DeserializedValue where V.DeserializedValue: Copyable & Escapable {
        try JSONDeserializer().deserialize(Probe<V>.self, from: bytes(json).span.bytes).value
    }

    func received(_ json: String) throws -> Received { try run(RecordingVisitor.self, json) }

    // MARK: - Tests

    /// A string with no escapes is contiguous in the input, so it is borrowed. A string with an escape arrives in pieces.
    @Test func stringsAreBorrowedUnlessTheyHaveEscapes() throws {
        for text in ["abc", "", "héllo ✓ 😀"] {
            #expect(try received(quoted(text)) == Received(entry: .borrowed, pieces: [], text: text))
        }
        for body in ["a" + backslash + "nb", backslash + "n", backslash + "/"] {
            #expect(try received(quoted(body)).entry == .pieces)
        }
    }

    /// Whatever the pieces are, concatenating them gives the string.
    @Test func piecesConcatenateToTheString() throws {
        var allEscapes = ""; var allEscapesText = ""
        for i in 0..<1000 {
            allEscapes += i % 2 == 0 ? backslash + "n" : u("00e9")
            allEscapesText += i % 2 == 0 ? "\n" : "é"
        }
        let longText = String(repeating: "ab", count: 5_000)
        let cases: [(body: String, text: String)] = [
            ("a" + backslash + "nb", "a\nb"),                                               // an escape between runs
            (backslash + "n", "\n"),                                                        // only an escape
            ("a" + backslash + "n", "a\n"),                                                 // an escape at the end
            (backslash + "nb", "\nb"),                                                      // an escape at the start
            ("é" + backslash + "né", "é\né"),                                               // multibyte runs
            ("x" + u("0041") + "y", "xAy"),
            (u("00e9") + "t" + u("00e9"), "été"),
            (u("0000"), "\u{0}"),
            ("a" + backslash + "/b", "a/b"),
            ("a" + backslash + backslash + "b", "a\\b"),
            ("a" + backslash + "\"b", "a\"b"),
            (backslash + "n" + backslash + "t", "\n\t"),                                     // consecutive escapes
            ("a" + u("d83d") + u("de00") + "b", "a😀b"),                                      // a surrogate pair
            ("a" + backslash + "n" + backslash + "\"" + u("00e9") + u("d83d") + u("de00") + "b", "a\n\"é😀b"),
            (longText + backslash + "n" + longText, longText + "\n" + longText),             // long runs around an escape
            (allEscapes, allEscapesText),                                                    // a long string of nothing but escapes
        ]
        for (body, text) in cases {
            #expect(try received(quoted(body)).text == text)
        }
    }

    /// No piece splits a Unicode scalar. The string is made of escapes and raw text of every scalar width in a fixed,
    /// irregular order, so wherever the deserializer divides it, the boundaries fall among scalars of every width.
    @Test func noPieceSplitsAScalar() throws {
        let parts: [(json: String, text: String)] = [
            (backslash + "n", "\n"), (u("00e9"), "é"), (u("4e2d"), "中"), (u("d83d") + u("de00"), "😀"),
            ("ü", "ü"), ("日本", "日本"), ("😀", "😀"),
        ]
        var body = ""
        var text = ""
        var state: UInt32 = 12345                    // a fixed pseudo-random sequence
        for _ in 0..<2000 {
            state = state &* 1664525 &+ 1013904223
            let part = parts[Int(state >> 16) % parts.count]
            body += part.json
            text += part.text
        }
        let result = try received(quoted(body))
        #expect(result.text == text)
        for piece in result.pieces {
            #expect(String(validating: piece, as: UTF8.self) != nil)
        }
    }

    /// A visitor that implements only the required method receives the whole string, as the default implementations of
    /// the other methods gather it.
    @Test func aVisitorImplementingOnlyTheRequiredMethodGetsTheWholeString() throws {
        let long = String(repeating: "a", count: 5_000)
        let cases: [(body: String, text: String)] = [
            ("abc", "abc"),
            ("a" + backslash + "nb", "a\nb"),
            (u("00e9"), "é"),
            ("a" + u("d83d") + u("de00"), "a😀"),
            (long + backslash + "n", long + "\n"),
            (backslash + "n" + long, "\n" + long),
            (long + backslash + "t" + u("00e9") + long, long + "\té" + long),
        ]
        for (body, text) in cases {
            #expect(try run(RequiredMethodVisitor.self, quoted(body)) == text)
        }
    }

    /// A visitor can stop reading a string early. The deserializer then still skips the rest of the string, so the next
    /// value is read from the right place.
    @Test func stoppingEarlyLeavesTheNextValueIntact() throws {
        let strings = [
            "a" + backslash + "nb", "c" + backslash + "nd" + backslash + "ne", "plain", backslash + "tz", "", u("00e9") + "x",
        ]
        let json = "[" + strings.map(quoted).joined(separator: ", ") + "]"
        let values = try JSONDeserializer().deserialize([Probe<FirstScalarVisitor>].self, from: bytes(json).span.bytes).map(\.value)
        #expect(values == ["a", "c", "p", "\t", "", "é"])
        #expect(try run(FirstScalarVisitor.self, quoted("a" + backslash + "nb" + backslash + "nc")) == "a")   // at the top level
    }

    /// A malformed string is reported as corrupted data, however the visitor reads it.
    @Test func malformedStringsThrow() {
        let malformed: [String] = [
            "\"a" + backslash + "qb\"",                          // unknown escape
            "\"abc" + backslash,                                 // ends in the middle of an escape
            "\"abc" + backslash + "\"",                          // the escaped quote leaves the string unterminated
            "\"" + u("d83d") + "\"",                             // lone high surrogate
            "\"" + u("d83d") + u("0041") + "\"",                 // high surrogate followed by a non-surrogate
            "\"" + u("de00") + "\"",                             // lone low surrogate
            "\"" + u("zz00") + "\"",                             // not hex digits
            "\"a" + backslash + "nb\nc\"",                       // raw newline in the string
            "\"a" + backslash + "nb",                            // unterminated after an escape
        ]
        for json in malformed {
            expectCorruptedData(RecordingVisitor.self, json)
            expectCorruptedData(RequiredMethodVisitor.self, json)
            expectCorruptedData(FirstScalarVisitor.self, json)       // even when it never reads the bad part
        }
    }

    func expectCorruptedData<V: ProbeVisitor>(_ visitor: V.Type, _ json: String, sourceLocation: SourceLocation = #_sourceLocation) where V.DeserializedValue: Copyable & Escapable {
        #expect(sourceLocation: sourceLocation) {
            try run(V.self, json)
        } throws: { error in
            guard let error = error as? DeserializationError, case .dataCorrupted = error.kind else { return false }
            return true
        }
    }
}
