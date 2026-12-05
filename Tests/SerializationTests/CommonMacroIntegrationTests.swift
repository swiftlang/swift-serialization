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

@CommonSerializable
struct CommonSimplePost {
    let title: String
    let body: String
}

@CommonSerializable
struct CommonBlogPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let tags: [String]
    let rating: Double?
}

@CommonSerializable
struct CommonEmptySerializable {}

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripPerson {
    let name: String
    let age: Int
}

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let rating: Double?
}

@CommonDeserializable
struct CommonDeserializableOnly {
    let name: String
    let value: Int
}

@CommonDeserializable
struct CommonDeserializableOnlyWithRequiredCustomKey {
    @SerializedName("date_published") let publishDate: String
}

@CommonDeserializable
struct CommonEmptyDeserializable {}

@CommonSerializable
@CommonDeserializable
struct CommonBidirectionalPerson {
    let name: String
    let age: Int
}

@CommonSerializable
@CommonDeserializable
struct CommonBidirectionalPost {
    let title: String
    @SerializedName("date_published") let publishDate: String
    let rating: Double?
}

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripStructWithDefaultedProperty {
    @DeserializationDefault("hello")
    let bar: String
}

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripStructWithVarDefaultProperty {
    let name: String
    var locale: String = "en"
}

// Public types exercise access-level propagation in the generated extensions.

@CommonSerializable
public struct PublicCommonSerializablePerson {
    public var name: String

    public init(name: String) {
        self.name = name
    }
}

@CommonDeserializable
public struct PublicCommonDeserializablePerson {
    public var name: String
}

@CommonSerializable
@CommonDeserializable
public struct PublicCommonRoundTripPerson {
    public var name: String

    public init(name: String) {
        self.name = name
    }
}


@CommonSerializable
@CommonDeserializable
struct CommonRoundTripStructWithAliasedProperty {
    @DeserializationAlias("baz", "qux")
    let bar: String
}


@Suite("@CommonSerializable Macro Integration")
struct CommonSerializableMacroIntegrationTests {

    @Test func simpleStruct() throws {
        let post = CommonSimplePost(title: "Hello", body: "World")
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","body":"World"}"#)
    }

    @Test func customSerializedName() throws {
        let post = CommonBlogPost(title: "Test", publishDate: "2026-01-01", tags: ["swift"], rating: 4.5)
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Test","date_published":"2026-01-01","tags":["swift"],"rating":4.5}"#)
    }

    @Test func optionalNilValue() throws {
        let post = CommonBlogPost(title: "Test", publishDate: "2026-01-01", tags: [], rating: nil)
        let data = try JSONSerializer().serialize(post)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Test","date_published":"2026-01-01","tags":[],"rating":null}"#)
    }

    @Test func emptyStruct() throws {
        let empty = CommonEmptySerializable()
        let data = try JSONSerializer().serialize(empty)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == "{}")
    }
}

// MARK: - @SerializeBy with @CommonSerializable @CommonDeserializable Integration Tests

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripByISO8601Type: Equatable {
    @SerializeBy(.dateFormat(.iso8601))
    let createdAt: Date
    
    @SerializeBy(.format(.iso8601, type: Date.self))
    let modifiedAt: Date
}

@CommonSerializable
@CommonDeserializable
struct CommonRoundTripByBase64Type: Equatable {
    @SerializeBy(.base64)
    let payload: Data
}

@Suite("@SerializeBy with @CommonSerializable @CommonDeserializable Integration")
struct CommonRoundTripByIntegrationTests {

    @Test func iso8601RoundTrip() throws {
        let date = try Date.ISO8601FormatStyle().parse("2026-01-15T10:30:00Z")
        let date2 = try Date.ISO8601FormatStyle().parse("2026-01-15T10:42:00Z")
        let original = CommonRoundTripByISO8601Type(createdAt: date, modifiedAt: date2)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"createdAt":"2026-01-15T10:30:00Z","modifiedAt":"2026-01-15T10:42:00Z"}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripByISO8601Type.self, from: data)
        #expect(deserialized == original)
    }

    @Test func base64RoundTrip() throws {
        let bytes = Data([0xDE, 0xAD, 0xBE, 0xEF])
        let original = CommonRoundTripByBase64Type(payload: bytes)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"payload":"3q2+7w=="}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripByBase64Type.self, from: data)
        #expect(deserialized.payload == bytes)
    }
}

