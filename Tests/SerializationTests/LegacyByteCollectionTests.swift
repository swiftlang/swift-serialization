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

import Serialization
import SerializationJSON
import Testing

@Suite("Legacy Decodable byte collections")
struct LegacyByteCollectionTests {
    struct ByteStringDeserializer: CommonDeserializer {
        typealias StructDeserializer = JSONPrimitiveDeserializer.StructDeserializer
        typealias DictionaryDeserializer = StructDeserializer
        typealias ArrayDeserializer = JSONPrimitiveDeserializer.ArrayDeserializer
        typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer

        let bytes: [UInt8]
        var structurePath: StructurePath { .init([]) }
        var supportsDeserializeAny: Bool { true }

        @_lifetime(immortal)
        consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V)
            throws(DeserializationError) -> V.DeserializedValue
        {
            try visitor.visitBytes(bytes.span.bytes)
        }
    }

    struct Bytes: Decodable {
        let value: [UInt8]
        init(from decoder: any Decoder) throws {
            value = try [UInt8](from: decoder)
        }
    }

    static let byteStrings: [[UInt8]] = [[], [0], [1, 2], [0, 127, 128, 255], (0...255).map { UInt8($0) }]

    @Test(arguments: byteStrings)
    func decodesNativeByteStrings(bytes: [UInt8]) throws {
        let value = try ByteStringDeserializer(bytes: bytes).deserialize(Bytes.self)
        #expect(value.value == bytes)
    }

    @Test
    func decodesOrdinaryArrays() throws {
        let input = Array("[1,2,255]".utf8)
        let primitive = try JSONDeserializer().deserialize(JSONPrimitive.self, from: input.span.bytes)
        let result = try JSONPrimitiveDeserializer(value: primitive).deserialize(Bytes.self)
        #expect(result.value == [1, 2, 255])
    }
}
