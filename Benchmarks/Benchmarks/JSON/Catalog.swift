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

struct Catalog : Codable, Equatable {
    let areaNames : [String:String]
    let audienceSubCategoryNames : [String:String]
    let blockNames : [String:String]
    let events : [String:Event]
    let performances : [Performance]
    let seatCategoryNames : [String:String]
    let subTopicNames : [String:String]
    let subjectNames : [String:String]
    let topicNames : [String:String]
    let topicSubTopics : [String:[UInt64]]
    let venueNames : [String:String]

    init(areaNames: [String:String], audienceSubCategoryNames: [String:String], blockNames: [String:String], events: [String:Event], performances: [Performance], seatCategoryNames: [String:String], subTopicNames: [String:String], subjectNames: [String:String], topicNames: [String:String], topicSubTopics: [String:[UInt64]], venueNames: [String:String]) {
        self.areaNames = areaNames
        self.audienceSubCategoryNames = audienceSubCategoryNames
        self.blockNames = blockNames
        self.events = events
        self.performances = performances
        self.seatCategoryNames = seatCategoryNames
        self.subTopicNames = subTopicNames
        self.subjectNames = subjectNames
        self.topicNames = topicNames
        self.topicSubTopics = topicSubTopics
        self.venueNames = venueNames
    }

    struct Event : Codable, Equatable {
        let description : String?
        let id : UInt64
        let logo : String?
        let name : String?
        let subTopicIds : [UInt64]
        let subjectCode : String?
        let subtitle: String?
        let topicIDs : [UInt64]?

        internal init(description: String? = nil, id: UInt64, logo: String? = nil, name: String? = nil, subTopicIds: [UInt64], subjectCode: String? = nil, subtitle: String? = nil, topicIDs: [UInt64]? = nil) {
            self.description = description
            self.id = id
            self.logo = logo
            self.name = name
            self.subTopicIds = subTopicIds
            self.subjectCode = subjectCode
            self.subtitle = subtitle
            self.topicIDs = topicIDs
        }
    }

    struct Performance : Codable, Equatable {
        let eventId : UInt64
        let id : UInt64
        let logo : String?
        let name : String?
        let prices : [Price]
        let seatCategories : [SeatCategory]
        let seatMapImage : String?
        let start : UInt64
        let venueCode : String

        init(eventId: UInt64, id: UInt64, logo: String? = nil, name: String? = nil, prices: [Price], seatCategories: [SeatCategory], seatMapImage: String? = nil, start: UInt64, venueCode: String) {
            self.eventId = eventId
            self.id = id
            self.logo = logo
            self.name = name
            self.prices = prices
            self.seatCategories = seatCategories
            self.seatMapImage = seatMapImage
            self.start = start
            self.venueCode = venueCode
        }
        
        struct SeatCategory : Codable, Equatable {
            let seatCategoryId : UInt64
            let areas : [SeatArea]

            init(seatCategoryId: UInt64, areas: [SeatArea]) {
                self.seatCategoryId = seatCategoryId
                self.areas = areas
            }
        }

        struct SeatArea : Codable, Equatable {
            let areaId : UInt64
            let blockIds : [UInt64]

            init(areaId: UInt64, blockIds: [UInt64]) {
                self.areaId = areaId
                self.blockIds = blockIds
            }
        }
        
        struct Price : Codable, Equatable {
            let amount: UInt32
            let audienceSubCategoryId: UInt32
            let seatCategoryId: UInt32
            
            init(amount: UInt32, audienceSubCategoryId: UInt32, seatCategoryId: UInt32) {
                self.amount = amount
                self.audienceSubCategoryId = audienceSubCategoryId
                self.seatCategoryId = seatCategoryId
            }
        }
    }
}

