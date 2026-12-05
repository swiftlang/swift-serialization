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

@Suite("@JSONDeserializable Macro")
struct JSONDeserializableMacroTests {

    @Test func basicStruct() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func optionalProperty() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func allOptionalProperties() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Preferences {
                let theme: String?
                let fontSize: Int?
            }
            """,
            expandedSource: """
            struct Preferences {
                let theme: String?
                let fontSize: Int?
            }

            extension Preferences {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case theme
                    case fontSize
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .theme:
                            "theme"
                        case .fontSize:
                            "fontSize"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "theme":
                            .theme
                        case "fontSize":
                            .fontSize
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Preferences: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Preferences {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var theme: String?
                        var fontSize: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .theme:
                                theme = try valueDeserializer.deserialize(String?.self)
                            case .fontSize:
                                fontSize = try valueDeserializer.deserialize(Int?.self)
                            case .unknown:
                                break
                            }
                        }
                        return Preferences(theme: theme, fontSize: fontSize)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func customSerializedName() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func computedPropertySkipped() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Thing {
                let name: String
                var displayName: String {
                    get { name.uppercased() }
                }
            }
            """,
            expandedSource: """
            struct Thing {
                let name: String
                var displayName: String {
                    get { name.uppercased() }
                }
            }

            extension Thing {
                enum JSONFields: JSONOptimizedDeserializationField {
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

            extension Thing: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Thing {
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
                        return Thing(name: name)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func staticPropertySkipped() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Config {
                static let defaultName = "test"
                let name: String
            }
            """,
            expandedSource: """
            struct Config {
                static let defaultName = "test"
                let name: String
            }

            extension Config {
                enum JSONFields: JSONOptimizedDeserializationField {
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

            extension Config: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Config {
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
                        return Config(name: name)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func lazyVarSkipped() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Cached {
                let name: String
                lazy var uppercasedName: String = name.uppercased()
            }
            """,
            expandedSource: """
            struct Cached {
                let name: String
                lazy var uppercasedName: String = name.uppercased()
            }
            
            extension Cached {
                enum JSONFields: JSONOptimizedDeserializationField {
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

            extension Cached: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Cached {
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
                        return Cached(name: name)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func emptyStruct() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Empty {
            }
            """,
            expandedSource: """
            struct Empty {
            }

