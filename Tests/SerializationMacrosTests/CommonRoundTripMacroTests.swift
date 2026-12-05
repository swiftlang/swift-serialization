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

@Suite("@CommonSerializable @CommonDeserializable Macro")
struct CommonRoundTripMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Person: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Person {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var age: Int?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Item: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.rating, value: self.rating)
                    }
                }
            }

            extension Item: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Item {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var rating: Double?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Post: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.publishDate, value: self.publishDate)
                        try structSerializer.serialize(field: CommonFields.title, value: self.title)
                    }
                }
            }

            extension Post: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Post {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var publishDate: String?
                        var title: String?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
            }

            extension Empty: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 0) { _ throws(SerializationError) in
                    }
                }
            }

            extension Empty: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Empty {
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Config: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.locale, value: self.locale)
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Config {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var locale: String?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
    
    @Test func varDefaultValue() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Config {
                let name: String
                var locale: String = "en"
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                var locale: String = "en"
            }
            
            extension Config {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Config: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.locale, value: self.locale)
                    }
                }
            }

            extension Config: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Config {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var locale: String?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
    
    @Test func varWithoutTypeAnnotationProducesDiagnostic() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct Config {
                let name: String
                var locale = "en"
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                var locale = "en"
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@CommonSerializable requires all stored properties to have explicit type annotations", line: 5, column: 9),
                DiagnosticSpec(message: "@CommonDeserializable requires all stored properties to have explicit type annotations", line: 5, column: 9)
            ],
            macros: roundTripTestMacros
        )
    }
    
    @Test func aliasFullRoundtrip() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct User {
                @DeserializationAlias("user_name") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension User: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.userName, value: self.userName)
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> User {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var userName: String?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
            struct User {
                @SerializedName("user_name") @DeserializationAlias("username") let userName: String
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
            }
            
            extension User {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension User: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.userName, value: self.userName)
                    }
                }
            }

            extension User: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> User {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var userName: String?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Person: CommonSerializable {
                public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.age, value: self.age)
                    }
                }
            }

            extension Person: CommonDeserializable {
                public static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Person {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var age: Int?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                DiagnosticSpec(message: "@CommonSerializable can only be applied to structs or enums", line: 1, column: 1),
                DiagnosticSpec(message: "@CommonDeserializable can only be applied to structs or enums", line: 2, column: 1),
            ],
            macros: roundTripTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Direction: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    switch self {
                    case .north:
                        try serializer.serializeEnumCase(CommonFields.north)
                    case .south:
                        try serializer.serializeEnumCase(CommonFields.south)
                    }
                }
            }

            extension Direction: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Direction {
                    var _serializationField: CommonFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "circle":
                            .circle
                        case "point":
                            .point
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum CircleFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                        static func deserialize(from deserializer: inout some CommonStructDeserializer & ~Escapable) throws(DeserializationError) -> Shape {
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

            extension Shape: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    switch self {
                    case .circle(let radius):
                        try serializer.serializeEnumCase(CommonFields.circle, associatedValueCount: 1) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(field: CommonFields.CircleFields.radius, value: radius)
                        }
                    case .point:
                        try serializer.serializeEnumCase(CommonFields.point)
                    }
                }
            }

            extension Shape: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Shape {
                    var _serializationField: CommonFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .circle:
                            try CommonFields.CircleFields.deserialize(from: &valuesDeserializer)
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

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            enum Wrapper {
                case single(Int)
                case pair(String, Int)
            }
            """,
            expandedSource: """
            enum Wrapper {
                case single(Int)
                case pair(String, Int)
            }

            extension Wrapper {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
                    case single
                    case pair

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .single:
                            "single"
                        case .pair:
                            "pair"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "single":
                            .single
                        case "pair":
                            .pair
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum SingleFields: StaticStringSerializationField, StaticStringDeserializationField {
                        case _0

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> SingleFields {
                            switch UTF8SpanComparator(key) {
                            case "_0":
                                ._0
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some CommonStructDeserializer & ~Escapable) throws(DeserializationError) -> Wrapper {
                            var _0: Int?
                            var _field: SingleFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(SingleFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case ._0:
                                    _0 = try valueDeserializer.deserialize(Int.self)
                                }
                            }
                            guard let _0 else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .single(_0)
                        }
                    }

                    enum PairFields: StaticStringSerializationField, StaticStringDeserializationField {
                        case _0
                        case _1

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case ._0:
                                "_0"
                            case ._1:
                                "_1"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> PairFields {
                            switch UTF8SpanComparator(key) {
                            case "_0":
                                ._0
                            case "_1":
                                ._1
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some CommonStructDeserializer & ~Escapable) throws(DeserializationError) -> Wrapper {
                            var _0: String?
                            var _1: Int?
                            var _field: PairFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(PairFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case ._0:
                                    _0 = try valueDeserializer.deserialize(String.self)
                                case ._1:
                                    _1 = try valueDeserializer.deserialize(Int.self)
                                }
                            }
                            guard let _0, let _1 else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .pair(_0, _1)
                        }
                    }
                }
            }

            extension Wrapper: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    switch self {
                    case .single(let _0):
                        try serializer.serializeEnumCase(CommonFields.single, associatedValueCount: 1) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(field: CommonFields.SingleFields._0, value: _0)
                        }
                    case .pair(let _0, let _1):
                        try serializer.serializeEnumCase(CommonFields.pair, associatedValueCount: 2) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(field: CommonFields.PairFields._0, value: _0)
                            try valueSerializer.serialize(field: CommonFields.PairFields._1, value: _1)
                        }
                    }
                }
            }

            extension Wrapper: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Wrapper {
                    var _serializationField: CommonFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .single:
                            try CommonFields.SingleFields.deserialize(from: &valuesDeserializer)
                        case .pair:
                            try CommonFields.PairFields.deserialize(from: &valuesDeserializer)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Status: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    switch self {
                    case .inProgress:
                        try serializer.serializeEnumCase(CommonFields.inProgress)
                    case .done:
                        try serializer.serializeEnumCase(CommonFields.done)
                    }
                }
            }

            extension Status: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Status {
                    var _serializationField: CommonFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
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
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension Status: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    switch self {
                    case .inProgress:
                        try serializer.serializeEnumCase(CommonFields.inProgress)
                    case .done:
                        try serializer.serializeEnumCase(CommonFields.done)
                    }
                }
            }

            extension Status: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Status {
                    var _serializationField: CommonFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.dateFormat(.iso8601))
                let foo: Date
            }
            """,
            expandedSource: """
            struct MyType {
                let foo: Date
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "foo":
                            .foo
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension MyType: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.foo) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.foo, using: .dateFormat(.iso8601))
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> MyType {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var foo: Date?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            macros: roundTripTestMacros
        )
    }

    @Test func roundTripByBase64() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.base64)
                let payload: Data
            }
            """,
            expandedSource: """
            struct MyType {
                let payload: Data
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
                        switch UTF8SpanComparator(key) {
                        case "payload":
                            .payload
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension MyType: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.payload) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.payload, using: .base64)
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> MyType {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var payload: Data?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            macros: roundTripTestMacros
        )
    }

    @Test func roundTripByMultipleFields() {
        AssertMacroExpansion(
            """
            @CommonSerializable
            @CommonDeserializable
            struct MyType {
                @SerializeBy(.dateFormat(.iso8601))
                let createdAt: Date
                let name: String
                @SerializeBy(.base64)
                let data: Data
            }
            """,
            expandedSource: """
            struct MyType {
                let createdAt: Date
                let name: String
                let data: Data
            }

            extension MyType {
                enum CommonFields: StaticStringSerializationField, StaticStringDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> CommonFields {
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

            extension MyType: CommonSerializable {
                func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
                    try serializer.serializeStructFields(count: 3) { structSerializer throws(SerializationError) in
                        try structSerializer.serialize(field: CommonFields.createdAt) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.createdAt, using: .dateFormat(.iso8601))
                        }
                        try structSerializer.serialize(field: CommonFields.name, value: self.name)
                        try structSerializer.serialize(field: CommonFields.data) { valueSerializer throws(SerializationError) in
                            try valueSerializer.serialize(self.data, using: .base64)
                        }
                    }
                }
            }

            extension MyType: CommonDeserializable {
                static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> MyType {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var createdAt: Date?
                        var name: String?
                        var data: Data?
                        var _serializationField: CommonFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(CommonFields.self)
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
            macros: roundTripTestMacros
        )
    }
}

private let roundTripTestMacros: [String: Macro.Type] = [
    "CommonSerializable": CommonSerializableMacro.self,
    "CommonDeserializable": CommonDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
    "SerializeBy": SerializeByMacro.self,
    "DeserializeBy": DeserializeByMacro.self,
]
