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
#if canImport(FoundationEssentials)
import FoundationEssentials
#elseif FOUNDATION_FRAMEWORK
import Foundation
#endif
import Serialization
import SerializationJSON

@Suite("CommonSerializer.serializeBytes(capacity:initializingWith:)")
struct CommonSerializerBytesTests {
    struct GeneratedBytes: CommonSerializable {
        let bytes: [UInt8]
        let capacity: Int

        func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeBytes(capacity: capacity) { output throws(SerializationError) in
                for byte in bytes {
                    output.append(byte)
                }
            }
        }
    }

    struct SpanBytes: CommonSerializable {
        let bytes: [UInt8]

        func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
            try serializer.serializeBytes(bytes.span.bytes)
        }
    }

    func serializedString(_ value: some CommonSerializable) throws -> String {
        String(decoding: try JSONSerializer().serialize(value), as: UTF8.self)
    }

    @Test(arguments: [
        [],
        [0],
        [1, 2, 3],
        [255, 0, 128, 7],
        Array(0...255).map { UInt8($0) },
    ] as [[UInt8]])
    func exactCapacityMatchesRawSpanSerialization(bytes: [UInt8]) throws {
        let generated = try serializedString(GeneratedBytes(bytes: bytes, capacity: bytes.count))
        let reference = try serializedString(SpanBytes(bytes: bytes))
        #expect(generated == reference)
    }

    @Test func overestimatedCapacitySerializesOnlyAppendedBytes() throws {
        let bytes: [UInt8] = [10, 20, 30]
        for capacity in [bytes.count, bytes.count + 1, 64, 4096] {
            let generated = try serializedString(GeneratedBytes(bytes: bytes, capacity: capacity))
            #expect(generated == "[10,20,30]", "capacity: \(capacity)")
        }
    }

    @Test func zeroCapacitySerializesEmptyBytes() throws {
        let generated = try serializedString(GeneratedBytes(bytes: [], capacity: 0))
        let reference = try serializedString(SpanBytes(bytes: []))
        #expect(generated == reference)
    }
}