            extension Empty: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Empty {
                    try deserializer.deserializeStruct { _ throws(DeserializationError) in
                        Empty()
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func errorOnNonStruct() {
        AssertMacroExpansion(
            """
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
                DiagnosticSpec(message: "@JSONDeserializable can only be applied to structs or enums", line: 1, column: 1)
            ],
            macros: deserializableTestMacros
        )
    }

    @Test func propertyWithoutTypeAnnotation() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Bad {
                let name = "default"
            }
            """,
            expandedSource: """
            struct Bad {
                let name = "default"
            }
            """,
            diagnostics: [
                DiagnosticSpec(message: "@JSONDeserializable requires all stored properties to have explicit type annotations", line: 3, column: 9)
            ],
            macros: deserializableTestMacros
        )
    }

    @Test func defaultValue() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Config {
                let name: String
                @DeserializationDefault("en") let locale: String
                @DeserializationDefault(0) let retryCount: Int
            }
            """,
            expandedSource: """
            struct Config {
                let name: String
                let locale: String
                let retryCount: Int
            }

            extension Config {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case name
                    case locale
                    case retryCount
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .name:
                            "name"
                        case .locale:
                            "locale"
                        case .retryCount:
                            "retryCount"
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
                        case "retryCount":
                            .retryCount
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Config: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Config {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var name: String?
                        var locale: String?
                        var retryCount: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .name:
                                name = try valueDeserializer.deserialize(String.self)
                            case .locale:
                                locale = try valueDeserializer.deserialize(String.self)
                            case .retryCount:
                                retryCount = try valueDeserializer.deserialize(Int.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let name else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'name'")
                        }
                        return Config(name: name, locale: locale ?? "en", retryCount: retryCount ?? 0)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func allDefaultValues() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Defaults {
                @DeserializationDefault("hello") let greeting: String
                @DeserializationDefault(false) let verbose: Bool
            }
            """,
            expandedSource: """
            struct Defaults {
                let greeting: String
                let verbose: Bool
            }

            extension Defaults {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case greeting
                    case verbose
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .greeting:
                            "greeting"
                        case .verbose:
                            "verbose"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "greeting":
                            .greeting
                        case "verbose":
                            .verbose
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Defaults: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Defaults {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var greeting: String?
                        var verbose: Bool?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .greeting:
                                greeting = try valueDeserializer.deserialize(String.self)
                            case .verbose:
                                verbose = try valueDeserializer.deserialize(Bool.self)
                            case .unknown:
                                break
                            }
                        }
                        return Defaults(greeting: greeting ?? "hello", verbose: verbose ?? false)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultWithSerializedName() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Setting {
                @SerializedName("max_retries") @DeserializationDefault(3) let maxRetries: Int
            }
            """,
            expandedSource: """
            struct Setting {
                let maxRetries: Int
            }

            extension Setting {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case maxRetries
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .maxRetries:
                            "max_retries"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "max_retries":
                            .maxRetries
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Setting: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Setting {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var maxRetries: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .maxRetries:
                                maxRetries = try valueDeserializer.deserialize(Int.self)
                            case .unknown:
                                break
                            }
                        }
                        return Setting(maxRetries: maxRetries ?? 3)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultOnOptionalProperty() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct Prefs {
                @DeserializationDefault("en") let locale: String?
            }
            """,
            expandedSource: """
            struct Prefs {
                let locale: String?
            }

            extension Prefs {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case locale
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .locale:
                            "locale"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "locale":
                            .locale
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension Prefs: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Prefs {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var locale: String?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .locale:
                                locale = try valueDeserializer.deserialize(String?.self)
                            case .unknown:
                                break
                            }
                        }
                        return Prefs(locale: locale ?? "en")
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func defaultWithArbitraryExpression() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct WithExpr {
                @DeserializationDefault([]) let tags: [String]
            }
            """,
            expandedSource: """
            struct WithExpr {
                let tags: [String]
            }

            extension WithExpr {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case tags
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .tags:
                            "tags"
                        case .unknown:
                            fatalError()
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "tags":
                            .tags
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension WithExpr: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> WithExpr {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var tags: [String]?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .tags:
                                tags = try valueDeserializer.deserialize([String].self)
                            case .unknown:
                                break
                            }
                        }
                        return WithExpr(tags: tags ?? [])
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func aliasBasic() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct User {
                @DeserializationAlias("user_name") let userName: String
                let age: Int
            }
            """,
            expandedSource: """
            struct User {
                let userName: String
                let age: Int
            }

            extension User {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case userName
                    case age
                    case unknown

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .userName:
                            "userName"
                        case .age:
                            "age"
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
                        case "age":
                            .age
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> User {
                    try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
                        var userName: String?
                        var age: Int?
                        var _serializationField: JSONFields?
                        try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                            _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                        } andValue: { valueDeserializer throws(DeserializationError) in
                            switch _serializationField! {
                            case .userName:
                                userName = try valueDeserializer.deserialize(String.self)
                            case .age:
                                age = try valueDeserializer.deserialize(Int.self)
                            case .unknown:
                                break
                            }
                        }
                        guard let userName else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'userName'")
                        }
                        guard let age else {
                            throw DeserializationError.dataCorrupted(debugDescription: "Missing required field 'age'")
                        }
                        return User(userName: userName, age: age)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func aliasCombinedWithSerializedName() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func aliasMultiple() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            struct User {
                @DeserializationAlias("a", "b", "c") let name: String
            }
            """,
            expandedSource: """
            struct User {
                let name: String
            }

            extension User {
                enum JSONFields: JSONOptimizedDeserializationField {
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
                        case "a":
                            .name
                        case "b":
                            .name
                        case "c":
                            .name
                        default:
                            .unknown
                        }
                    }
                }
            }

            extension User: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> User {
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
                        return User(name: name)
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func publicStructEmitsPublicMembers() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            public struct Person {
                public let name: String
            }
            """,
            expandedSource: """
            public struct Person {
                public let name: String
            }

            extension Person {
                enum JSONFields: JSONOptimizedDeserializationField {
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

            extension Person: JSONDeserializable {
                public static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Person {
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
            macros: deserializableTestMacros
        )
    }

    // MARK: - Enum Tests

    @Test func enumNoAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            enum Direction {
                case north
                case south
                case east
                case west
            }
            """,
            expandedSource: """
            enum Direction {
                case north
                case south
                case east
                case west
            }

            extension Direction {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case north
                    case south
                    case east
                    case west

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .north:
                            "north"
                        case .south:
                            "south"
                        case .east:
                            "east"
                        case .west:
                            "west"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "north":
                            .north
                        case "south":
                            .south
                        case "east":
                            .east
                        case "west":
                            .west
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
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
                        case .east:
                            .east
                        case .west:
                            .west
                        }
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithLabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            enum Shape {
                case circle(radius: Double)
                case rectangle(width: Int, height: Int)
            }
            """,
            expandedSource: """
            enum Shape {
                case circle(radius: Double)
                case rectangle(width: Int, height: Int)
            }

            extension Shape {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case circle
                    case rectangle

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .circle:
                            "circle"
                        case .rectangle:
                            "rectangle"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "circle":
                            .circle
                        case "rectangle":
                            .rectangle
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum CircleFields: JSONOptimizedDeserializationField {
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

                    enum RectangleFields: JSONOptimizedDeserializationField {
                        case width
                        case height

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .width:
                                "width"
                            case .height:
                                "height"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> RectangleFields {
                            switch UTF8SpanComparator(key) {
                            case "width":
                                .width
                            case "height":
                                .height
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Shape {
                            var width: Int?
                            var height: Int?
                            var _field: RectangleFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(RectangleFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case .width:
                                    width = try valueDeserializer.deserialize(Int.self)
                                case .height:
                                    height = try valueDeserializer.deserialize(Int.self)
                                }
                            }
                            guard let width, let height else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .rectangle(width: width, height: height)
                        }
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
                        case .rectangle:
                            try JSONFields.RectangleFields.deserialize(from: &valuesDeserializer)
                        }
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func enumMixedCases() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
            enum Result {
                case success(value: String)
                case failure
            }
            """,
            expandedSource: """
            enum Result {
                case success(value: String)
                case failure
            }

            extension Result {
                enum JSONFields: JSONOptimizedDeserializationField {
                    case success
                    case failure

                    @_transparent
                    var staticString: StaticString {
                        switch self {
                        case .success:
                            "success"
                        case .failure:
                            "failure"
                        }
                    }

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "success":
                            .success
                        case "failure":
                            .failure
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum SuccessFields: JSONOptimizedDeserializationField {
                        case value

                        @_transparent
                        var staticString: StaticString {
                            switch self {
                            case .value:
                                "value"
                            }
                        }

                        static func field(for key: UTF8Span) throws(DeserializationError) -> SuccessFields {
                            switch UTF8SpanComparator(key) {
                            case "value":
                                .value
                            default:
                                throw DeserializationError.unknownKey(key)
                            }
                        }

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Result {
                            var value: String?
                            var _field: SuccessFields?
                            try deserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                                _field = try fieldDeserializer.deserialize(SuccessFields.self)
                            } andValue: { valueDeserializer throws(DeserializationError) in
                                switch _field! {
                                case .value:
                                    value = try valueDeserializer.deserialize(String.self)
                                }
                            }
                            guard let value else {
                                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
                            }
                            return .success(value: value)
                        }
                    }
                }
            }

            extension Result: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Result {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .success:
                            try JSONFields.SuccessFields.deserialize(from: &valuesDeserializer)
                        case .failure:
                            .failure
                        }
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithUnlabeledAssociatedValues() {
        AssertMacroExpansion(
            """
            @JSONDeserializable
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
                enum JSONFields: JSONOptimizedDeserializationField {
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

                    static func field(for key: UTF8Span) throws(DeserializationError) -> JSONFields {
                        switch UTF8SpanComparator(key) {
                        case "single":
                            .single
                        case "pair":
                            .pair
                        default:
                            throw DeserializationError.unknownKey(key)
                        }
                    }

                    enum SingleFields: JSONOptimizedDeserializationField {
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

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Wrapper {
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

                    enum PairFields: JSONOptimizedDeserializationField {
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

                        static func deserialize(from deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> Wrapper {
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

            extension Wrapper: JSONDeserializable {
                static func deserialize(from deserializer: inout some JSONDeserializerProtocol & ~Escapable) throws(DeserializationError) -> Wrapper {
                    var _serializationField: JSONFields?
                    return try deserializer.deserializeEnumCase { fieldDeserializer throws(DeserializationError) in
                        _serializationField = try fieldDeserializer.deserialize(JSONFields.self)
                    } associatedValues: { valuesDeserializer throws(DeserializationError) in
                        return switch _serializationField! {
                        case .single:
                            try JSONFields.SingleFields.deserialize(from: &valuesDeserializer)
                        case .pair:
                            try JSONFields.PairFields.deserialize(from: &valuesDeserializer)
                        }
                    }
                }
            }
            """,
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithCustomSerializedName() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }

    @Test func enumWithDeserializableAlias() {
        AssertMacroExpansion(
            """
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
                enum JSONFields: JSONOptimizedDeserializationField {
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
            macros: deserializableTestMacros
        )
    }
}

private let deserializableTestMacros: [String: Macro.Type] = [
    "JSONDeserializable": JSONDeserializableMacro.self,
    "SerializedName": SerializedNameMacro.self,
    "DeserializationDefault": DeserializationDefaultMacro.self,
    "DeserializationAlias": DeserializationAliasMacro.self,
]