@Suite("@CommonDeserializable Macro Integration")
struct CommonDeserializableMacroIntegrationTests {

    @Test func roundTripBasic() throws {
        let original = CommonRoundTripPerson(name: "Alice", age: 30)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"name":"Alice","age":30}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripPerson.self, from: data)
        #expect(deserialized.name == "Alice")
        #expect(deserialized.age == 30)
    }

    @Test func roundTripCustomSerializedName() throws {
        let original = CommonRoundTripPost(title: "Hello", publishDate: "2026-01-01", rating: 4.5)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","date_published":"2026-01-01","rating":4.5}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripPost.self, from: data)
        #expect(deserialized.title == "Hello")
        #expect(deserialized.publishDate == "2026-01-01")
        #expect(deserialized.rating == 4.5)
    }

    @Test func roundTripOptionalNil() throws {
        let original = CommonRoundTripPost(title: "Test", publishDate: "2026-03-05", rating: nil)
        let data = try JSONSerializer().serialize(original)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripPost.self, from: data)
        #expect(deserialized.title == "Test")
        #expect(deserialized.rating == nil)
    }

    @Test func deserializeOnly() throws {
        let json = Data(#"{"name":"Bob","value":42}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(CommonDeserializableOnly.self, from: json)
        #expect(deserialized.name == "Bob")
        #expect(deserialized.value == 42)
    }

    @Test func missingRequiredFieldErrorIncludesCustomKeyName() {
        let json = Data("{}".utf8)

        let error = #expect(throws: DeserializationError.self) {
            try JSONDeserializer().deserialize(CommonDeserializableOnlyWithRequiredCustomKey.self, from: json)
        }
        guard case .dataCorrupted = error?.kind else {
            Issue.record("Unexpected DeserializationError type: \(error)")
            return
        }
        #expect(error.debugDescription.contains("Missing required field 'date_published'"))
    }

    @Test func emptyDeserializable() throws {
        let json = Data("{}".utf8)
        let deserialized = try JSONDeserializer().deserialize(CommonEmptyDeserializable.self, from: json)
        _ = deserialized
    }
}

@CommonSerializable
@CommonDeserializable
enum CommonSimpleStatus: Equatable {
    case active
    case inactive
}

@CommonSerializable
@CommonDeserializable
enum CommonTaskStatus: Equatable {
    @SerializedName("in_progress") case inProgress
    case done
}

@CommonSerializable
@CommonDeserializable
enum CommonFlexibleStatus: Equatable {
    @DeserializationAlias("in-progress") @SerializedName("in_progress") case inProgress
    case done
}

@CommonSerializable
@CommonDeserializable
enum CommonShape: Equatable {
    case circle(radius: Double)
    case point
}

@CommonSerializable
@CommonDeserializable
enum CommonWrapper: Equatable {
    case single(Int)
    case pair(String, Int)
}

@Suite("@CommonSerializable @CommonDeserializable Macro Integration")
struct CommonRoundTripMacroIntegrationTests {