extension Catalog: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case areaNames
        case audienceSubCategoryNames
        case blockNames
        case events
        case performances
        case seatCategoryNames
        case subTopicNames
        case subjectNames
        case topicNames
        case topicSubTopics
        case venueNames
        
        @_transparent
        var staticString: StaticString {
            switch self {
            case .areaNames: "areaNames"
            case .audienceSubCategoryNames: "audienceSubCategoryNames"
            case .blockNames: "blockNames"
            case .events: "events"
            case .performances: "performances"
            case .seatCategoryNames: "seatCategoryNames"
            case .subTopicNames: "subTopicNames"
            case .subjectNames: "subjectNames"
            case .topicNames: "topicNames"
            case .topicSubTopics: "topicSubTopics"
            case .venueNames: "venueNames"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "areaNames": .areaNames
            case "audienceSubCategoryNames": .audienceSubCategoryNames
            case "blockNames": .blockNames
            case "events": .events
            case "performances": .performances
            case "seatCategoryNames": .seatCategoryNames
            case "subTopicNames": .subTopicNames
            case "subjectNames": .subjectNames
            case "topicNames": .topicNames
            case "topicSubTopics": .topicSubTopics
            case "venueNames": .venueNames
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var areaNames : [String:String]?
            var audienceSubCategoryNames : [String:String]?
            var blockNames : [String:String]?
            var events : [String:Event]?
            var performances : [Performance]?
            var seatCategoryNames : [String:String]?
            var subTopicNames : [String:String]?
            var subjectNames : [String:String]?
            var topicNames : [String:String]?
            var topicSubTopics : [String:[UInt64]]?
            var venueNames : [String:String]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .areaNames: areaNames = try valueDeserializer.deserialize([String:String].self)
                case .audienceSubCategoryNames: audienceSubCategoryNames = try valueDeserializer.deserialize([String:String].self)
                case .blockNames: blockNames = try valueDeserializer.deserialize([String:String].self)
                case .events: events = try valueDeserializer.deserialize([String:Event].self)
                case .performances: performances = try valueDeserializer.deserialize([Performance].self)
                case .seatCategoryNames: seatCategoryNames = try valueDeserializer.deserialize([String:String].self)
                case .subTopicNames: subTopicNames = try valueDeserializer.deserialize([String:String].self)
                case .subjectNames: subjectNames = try valueDeserializer.deserialize([String:String].self)
                case .topicNames: topicNames = try valueDeserializer.deserialize([String:String].self)
                case .topicSubTopics: topicSubTopics = try valueDeserializer.deserialize([String:[UInt64]].self)
                case .venueNames: venueNames = try valueDeserializer.deserialize([String:String].self)
                }
            }
            guard let areaNames, let audienceSubCategoryNames, let blockNames, let events, let performances, let seatCategoryNames, let subTopicNames, let subjectNames, let topicNames, let topicSubTopics, let venueNames else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(areaNames: areaNames, audienceSubCategoryNames: audienceSubCategoryNames, blockNames: blockNames, events: events, performances: performances, seatCategoryNames: seatCategoryNames, subTopicNames: subTopicNames, subjectNames: subjectNames, topicNames: topicNames, topicSubTopics: topicSubTopics, venueNames: venueNames)
        }
    }
}

extension Catalog: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.areaNames) { ve throws(SerializationError) in try ve.serialize(areaNames) }
            try dictSerializer.serialize(field: Field.audienceSubCategoryNames) { ve throws(SerializationError) in try ve.serialize(audienceSubCategoryNames) }
            try dictSerializer.serialize(field: Field.blockNames) { ve throws(SerializationError) in try ve.serialize(blockNames) }
            try dictSerializer.serialize(field: Field.events) { ve throws(SerializationError) in try ve.serialize(events) }
            try dictSerializer.serialize(field: Field.performances) { ve throws(SerializationError) in try ve.serialize(performances) }
            try dictSerializer.serialize(field: Field.seatCategoryNames) { ve throws(SerializationError) in try ve.serialize(seatCategoryNames) }
            try dictSerializer.serialize(field: Field.subTopicNames) { ve throws(SerializationError) in try ve.serialize(subTopicNames) }
            try dictSerializer.serialize(field: Field.subjectNames) { ve throws(SerializationError) in try ve.serialize(subjectNames) }
            try dictSerializer.serialize(field: Field.topicNames) { ve throws(SerializationError) in try ve.serialize(topicNames) }
            try dictSerializer.serialize(field: Field.topicSubTopics) { ve throws(SerializationError) in try ve.serialize(topicSubTopics) }
            try dictSerializer.serialize(field: Field.venueNames) { ve throws(SerializationError) in try ve.serialize(venueNames) }
        }
    }
}

