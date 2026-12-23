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

@Suite("Range deserialization")
struct RangeDeserializationTests {
    @Test func readsBothBounds() throws {
        let range = try JSONDeserializer().deserialize(Range<Int>.self, from: Data("[1,5]".utf8))
        #expect(range == 1..<5)
        let upTo = try JSONDeserializer().deserialize(PartialRangeUpTo<Int>.self, from: Data("[5]".utf8))
        #expect(upTo.upperBound == 5)
    }

    // The bounds come from the input, so an array that is too short is bad input, not a programmer error.
    @Test(arguments: ["[]", "[1]"])
    func rangeMissingABoundThrows(json: String) {
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(Range<Int>.self, from: Data(json.utf8))
        }
    }

    @Test func partialRangeMissingItsBoundThrows() {
        #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(PartialRangeUpTo<Int>.self, from: Data("[]".utf8))
        }
    }
}
