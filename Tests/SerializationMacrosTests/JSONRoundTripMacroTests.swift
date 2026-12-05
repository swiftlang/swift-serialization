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

import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import SwiftSyntaxMacrosGenericTestSupport
import Testing
import SerializationMacros

@Suite("@JSONSerializable @JSONDeserializable Macro")
struct JSONRoundTripMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct Person {
                let name: String
                let age: Int
            }
            """,
            expandedSource: """
            struct Person {
                let name: String
                let age: Int
            }
            
            extension Person {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }

            extension Person: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Person {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var age: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .age:
                                age = try valueDeserializer.deserialize(Int.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        guard let age else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'age'")
                        }
                        return Person(name: name, age: age)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct Item {
                let name: String
                let rating: Double?
            }
            """,
            expandedSource: """
            struct Item {
                let name: String
                let rating: Double?
            }
            
            extension Item {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case rating
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .rating:
                            "rating"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "rating":
                            .rating
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Item: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.rating, value: self.rating)
                    }
                }
            }

            extension Item: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Item {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var rating: Double?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .rating:
                                rating = try valueDeserializer.deserialize(Double?.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        return Item(name: name, rating: rating)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct Post {
                @SerializedName("date_published") let publishDate: String
                let title: String
            }
            """,
            expandedSource: """
            struct Post {
                let publishDate: String
                let title: String
            }
            
            extension Post {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case publishDate
                    case title
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .publishDate:
                            "date_published"
                        case .title:
                            "title"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "date_published":
                            .publishDate
                        case "title":
                            .title
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Post: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.publishDate, value: self.publishDate)
                        try structSerializer.serialize(field: JSONFields.title, value: self.title)
                    }
                }
            }

            extension Post: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Post {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var publishDate: String?
                        var title: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .publishDate:
                                publishDate = try valueDeserializer.deserialize(String.self)
                            case .title:
                                title = try valueDeserializer.deserialize(String.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let publishDate else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'date_published'")
                        }
                        guard let title else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'title'")
                        }
                        return Post(publishDate: publishDate, title: title)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
            }

            extension Empty: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 0) { _ throws(SerializationError) in
                    }
                }
            }

            extension Empty: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Empty {
                    try deserializer.deserializeStruct { _ throws(DeserializationError) in
                        Empty()
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func defaultValue() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct Config {
                let name: String
                @DeserializationDefault("en") let locale: String
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                let locale: String
            }
            
            extension Config {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case locale
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .locale:
                            "locale"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "locale":
                            .locale
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.locale, value: self.locale)
                    }
                }
            }

            extension Config: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Config {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var locale: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .locale:
                                locale = try valueDeserializer.deserialize(String.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        return Config(name: name, locale: locale ?? "en")
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func aliasFullRoundtrip() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct User {
                @DeserializationAlias("user_name") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case userName
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "userName"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "userName":
                            .userName
                        case "user_name":
                            .userName
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.userName, value: self.userName)
                    }
                }
            }

            extension User: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> User {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var userName: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .userName:
                                userName = try valueDeserializer.deserialize(String.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let userName else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'userName'")
                        }
                        return User(userName: userName)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func aliasCombinedWithSerializedName() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            struct User {
                @SerializedName("user_name") @DeserializationAlias("username") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case userName
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "user_name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "user_name":
                            .userName
                        case "username":
                            .userName
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.userName, value: self.userName)
                    }
                }
            }

            extension User: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> User {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var userName: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .userName:
                                userName = try valueDeserializer.deserialize(String.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let userName else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'user_name'")
                        }
                        return User(userName: userName)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            public struct Person {
                public let name: String
                public let age: Int
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
                public let age: Int
            }

            extension Person {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .age:
                            "age"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: JSONSerializable {
                public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                        try structSerializer.serialize(field: JSONFields.age, value: self.age)
                    }
                }
            }

            extension Person: JSONDeserializable {
                public static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Person {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var age: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .age:
                                age = try valueDeserializer.deserialize(Int.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        guard let age else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'age'")
                        }
                        return Person(name: name, age: age)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func packageStructEmitsPackageMembers() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            package struct Person {
                package let name: String
            }
            """,
            expandedSource: """
            package struct Person {
                package let name: String
            }

            extension Person {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case name
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "name":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Person: JSONSerializable {
                package func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    }
                }
            }

            extension Person: JSONDeserializable {
                package static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Person {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        return Person(name: name)
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            class NotAStruct {
                let name: String = ""
            }
            """,
            expandedSource: """
            class NotAStruct {
                let name: String = ""
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@JSONSerializable can only be applied to structs or enums", line: 1, column: 1),
                DiagnosticSpec(message: "@JSONDeserializable can only be applied to structs or enums", line: 2, column: 1),
            ],
            macros: roundTripTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            enum Direction {
                case north
                case south
            }
            """,
            expandedSource: """
            enum Direction {
                case north
                case south
            }

            extension Direction {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case north
                    case south

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .north:
                            "north"
                        case .south:
                            "south"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "north":
                            .north
                        case "south":
                            .south
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }
                }
            }

            extension Direction: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    switch self {
                    case .north:
                        try serializer.serializeEnumCase(JSONFields.north)
                    case .south:
                        try serializer.serializeEnumCase(JSONFields.south)
                    }
                }
            }

            extension Direction: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Direction {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .north:
                            .north
                        case .south:
                            .south
                        }
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            enum Shape {
                case circle(radius: Double)
                case point
            }
            """,
            expandedSource: """
            enum Shape {
                case circle(radius: Double)
                case point
            }

            extension Shape {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case circle
                    case point

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .circle:
                            "circle"
                        case .point:
                            "point"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "circle":
                            .circle
                        case "point":
                            .point
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum CircleFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> CircleFields {
                            switch UTF8SpanComparator(key) {
                            case "radius":
                                .radius
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Shape {
                            var radius: Double?
                            var _field: CircleFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(CircleFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case .radius:
                                    radius = try valueDeserializer.deserialize(Double.self)
                                }
                            }
                            guard let radius else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .circle(radius: radius)
                        }
                    }
                }
            }

            extension Shape: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    switch self {
                    case .circle(let radius):
                        try serializer.serializeEnumCase(JSONFields.circle, associatedValueCount: 1) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(field: JSONFields.CircleFields.radius, value: radius)
                        }
                    case .point:
                        try serializer.serializeEnumCase(JSONFields.point)
                    }
                }
            }

            extension Shape: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Shape {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .circle:
                            try JSONFields.CircleFields.deserialize(from: &valuesDeserializer)
                        case .point:
                            .point
                        }
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func publicEnumEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            public enum Shape {
                case circle(radius: Double)
                case point
            }
            """,
            expandedSource: """
            public enum Shape {
                case circle(radius: Double)
                case point
            }

            extension Shape {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case circle
                    case point

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .circle:
                            "circle"
                        case .point:
                            "point"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "circle":
                            .circle
                        case "point":
                            .point
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum CircleFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                        case radius

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .radius:
                                "radius"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> CircleFields {
                            switch UTF8SpanComparator(key) {
                            case "radius":
                                .radius
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Shape {
                            var radius: Double?
                            var _field: CircleFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(CircleFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case .radius:
                                    radius = try valueDeserializer.deserialize(Double.self)
                                }
                            }
                            guard let radius else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .circle(radius: radius)
                        }
                    }
                }
            }

            extension Shape: JSONSerializable {
                public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    switch self {
                    case .circle(let radius):
                        try serializer.serializeEnumCase(JSONFields.circle, associatedValueCount: 1) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(field: JSONFields.CircleFields.radius, value: radius)
                        }
                    case .point:
                        try serializer.serializeEnumCase(JSONFields.point)
                    }
                }
            }

            extension Shape: JSONDeserializable {
                public static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Shape {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .circle:
                            try JSONFields.CircleFields.deserialize(from: &valuesDeserializer)
                        case .point:
                            .point
                        }
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            enum Status {
                @SerializedName("in_progress") case inProgress
                case done
            }
            """,
            expandedSource: """
            enum Status {
                case inProgress
                case done
            }

            extension Status {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case inProgress
                    case done

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .inProgress:
                            "in_progress"
                        case .done:
                            "done"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "in_progress":
                            .inProgress
                        case "done":
                            .done
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }
                }
            }

            extension Status: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    switch self {
                    case .inProgress:
                        try serializer.serializeEnumCase(JSONFields.inProgress)
                    case .done:
                        try serializer.serializeEnumCase(JSONFields.done)
                    }
                }
            }

            extension Status: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Status {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .inProgress:
                            .inProgress
                        case .done:
                            .done
                        }
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }

    @Test func enumWithDeserializableAlias() {
        AssertMacroExpansion(
            """
            @JSONSerializable
            @JSONDeserializable
            enum Status {
                @DeserializationAlias("in-progress") @SerializedName("in_progress") case inProgress
                case done
            }
            """,
            expandedSource: """
            enum Status {
                case inProgress
                case done
            }

            extension Status {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case inProgress
                    case done

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .inProgress:
                            "in_progress"
                        case .done:
                            "done"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "in_progress":
                            .inProgress
                        case "in-progress":
                            .inProgress
                        case "done":
                            .done
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }
                }
            }

            extension Status: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    switch self {
                    case .inProgress:
                        try serializer.serializeEnumCase(JSONFields.inProgress)
                    case .done:
                        try serializer.serializeEnumCase(JSONFields.done)
                    }
                }
            }

            extension Status: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Status {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .inProgress:
                            .inProgress
                        case .done:
                            .done
                        }
                    }
                }
            }
            """,
            macros: roundTripTestMacros
        )
    }


    // MARK: - SerializeBy tests

    @Test func roundTripBy() {
        AssertMacroExpansion(
        """
        @JSONSerializable
        @JSONDeserializable
        struct MyType {
            @SerializeBy(.dateFormat(.iso8601))
            let foo: Date
        }
        """,
        expandedSource:
        """
        struct MyType {
            let foo: Date
        }

        extension MyType {
            enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                case foo
                case unknown

                @_transparent
                var staticString: StaticString {
                    switch self {
                    case .foo:
                        "foo"
                    case .unknown:
                        fatalError()
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                    switch UTF8SpanComparator(key) {
                    case "foo":
                        .foo
                    default:
                        .unknown
                    }
                }
            }
        }

        extension MyType: JSONSerializable {
            func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(field: JSONFields.foo) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.foo, using: .dateFormat(.iso8601))
                    }
                }
            }
        }

        extension MyType: JSONDeserializable {
            static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> MyType {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var foo: Date?
                    var _serializationField: JSONFields?
                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch _serializationField! {
                        case .foo:
                            foo = try valueDeserializer.deserialize(using: .dateFormat(.iso8601))
                        case .unknown:
                            break
                        }
                    }
                    guard let foo else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'foo'")
                    }
                    return MyType(foo: foo)
                }
            }
        }
        """,
        macros: roundTripTestMacros)
    }

    @Test func roundTripByISO8601WithOptions() {
        AssertMacroExpansion(
        """
        @JSONSerializable
        @JSONDeserializable
        struct MyType {
            @SerializeBy(.dateFormat(.iso8601(.init(includingFractionalSeconds: true))))
            let timestamp: Date
        }
        """,
        expandedSource:
        """
        struct MyType {
            let timestamp: Date
        }

        extension MyType {
            enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                case timestamp
                case unknown

                @_transparent
                var staticString: StaticString {
                    switch self {
                    case .timestamp:
                        "timestamp"
                    case .unknown:
                        fatalError()
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                    switch UTF8SpanComparator(key) {
                    case "timestamp":
                        .timestamp
                    default:
                        .unknown
                    }
                }
            }
        }

        extension MyType: JSONSerializable {
            func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(field: JSONFields.timestamp) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.timestamp, using: .dateFormat(.iso8601(.init(includingFractionalSeconds: true))))
                    }
                }
            }
        }

        extension MyType: JSONDeserializable {
            static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> MyType {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var timestamp: Date?
                    var _serializationField: JSONFields?
                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch _serializationField! {
                        case .timestamp:
                            timestamp = try valueDeserializer.deserialize(using: .dateFormat(.iso8601(.init(includingFractionalSeconds: true))))
                        case .unknown:
                            break
                        }
                    }
                    guard let timestamp else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'timestamp'")
                    }
                    return MyType(timestamp: timestamp)
                }
            }
        }
        """,
        macros: roundTripTestMacros)
    }

    @Test func roundTripByBase64() {
        AssertMacroExpansion(
        """
        @JSONSerializable
        @JSONDeserializable
        struct MyType {
            @SerializeBy(.base64)
            let payload: Data
        }
        """,
        expandedSource:
        """
        struct MyType {
            let payload: Data
        }

        extension MyType {
            enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                case payload
                case unknown

                @_transparent
                var staticString: StaticString {
                    switch self {
                    case .payload:
                        "payload"
                    case .unknown:
                        fatalError()
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                    switch UTF8SpanComparator(key) {
                    case "payload":
                        .payload
                    default:
                        .unknown
                    }
                }
            }
        }

        extension MyType: JSONSerializable {
            func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(field: JSONFields.payload) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.payload, using: .base64)
                    }
                }
            }
        }

        extension MyType: JSONDeserializable {
            static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> MyType {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var payload: Data?
                    var _serializationField: JSONFields?
                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch _serializationField! {
                        case .payload:
                            payload = try valueDeserializer.deserialize(using: .base64)
                        case .unknown:
                            break
                        }
                    }
                    guard let payload else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'payload'")
                    }
                    return MyType(payload: payload)
                }
            }
        }
        """,
        macros: roundTripTestMacros)
    }

    @Test func roundTripByMultipleFields() {
        AssertMacroExpansion(
        """
        @JSONSerializable
        @JSONDeserializable
        struct MyType {
            @SerializeBy(.dateFormat(.iso8601))
            let createdAt: Date
            let name: String
            @SerializeBy(.base64)
            let data: Data
        }
        """,
        expandedSource:
        """
        struct MyType {
            let createdAt: Date
            let name: String
            let data: Data
        }

        extension MyType {
            enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                case createdAt
                case name
                case data
                case unknown

                @_transparent
                var staticString: StaticString {
                    switch self {
                    case .createdAt:
                        "createdAt"
                    case .name:
                        "name"
                    case .data:
                        "data"
                    case .unknown:
                        fatalError()
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                    switch UTF8SpanComparator(key) {
                    case "createdAt":
                        .createdAt
                    case "name":
                        .name
                    case "data":
                        .data
                    default:
                        .unknown
                    }
                }
            }
        }

        extension MyType: JSONSerializable {
            func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                try serializer.serializeStructFields(count: 3) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(field: JSONFields.createdAt) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.createdAt, using: .dateFormat(.iso8601))
                    }
                    try structSerializer.serialize(field: JSONFields.name, value: self.name)
                    try structSerializer.serialize(field: JSONFields.data) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.data, using: .base64)
                    }
                }
            }
        }

        extension MyType: JSONDeserializable {
            static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> MyType {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var createdAt: Date?
                    var name: String?
                    var data: Data?
                    var _serializationField: JSONFields?
                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch _serializationField! {
                        case .createdAt:
                            createdAt = try valueDeserializer.deserialize(using: .dateFormat(.iso8601))
                        case .name:
                            name = try valueDeserializer.deserialize(String.self)
                        case .data:
                            data = try valueDeserializer.deserialize(using: .base64)
                        case .unknown:
                            break
                        }
                    }
                    guard let createdAt else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'createdAt'")
                    }
                    guard let name else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                    }
                    guard let data else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'data'")
                    }
                    return MyType(createdAt: createdAt, name: name, data: data)
                }
            }
        }
        """,
        macros: roundTripTestMacros)
    }
    
    @Test func roundTripByComplex() {
        AssertMacroExpansion("""
            @JSONSerializable
            @JSONDeserializable
            struct RoundTripByDictionaryWithLosslessKeyAndArrayValue {
                @SerializeBy([.pass : [.dateFormat(.iso8601)]])
                let schedule: [UInt8: [Date]]
            }
            """,
            expandedSource: """
            struct RoundTripByDictionaryWithLosslessKeyAndArrayValue {
                let schedule: [UInt8: [Date]]
            }

            extension RoundTripByDictionaryWithLosslessKeyAndArrayValue {
                enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                    case schedule
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .schedule:
                            "schedule"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "schedule":
                            .schedule
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension RoundTripByDictionaryWithLosslessKeyAndArrayValue: JSONSerializable {
                func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: JSONFields.schedule) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.schedule, using: .dictionary(key: .passthrough(), value: .array(.dateFormat(.iso8601))))
                        }
                    }
                }
            }

            extension RoundTripByDictionaryWithLosslessKeyAndArrayValue: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> RoundTripByDictionaryWithLosslessKeyAndArrayValue {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var schedule: [UInt8: [Date]]?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .schedule:
                                schedule = try valueDeserializer.deserialize(using: .dictionary(key: .passthrough(), value: .array(.dateFormat(.iso8601))))
                            case .unknown:
                                break
                            }
                        }
                        guard let schedule else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'schedule'")
                        }
                        return RoundTripByDictionaryWithLosslessKeyAndArrayValue(schedule: schedule)
                    }
                }
            }
            """,
            macros: roundTripTestMacros)
    }

    // MARK: - SerializeBy diagnostic tests

    @Test func roundTripByInvalidCollectionLiterals() {
        AssertMacroExpansion(
        """
        @JSONSerializable
        @JSONDeserializable
        struct BadStrategies {
            @SerializeBy([.losslessStringConversion, .pass])
            let tooManyArray: [Int]
            @SerializeBy([])
            let emptyArray: [Int]
            @SerializeBy([:])
            let emptyDict: [Int:String]
            @SerializeBy([.losslessStringConversion : .pass, .pass : .losslessStringConversion])
            let tooManyDict: [Int:String]
        }
        """,
        expandedSource:
        """
        struct BadStrategies {
            let tooManyArray: [Int]
            let emptyArray: [Int]
            let emptyDict: [Int:String]
            let tooManyDict: [Int:String]
        }

        extension BadStrategies {
            enum JSONFields: JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
                case tooManyArray
                case emptyArray
                case emptyDict
                case tooManyDict
                case unknown

                @_transparent
                var staticString: StaticString {
                    switch self {
                    case .tooManyArray:
                        "tooManyArray"
                    case .emptyArray:
                        "emptyArray"
                    case .emptyDict:
                        "emptyDict"
                    case .tooManyDict:
                        "tooManyDict"
                    case .unknown:
                        fatalError()
                    }
                }

                static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                    switch UTF8SpanComparator(key) {
                    case "tooManyArray":
                        .tooManyArray
                    case "emptyArray":
                        .emptyArray
                    case "emptyDict":
                        .emptyDict
                    case "tooManyDict":
                        .tooManyDict
                    default:
                        .unknown
                    }
                }
            }
        }

        extension BadStrategies: JSONSerializable {
            func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
                try serializer.serializeStructFields(count: 4) { structSerializer throws(SerializationError) in
                    try structSerializer.serialize(field: JSONFields.tooManyArray) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.tooManyArray, using: [.losslessStringConversion, .pass])
                    }
                    try structSerializer.serialize(field: JSONFields.emptyArray) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.emptyArray, using: [])
                    }
                    try structSerializer.serialize(field: JSONFields.emptyDict) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.emptyDict, using: [:])
                    }
                    try structSerializer.serialize(field: JSONFields.tooManyDict) { valueSerializer throws(SerializationError) in
                        try valueSerializer.serialize(self.tooManyDict, using: [.losslessStringConversion : .pass, .pass : .losslessStringConversion])
                    }
                }
            }
        }

        extension BadStrategies: JSONDeserializable {
            static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> BadStrategies {
                try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                    var tooManyArray: [Int]?
                    var emptyArray: [Int]?
                    var emptyDict: [Int: String]?
                    var tooManyDict: [Int: String]?
                    var _serializationField: JSONFields?
                    try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } andValue: { valueDeserializer throws(DeserializationError) in
                        switch _serializationField! {
                        case .tooManyArray:
                            tooManyArray = try valueDeserializer.deserialize(using: [.losslessStringConversion, .pass])
                        case .emptyArray:
                            emptyArray = try valueDeserializer.deserialize(using: [])
                        case .emptyDict:
                            emptyDict = try valueDeserializer.deserialize(using: [:])
                        case .tooManyDict:
                            tooManyDict = try valueDeserializer.deserialize(using: [.losslessStringConversion : .pass, .pass : .losslessStringConversion])
                        case .unknown:
                            break
                        }
                    }
                    guard let tooManyArray else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'tooManyArray'")
                    }
                    guard let emptyArray else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'emptyArray'")
                    }
                    guard let emptyDict else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'emptyDict'")
                    }
                    guard let tooManyDict else {
                        throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'tooManyDict'")
                    }
                    return BadStrategies(tooManyArray: tooManyArray, emptyArray: emptyArray, emptyDict: emptyDict, tooManyDict: tooManyDict)
                }
            }
        }
        """,
        diagnostics: [
            DiagnosticSpec(message: "@SerializeBy array literal must contain exactly one element (the element strategy)", line: 4, column: 18),
            DiagnosticSpec(message: "@SerializeBy array literal must contain exactly one element (the element strategy)", line: 6, column: 18),
            DiagnosticSpec(message: "@SerializeBy dictionary literal must contain exactly one key-value pair (the key and value strategies)", line: 8, column: 18),
            DiagnosticSpec(message: "@SerializeBy dictionary literal must contain exactly one key-value pair (the key and value strategies)", line: 10, column: 18),
        ],
        macros: roundTripTestMacros)
    }
}

private let roundTripTestMacros: [String: Macro.Type] = [
    "JSONSerializable": JSONSerializableMacro.self,
    "JSONDeserializable": JSONDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "SerializeBy": SerializeByMacro.self,
    "DeserializeBy": DeserializeByMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]