extension Catalog.Event: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case description
        case id
        case logo
        case name
        case subTopicIds
        case subjectCode
        case subtitle
        case topicIds

        var staticString: StaticString {
            switch self {
            case .description: "description"
            case .id: "id"
            case .logo: "logo"
            case .name: "name"
            case .subTopicIds: "subTopicIds"
            case .subjectCode: "subjectCode"
            case .subtitle: "subtitle"
            case .topicIds: "topicIds"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "description": .description
            case "id": .id
            case "logo": .logo
            case "name": .name
            case "subTopicIds": .subTopicIds
            case "subjectCode": .subjectCode
            case "subtitle": .subtitle
            case "topicIds": .topicIds
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var description : String?
        var id : UInt64?
        var logo : String?
        var name : String?
        var subTopicIds : [UInt64]?
        var subjectCode : String?
        var subtitle: String?
        var topicIds : [UInt64]?

        @inline(__always)
        @_lifetime(copy structDeserializer)
        init(structDeserializer: JSONParserDeserializer.StructDeserializer) { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using structDeserializer: inout JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Event {
            var inOrder = true
            try structDeserializer.deserializeExpectedOrderField(Field.description, inOrder: &inOrder) { vd throws(DeserializationError) in self.description = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.id, inOrder: &inOrder) { vd throws(DeserializationError) in self.id = try vd.deserialize(UInt64.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.logo, inOrder: &inOrder) { vd throws(DeserializationError) in self.logo = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.name, inOrder: &inOrder) { vd throws(DeserializationError) in self.name = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.subTopicIds, inOrder: &inOrder) { vd throws(DeserializationError) in self.subTopicIds = try vd.deserialize([UInt64].self) }
            try structDeserializer.deserializeExpectedOrderField(Field.subjectCode, inOrder: &inOrder) { vd throws(DeserializationError) in self.subjectCode = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.subtitle, inOrder: &inOrder) { vd throws(DeserializationError) in self.subtitle = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.topicIds, inOrder: &inOrder) { vd throws(DeserializationError) in self.topicIds = try vd.deserialize([UInt64]?.self) }
            if !inOrder {
                var field: Field? = nil
                try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                    field = try keyDeserializer.deserialize(Field.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    _ = try self.accept(field: field!, deserializer: &valueDeserializer)
                }
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .description: description = try valueDeserializer.deserialize(String?.self)
            case .id: id = try valueDeserializer.deserialize(UInt64.self)
            case .logo: logo = try valueDeserializer.deserialize(String?.self)
            case .name: name = try valueDeserializer.deserialize(String?.self)
            case .subTopicIds: subTopicIds = try valueDeserializer.deserialize([UInt64].self)
            case .subjectCode: subjectCode = try valueDeserializer.deserialize(String?.self)
            case .subtitle: subtitle = try valueDeserializer.deserialize(String?.self)
            case .topicIds: topicIds = try valueDeserializer.deserialize([UInt64]?.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Event {
            guard let id, let subTopicIds else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(description: description, id: id, logo: logo, name: name, subTopicIds: subTopicIds, subjectCode: subjectCode, subtitle: subtitle, topicIDs: topicIds)
        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            var parserDeserializer = deserializer as! JSONParserDeserializer
            let result = try deserialize(from: &parserDeserializer)
            deserializer = parserDeserializer as! D
            return result
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var description : String?
            var id : UInt64?
            var logo : String?
            var name : String?
            var subTopicIds : [UInt64]?
            var subjectCode : String?
            var subtitle: String?
            var topicIds : [UInt64]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .description: description = try valueDeserializer.deserialize(String?.self)
                case .id: id = try valueDeserializer.deserialize(UInt64.self)
                case .logo: logo = try valueDeserializer.deserialize(String?.self)
                case .name: name = try valueDeserializer.deserialize(String?.self)
                case .subTopicIds: subTopicIds = try valueDeserializer.deserialize([UInt64].self)
                case .subjectCode: subjectCode = try valueDeserializer.deserialize(String?.self)
                case .subtitle: subtitle = try valueDeserializer.deserialize(String?.self)
                case .topicIds: topicIds = try valueDeserializer.deserialize([UInt64]?.self)
                }
            }
            guard let id, let subTopicIds else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(description: description, id: id, logo: logo, name: name, subTopicIds: subTopicIds, subjectCode: subjectCode, subtitle: subtitle, topicIDs: topicIds)
        }
    }
    
    static func deserialize(from deserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var builder = JSONBuilder(structDeserializer: structDeserializer)
            return try builder.buildTryingExpectedOrder(using: &structDeserializer)
        }
    }
}

extension Catalog.Event: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.description) { ve throws(SerializationError) in try ve.serialize(description) }
            try dictSerializer.serialize(field: Field.id) { ve throws(SerializationError) in try ve.serialize(id) }
            try dictSerializer.serialize(field: Field.logo) { ve throws(SerializationError) in try ve.serialize(logo) }
            try dictSerializer.serialize(field: Field.name) { ve throws(SerializationError) in try ve.serialize(name) }
            try dictSerializer.serialize(field: Field.subTopicIds) { ve throws(SerializationError) in try ve.serialize(subTopicIds) }
            try dictSerializer.serialize(field: Field.subjectCode) { ve throws(SerializationError) in try ve.serialize(subjectCode) }
            try dictSerializer.serialize(field: Field.subtitle) { ve throws(SerializationError) in try ve.serialize(subtitle) }
            try dictSerializer.serialize(field: Field.topicIds) { ve throws(SerializationError) in try ve.serialize(topicIDs) }
        }
    }
}

