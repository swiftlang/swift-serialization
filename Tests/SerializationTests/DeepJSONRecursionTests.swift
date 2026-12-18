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

#if canImport(Foundation)
import Foundation
import Dispatch

private final class SmallStackResult<Value: Sendable>: @unchecked Sendable {
    var result: Result<Value, any Error>?
}

/// Runs `body` on a thread with the 512 KB stack that a thread other than the main one gets by default on Apple
/// platforms, which is the stack that Swift concurrency tasks and Dispatch queues run on.
private func onSmallStack<Value: Sendable>(_ body: @escaping @Sendable () throws -> Value) throws -> Value {
    let box = SmallStackResult<Value>()
    let semaphore = DispatchSemaphore(value: 0)
    let thread = Thread {
        defer { semaphore.signal() }
        do {
            box.result = .success(try body())
        } catch {
            box.result = .failure(error)
        }
    }
    thread.stackSize = 512 * 1024
    thread.start()
    semaphore.wait()
    return try box.result!.get()
}
#endif

@CommonDeserializable
struct DeepJSONRecursionItem: Equatable {
    var value: Int
}

/// Regression tests for GitHub issue #50: values well inside the nesting limit of 512 must not overflow a 512 KB
/// thread stack, whether they are skipped or read.
struct DeepJSONRecursionTests {
    static func nestedArrays(_ depth: Int) -> String {
        String(repeating: "[", count: depth) + String(repeating: "]", count: depth)
    }

    static func nestedObjects(_ depth: Int) -> String {
        String(repeating: #"{"a":"#, count: depth) + "1" + String(repeating: "}", count: depth)
    }

    static func arrayNestingDepth(of primitive: JSONPrimitive) -> Int {
        var depth = 0
        var current = primitive
        while case .array(let elements) = current {
            depth += 1
            guard let first = elements.first else { break }
            current = first
        }
        return depth
    }

    static func objectNestingDepth(of primitive: JSONPrimitive) -> Int {
        var depth = 0
        var current = primitive
        while case .dictionary(let elements) = current {
            depth += 1
            guard let first = elements.first else { break }
            current = first.value
        }
        return depth
    }

    /// The structure path reported when `DeepJSONRecursionItem` skips a malformed unknown field.
    private static func skipErrorPath(_ json: String) -> [StructurePathKeyRepresentationTests.PathComponent]? {
        let bytes = Array(json.utf8)
        let error = #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes)
        }
        return error?.structurePath.map(StructurePathKeyRepresentationTests.pathComponents(of:))
    }

    /// The structure path reported when the same value is read into a `JSONPrimitive` instead of skipped.
    private static func primitiveErrorPath(_ json: String) -> [StructurePathKeyRepresentationTests.PathComponent]? {
        let bytes = Array(json.utf8)
        let error = #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize(JSONPrimitive.self, from: bytes.span.bytes)
        }
        return error?.structurePath.map(StructurePathKeyRepresentationTests.pathComponents(of:))
    }

    // MARK: - Issue reproducers

    /// The issue's reproducer: `Item` has no `other` field, so its 450 levels of arrays are skipped.
    @Test func skippingDeepUnknownValueOnSmallStack() throws {
#if canImport(Foundation)
        let json = #"{"other":"# + Self.nestedArrays(450) + #","value":1}"#
        let bytes = Array(json.utf8)
        let value = try onSmallStack {
            try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes).value
        }
        #expect(value == 1)
#endif
    }

    @Test func skippingDeepUnknownObjectOnSmallStack() throws {
#if canImport(Foundation)
        let json = #"{"other":"# + Self.nestedObjects(450) + #","value":1}"#
        let bytes = Array(json.utf8)
        let value = try onSmallStack {
            try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes).value
        }
        #expect(value == 1)
#endif
    }

    @Test func readingDeepJSONPrimitiveOnSmallStack() throws {
#if canImport(Foundation)
        let depth = 450
        let json = Self.nestedArrays(depth)
        let jsonBytes = Array(json.utf8)
        let parsedDepth = try onSmallStack {
            let primitive = try JSONDeserializer().deserialize(JSONPrimitive.self, from: jsonBytes.span.bytes)
            return Self.arrayNestingDepth(of: primitive)
        }
        #expect(parsedDepth == depth)

        let objectDepth = 450
        let objectJSON = Self.nestedObjects(objectDepth)
        let objectBytes = Array(objectJSON.utf8)
        let parsedObjectDepth = try onSmallStack {
            let primitive = try JSONDeserializer().deserialize(JSONPrimitive.self, from: objectBytes.span.bytes)
            return Self.objectNestingDepth(of: primitive)
        }
        #expect(parsedObjectDepth == objectDepth)
#endif
    }

    /// Reading an `Int` from an array reports the type it found. Building that description used to read the whole
    /// array into a `JSONPrimitive` recursively.
    @Test func typeMismatchDescriptionOnDeepArrayOnSmallStack() throws {
#if canImport(Foundation)
        let json = #"{"value":"# + Self.nestedArrays(450) + "}"
        let bytes = Array(json.utf8)
        let message = try onSmallStack {
            do throws(DeserializationError) {
                _ = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes)
                return "returned"
            } catch {
                return String(describing: error)
            }
        }
        #expect(message.contains("array"))