    @Test func roundTrip() throws {
        let original = CommonBidirectionalPerson(name: "Alice", age: 30)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"name":"Alice","age":30}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonBidirectionalPerson.self, from: data)
        #expect(deserialized.name == "Alice")
        #expect(deserialized.age == 30)
    }

    @Test func roundTripWithCustomKey() throws {
        let original = CommonBidirectionalPost(title: "Hello", publishDate: "2026-01-01", rating: 4.5)
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"title":"Hello","date_published":"2026-01-01","rating":4.5}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonBidirectionalPost.self, from: data)
        #expect(deserialized.title == "Hello")
        #expect(deserialized.publishDate == "2026-01-01")
        #expect(deserialized.rating == 4.5)
    }

    @Test func roundTripOptionalNil() throws {
        let original = CommonBidirectionalPost(title: "Test", publishDate: "2026-03-10", rating: nil)
        let data = try JSONSerializer().serialize(original)
        let deserialized = try JSONDeserializer().deserialize(CommonBidirectionalPost.self, from: data)
        #expect(deserialized.title == "Test")
        #expect(deserialized.rating == nil)
    }

    @Test func enumWithoutAssociatedValues() throws {
        let original = CommonSimpleStatus.active
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"active":{}}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonSimpleStatus.self, from: data)
        #expect(deserialized == original)

        let inactive = CommonSimpleStatus.inactive
        let data2 = try JSONSerializer().serialize(inactive)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"inactive":{}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(CommonSimpleStatus.self, from: data2)
        #expect(deserialized2 == inactive)
    }

    @Test func enumWithSerializedName() throws {
        let original = CommonTaskStatus.inProgress
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"in_progress":{}}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonTaskStatus.self, from: data)
        #expect(deserialized == original)
    }

    @Test func enumWithDeserializableAlias() throws {
        let original = CommonFlexibleStatus.inProgress
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"in_progress":{}}"#)

        // Deserialize using the alias key
        let aliasJSON = Data(#"{"in-progress":{}}"#.utf8)
        let deserialized = try JSONDeserializer().deserialize(CommonFlexibleStatus.self, from: aliasJSON)
        #expect(deserialized == .inProgress)
    }

    @Test func enumWithLabeledAssociatedValues() throws {
        let circle = CommonShape.circle(radius: 3.14)
        let data = try JSONSerializer().serialize(circle)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"circle":{"radius":3.14}}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonShape.self, from: data)
        #expect(deserialized == circle)

        let point = CommonShape.point
        let data2 = try JSONSerializer().serialize(point)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"point":{}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(CommonShape.self, from: data2)
        #expect(deserialized2 == point)
    }

    @Test func enumWithUnlabeledAssociatedValues() throws {
        let single = CommonWrapper.single(42)
        let data = try JSONSerializer().serialize(single)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"single":{"_0":42}}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonWrapper.self, from: data)
        #expect(deserialized == single)

        let pair = CommonWrapper.pair("hello", 99)
        let data2 = try JSONSerializer().serialize(pair)
        let json2 = String(data: data2, encoding: .utf8)!
        #expect(json2 == #"{"pair":{"_0":"hello","_1":99}}"#)
        let deserialized2 = try JSONDeserializer().deserialize(CommonWrapper.self, from: data2)
        #expect(deserialized2 == pair)
    }
    
    @Test func varDefaultValueUsedWhenFieldMissing() throws {
        let json = #"{"name":"Yeo"}"#
        let data = Data(json.utf8)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripStructWithVarDefaultProperty.self, from: data)
        #expect(deserialized.name == "Yeo")
        #expect(deserialized.locale == "en")
    }

    @Test func varDefaultValueOverriddenByProvidedField() throws {
        let json = #"{"name":"Yeo","locale":"ko"}"#
        let data = Data(json.utf8)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripStructWithVarDefaultProperty.self, from: data)
        #expect(deserialized.name == "Yeo")
        #expect(deserialized.locale == "ko")
    }

    @Test func varDefaultValueRoundTrip() throws {
        let original = CommonRoundTripStructWithVarDefaultProperty(name: "Yeo")
        let data = try JSONSerializer().serialize(original)
        let json = String(data: data, encoding: .utf8)!
        #expect(json == #"{"name":"Yeo","locale":"en"}"#)
        let deserialized = try JSONDeserializer().deserialize(CommonRoundTripStructWithVarDefaultProperty.self, from: data)
        #expect(deserialized.name == "Yeo")
        #expect(deserialized.locale == "en")
    }
}