extension Catalog.Performance: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case eventId
        case id
        case logo
        case name
        case prices
        case seatCategories
        case seatMapImage
        case start
        case venueCode
        
        var staticString: StaticString {
            switch self {
            case .eventId: "eventId"
            case .id: "id"
            case .logo: "logo"
            case .name: "name"
            case .prices: "prices"
            case .seatCategories: "seatCategories"
            case .seatMapImage: "seatMapImage"
            case .start: "start"
            case .venueCode: "venueCode"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "eventId": .eventId
            case "id": .id
            case "logo": .logo
            case "name": .name
            case "prices": .prices
            case "seatCategories": .seatCategories
            case "seatMapImage": .seatMapImage
            case "start": .start
            case "venueCode": .venueCode
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var eventId : UInt64?
        var id : UInt64?
        var logo : String?
        var name : String?
        var prices : [Price]?
        var seatCategories : [SeatCategory]?
        var seatMapImage : String?
        var start : UInt64?
        var venueCode : String?

        @inline(__always)
        @_lifetime(copy structDeserializer)
        init(structDeserializer: JSONParserDeserializer.StructDeserializer) { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using structDeserializer: inout JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Performance {
            var inOrder = true
            try structDeserializer.deserializeExpectedOrderField(Field.eventId, inOrder: &inOrder) { vd throws(DeserializationError) in self.eventId = try vd.deserialize(UInt64.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.id, inOrder: &inOrder) { vd throws(DeserializationError) in self.id = try vd.deserialize(UInt64.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.logo, inOrder: &inOrder) { vd throws(DeserializationError) in self.logo = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.name, inOrder: &inOrder) { vd throws(DeserializationError) in self.name = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.prices, inOrder: &inOrder) { vd throws(DeserializationError) in self.prices = try vd.deserialize([Price].self) }
            try structDeserializer.deserializeExpectedOrderField(Field.seatCategories, inOrder: &inOrder) { vd throws(DeserializationError) in self.seatCategories = try vd.deserialize([SeatCategory].self) }
            try structDeserializer.deserializeExpectedOrderField(Field.seatMapImage, inOrder: &inOrder) { vd throws(DeserializationError) in self.seatMapImage = try vd.deserialize(String?.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.start, inOrder: &inOrder) { vd throws(DeserializationError) in self.start = try vd.deserialize(UInt64.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.venueCode, inOrder: &inOrder) { vd throws(DeserializationError) in self.venueCode = try vd.deserialize(String.self) }
            if !inOrder {
                var field: Field?
                try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                    field = try keyDeserializer.deserialize(Field.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    _ = try self.accept(field: field!, deserializer: &valueDeserializer)
                }
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .eventId: eventId = try valueDeserializer.deserialize(UInt64.self)
            case .id: id = try valueDeserializer.deserialize(UInt64.self)
            case .logo: logo = try valueDeserializer.deserialize(String?.self)
            case .name: name = try valueDeserializer.deserialize(String?.self)
            case .prices: prices = try valueDeserializer.deserialize([Price].self)
            case .seatCategories: seatCategories = try valueDeserializer.deserialize([SeatCategory].self)
            case .seatMapImage: seatMapImage = try valueDeserializer.deserialize(String?.self)
            case .start: start = try valueDeserializer.deserialize(UInt64.self)
            case .venueCode: venueCode = try valueDeserializer.deserialize(String.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Performance {
            guard let eventId, let id, let prices, let seatCategories, let start, let venueCode else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(eventId: eventId, id: id, logo: logo, name: name, prices: prices, seatCategories: seatCategories, seatMapImage: seatMapImage, start: start, venueCode: venueCode)
        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            var parserDeserializer = deserializer as! JSONParserDeserializer
            let result = try deserialize(from: &parserDeserializer)
            deserializer = parserDeserializer as! D
            return result
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var eventId : UInt64?
            var id : UInt64?
            var logo : String?
            var name : String?
            var prices : [Price]?
            var seatCategories : [SeatCategory]?
            var seatMapImage : String?
            var start : UInt64?
            var venueCode : String?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .eventId: eventId = try valueDeserializer.deserialize(UInt64.self)
                case .id: id = try valueDeserializer.deserialize(UInt64.self)
                case .logo: logo = try valueDeserializer.deserialize(String?.self)
                case .name: name = try valueDeserializer.deserialize(String?.self)
                case .prices: prices = try valueDeserializer.deserialize([Price].self)
                case .seatCategories: seatCategories = try valueDeserializer.deserialize([SeatCategory].self)
                case .seatMapImage: seatMapImage = try valueDeserializer.deserialize(String?.self)
                case .start: start = try valueDeserializer.deserialize(UInt64.self)
                case .venueCode: venueCode = try valueDeserializer.deserialize(String.self)
                }
            }
            guard let eventId, let id, let prices, let seatCategories, let start, let venueCode else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(eventId: eventId, id: id, logo: logo, name: name, prices: prices, seatCategories: seatCategories, seatMapImage: seatMapImage, start: start, venueCode: venueCode)
        }
    }
    
    static func deserialize(from deserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var builder = JSONBuilder(structDeserializer: structDeserializer)
            return try builder.buildTryingExpectedOrder(using: &structDeserializer)
        }
    }
}

extension Catalog.Performance: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.eventId) { ve throws(SerializationError) in try ve.serialize(eventId) }
            try dictSerializer.serialize(field: Field.id) { ve throws(SerializationError) in try ve.serialize(id) }
            try dictSerializer.serialize(field: Field.logo) { ve throws(SerializationError) in try ve.serialize(logo) }
            try dictSerializer.serialize(field: Field.name) { ve throws(SerializationError) in try ve.serialize(name) }
            try dictSerializer.serialize(field: Field.prices) { ve throws(SerializationError) in try ve.serialize(prices) }
            try dictSerializer.serialize(field: Field.seatCategories) { ve throws(SerializationError) in try ve.serialize(seatCategories) }
            try dictSerializer.serialize(field: Field.seatMapImage) { ve throws(SerializationError) in try ve.serialize(seatMapImage) }
            try dictSerializer.serialize(field: Field.start) { ve throws(SerializationError) in try ve.serialize(start) }
            try dictSerializer.serialize(field: Field.venueCode) { ve throws(SerializationError) in try ve.serialize(venueCode) }
        }
    }
}

extension Catalog.Performance.SeatCategory: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case seatCategoryId
        case areas
        
        var staticString: StaticString {
            switch self {
            case .seatCategoryId: "seatCategoryId"
            case .areas: "areas"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "seatCategoryId": .seatCategoryId
            case "areas": .areas
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var seatCategoryId : UInt64?
            var areas : [Catalog.Performance.SeatArea]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .seatCategoryId: seatCategoryId = try valueDeserializer.deserialize(UInt64.self)
                case .areas: areas = try valueDeserializer.deserialize([Catalog.Performance.SeatArea].self)
                }
            }
            guard let seatCategoryId, let areas else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(seatCategoryId: seatCategoryId, areas: areas)
        }
    }
}