#endif
    }

    // MARK: - Nesting limit and depth accounting

    @Test func readingAtAndPastNestingLimitOnSmallStack() throws {
#if canImport(Foundation)
        let goodJSON = Self.nestedArrays(512)
        let goodBytes = Array(goodJSON.utf8)
        let goodDepth = try onSmallStack {
            let primitive = try JSONDeserializer().deserialize(JSONPrimitive.self, from: goodBytes.span.bytes)
            return Self.arrayNestingDepth(of: primitive)
        }
        #expect(goodDepth == 512)

        let badJSON = Self.nestedArrays(513)
        let badBytes = Array(badJSON.utf8)
        let badMessage = try onSmallStack {
            do throws(DeserializationError) {
                _ = try JSONDeserializer().deserialize(JSONPrimitive.self, from: badBytes.span.bytes)
                return "returned"
            } catch {
                return error.message ?? ""
            }
        }
        #expect(badMessage.contains("Too many nested containers"))
#endif
    }

    /// `Item`'s top-level object is one level, so it leaves room for 511 nested arrays. The second skipped field
    /// confirms that skipping restores the depth it used.
    @Test func skippingAtAndPastNestingLimitOnSmallStack() throws {
#if canImport(Foundation)
        let arrays = Self.nestedArrays(511)
        let goodJSON = #"{"a":"# + arrays + #","b":"# + arrays + #","value":1}"#
        let goodBytes = Array(goodJSON.utf8)
        let value = try onSmallStack {
            try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: goodBytes.span.bytes).value
        }
        #expect(value == 1)

        let badJSON = #"{"other":"# + Self.nestedArrays(512) + #","value":1}"#
        let badBytes = Array(badJSON.utf8)
        let message = try onSmallStack {
            do throws(DeserializationError) {
                _ = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: badBytes.span.bytes)
                return "returned"
            } catch {
                return error.message ?? ""
            }
        }
        #expect(message.contains("Too many nested containers"))
#endif
    }

    // MARK: - Validation

    @Test func skippedValuesAreStillValidated() {
        let invalid = [
            #"{"other":[1 2],"value":1}"#,
            #"{"other":{"a" 1},"value":1}"#,
            #"{"other":[1,2"#,
            #"{"other":{"a\q":1},"value":1}"#,
        ]
        for json in invalid {
            let bytes = Array(json.utf8)
            #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes)
            }
        }
    }

    /// An error in the separator after a skipped array element is reported at that element's path, as it was before
    /// skipping became iterative.
    @Test func skippedMalformedArrayReportsElementPath() {
        let json = #"{"other":[1 2],"value":1}"#
        let bytes = Array(json.utf8)
        let error = #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes)
        }
        let path = error?.structurePath.map(StructurePathKeyRepresentationTests.pathComponents(of:))
        #expect(path == [.string("other"), .index(0)])
    }

    // MARK: - Structure paths of skipped values

    /// The reviewer's example: an error inside a skipped value carries the full path through the nested arrays and
    /// the object member, matching the path reported when the same value is read into a `JSONPrimitive`.
    @Test func skippedValueReportsNestedStructurePath() {
        let json = #"{"ignored": [[[[[{"foo": !!! }]]]]], "value": 1}"#
        #expect(Self.skipErrorPath(json) == [
            .string("ignored"), .index(0), .index(0), .index(0), .index(0), .index(0), .string("foo"),
        ])
        #expect(Self.skipErrorPath(json) == Self.primitiveErrorPath(json))
    }

    @Test func skippedValueReportsNestedObjectPath() {
        let json = #"{"ignored": {"a": {"b": {"c": !!!}}}, "value": 1}"#
        #expect(Self.skipErrorPath(json) == [.string("ignored"), .string("a"), .string("b"), .string("c")])
        #expect(Self.skipErrorPath(json) == Self.primitiveErrorPath(json))
    }

    @Test func skippedValueReportsNestedArrayPath() {
        let json = #"{"ignored": [1, [2, !!!]], "value": 1}"#
        #expect(Self.skipErrorPath(json) == [.string("ignored"), .index(1), .index(1)])
        #expect(Self.skipErrorPath(json) == Self.primitiveErrorPath(json))
    }

    @Test func skippedValueReportsMixedContainerPath() {
        let json = #"{"ignored": [{"a": [{"b": 1 2}]}], "value": 1}"#
        #expect(Self.skipErrorPath(json) == [.string("ignored"), .index(0), .string("a"), .index(0), .string("b")])
        #expect(Self.skipErrorPath(json) == Self.primitiveErrorPath(json))
    }

    @Test func skippedValueReportsPathAtMalformedObjectKey() {
        // The key of the member that was just parsed is still part of the path when the next key is malformed.
        let afterMember = #"{"ignored": {"a": 1, !!!}, "value": 1}"#
        #expect(Self.skipErrorPath(afterMember) == [.string("ignored"), .string("a")])
        #expect(Self.skipErrorPath(afterMember) == Self.primitiveErrorPath(afterMember))

        let firstMember = #"{"ignored": {!!!}, "value": 1}"#
        #expect(Self.skipErrorPath(firstMember) == [.string("ignored")])
        #expect(Self.skipErrorPath(firstMember) == Self.primitiveErrorPath(firstMember))
    }

    @Test func skippedValueReportsUnescapedObjectKey() {
        let json = #"{"ignored": {"f\u006fo": !!!}, "value": 1}"#
        #expect(Self.skipErrorPath(json) == [.string("ignored"), .string("foo")])
        #expect(Self.skipErrorPath(json) == Self.primitiveErrorPath(json))
    }

    @Test func skippedValueTrailingCommasStillAccepted() throws {
        let json = #"{"other":[1,2,],"value":1}"#
        let bytes = Array(json.utf8)
        let item = try JSONDeserializer().deserialize(DeepJSONRecursionItem.self, from: bytes.span.bytes)
        #expect(item == DeepJSONRecursionItem(value: 1))
    }
}