extension Catalog.Performance.SeatCategory: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.seatCategoryId) { ve throws(SerializationError) in try ve.serialize(seatCategoryId) }
            try dictSerializer.serialize(field: Field.areas) { ve throws(SerializationError) in try ve.serialize(areas) }
        }
    }
}

extension Catalog.Performance.SeatArea: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case areaId
        case blockIds
        
        var staticString: StaticString {
            switch self {
            case .areaId: "areaId"
            case .blockIds: "blockIds"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "areaId": .areaId
            case "blockIds": .blockIds
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var areaId : UInt64?
            var blockIds : [UInt64]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .areaId: areaId = try valueDeserializer.deserialize(UInt64.self)
                case .blockIds: blockIds = try valueDeserializer.deserialize([UInt64].self)
                }
            }
            guard let areaId, let blockIds else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(areaId: areaId, blockIds: blockIds)
        }
    }
}

extension Catalog.Performance.SeatArea: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.areaId) { ve throws(SerializationError) in try ve.serialize(areaId) }
            try dictSerializer.serialize(field: Field.blockIds) { ve throws(SerializationError) in try ve.serialize(blockIds) }
        }
    }
}

extension Catalog.Performance.Price: JSONDeserializable {
    enum Field: Int, JSONOptimizedDeserializationField {
        case amount
        case audienceSubCategoryId
        case seatCategoryId
        
        var staticString: StaticString {
            switch self {
            case .amount: "amount"
            case .audienceSubCategoryId: "audienceSubCategoryId"
            case .seatCategoryId: "seatCategoryId"
            }
        }
        
        static func field(for key: UTF8Span) throws(DeserializationError) -> Field {
            switch UTF8SpanComparator(key) {
            case "amount": .amount
            case "audienceSubCategoryId": .audienceSubCategoryId
            case "seatCategoryId": .seatCategoryId
            default: throw DeserializationError.unknownKey(key)
            }
        }
    }
    
    @usableFromInline
    struct JSONBuilder: ~Copyable, ~Escapable {
        var amount: UInt32?
        var audienceSubCategoryId: UInt32?
        var seatCategoryId: UInt32?

        @inline(__always)
        @_lifetime(copy structDeserializer)
        init(structDeserializer: JSONParserDeserializer.StructDeserializer) { }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func buildTryingExpectedOrder(using structDeserializer: inout JSONParserDeserializer.StructDeserializer) throws(DeserializationError) -> Catalog.Performance.Price {
            var inOrder = true
            try structDeserializer.deserializeExpectedOrderField(Field.amount, inOrder: &inOrder) { vd throws(DeserializationError) in self.amount = try vd.deserialize(UInt32.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.audienceSubCategoryId, inOrder: &inOrder) { vd throws(DeserializationError) in self.audienceSubCategoryId = try vd.deserialize(UInt32.self) }
            try structDeserializer.deserializeExpectedOrderField(Field.seatCategoryId, inOrder: &inOrder) { vd throws(DeserializationError) in self.seatCategoryId = try vd.deserialize(UInt32.self) }
            if !inOrder {
                var field: Field?
                try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                    field = try keyDeserializer.deserialize(Field.self)
                } andValue: { valueDeserializer throws(DeserializationError) in
                    _ = try self.accept(field: field!, deserializer: &valueDeserializer)
                }
            }
            
            return try self.build()
        }
        
        @inline(__always)
        @_lifetime(self: copy self)
        mutating func accept(field: Field, deserializer valueDeserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Bool {
            switch field {
            case .amount: amount = try valueDeserializer.deserialize(UInt32.self)
            case .audienceSubCategoryId: audienceSubCategoryId = try valueDeserializer.deserialize(UInt32.self)
            case .seatCategoryId: seatCategoryId = try valueDeserializer.deserialize(UInt32.self)
            }
            return true
        }
        
        @inline(__always)
        func build() throws(DeserializationError) -> Catalog.Performance.Price {
            guard let amount, let audienceSubCategoryId, let seatCategoryId else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(amount: amount, audienceSubCategoryId: audienceSubCategoryId, seatCategoryId: seatCategoryId)

        }
    }

//    @_specialize(where D == JSONParserDeserializer)
//    @_specialize(where D == JSONPrimitiveDeserializer)
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        if D.self == JSONParserDeserializer.self {
            var parserDeserializer = deserializer as! JSONParserDeserializer
            let result = try deserialize(from: &parserDeserializer)
            deserializer = parserDeserializer as! D
            return result
        }
        
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var amount: UInt32?
            var audienceSubCategoryId: UInt32?
            var seatCategoryId: UInt32?
            
            var field: Field?
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .amount: amount = try valueDeserializer.deserialize(UInt32.self)
                case .audienceSubCategoryId: audienceSubCategoryId = try valueDeserializer.deserialize(UInt32.self)
                case .seatCategoryId: seatCategoryId = try valueDeserializer.deserialize(UInt32.self)
                }
            }
            guard let amount, let audienceSubCategoryId, let seatCategoryId else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(amount: amount, audienceSubCategoryId: audienceSubCategoryId, seatCategoryId: seatCategoryId)
        }
    }

    static func deserialize(from deserializer: inout JSONParserDeserializer) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var builder = JSONBuilder(structDeserializer: structDeserializer)
            return try builder.buildTryingExpectedOrder(using: &structDeserializer)
        }
    }

}
extension Catalog.Performance.Price: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary(elementCount: 3) { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.amount) { ve throws(SerializationError) in try ve.serialize(amount) }
            try dictSerializer.serialize(field: Field.audienceSubCategoryId) { ve throws(SerializationError) in try ve.serialize(audienceSubCategoryId) }
            try dictSerializer.serialize(field: Field.seatCategoryId) { ve throws(SerializationError) in try ve.serialize(seatCategoryId) }
        }
    }
}
