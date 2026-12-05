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

// MARK: - Catalog

extension Catalog: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Catalog {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var areaNames: [String:String]?
            var audienceSubCategoryNames: [String:String]?
            var blockNames: [String:String]?
            var events: [String:Event]?
            var performances: [Performance]?
            var seatCategoryNames: [String:String]?
            var subTopicNames: [String:String]?
            var subjectNames: [String:String]?
            var topicNames: [String:String]?
            var topicSubTopics: [String:[UInt64]]?
            var venueNames: [String:String]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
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
            guard let areaNames, let audienceSubCategoryNames, let blockNames, let events, let performances,
                  let seatCategoryNames, let subTopicNames, let subjectNames, let topicNames,
                  let topicSubTopics, let venueNames else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(areaNames: areaNames, audienceSubCategoryNames: audienceSubCategoryNames,
                        blockNames: blockNames, events: events, performances: performances,
                        seatCategoryNames: seatCategoryNames, subTopicNames: subTopicNames,
                        subjectNames: subjectNames, topicNames: topicNames,
                        topicSubTopics: topicSubTopics, venueNames: venueNames)
        }
    }
}

extension Catalog: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 11) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.areaNames, value: areaNames)
            try structSerializer.serialize(field: Field.audienceSubCategoryNames, value: audienceSubCategoryNames)
            try structSerializer.serialize(field: Field.blockNames, value: blockNames)
            try structSerializer.serialize(field: Field.events, value: events)
            try structSerializer.serialize(field: Field.performances, value: performances)
            try structSerializer.serialize(field: Field.seatCategoryNames, value: seatCategoryNames)
            try structSerializer.serialize(field: Field.subTopicNames, value: subTopicNames)
            try structSerializer.serialize(field: Field.subjectNames, value: subjectNames)
            try structSerializer.serialize(field: Field.topicNames, value: topicNames)
            try structSerializer.serialize(field: Field.topicSubTopics, value: topicSubTopics)
            try structSerializer.serialize(field: Field.venueNames, value: venueNames)
        }
    }
}

// MARK: - Event

extension Catalog.Event: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var description: String?
            var id: UInt64?
            var logo: String?
            var name: String?
            var subTopicIds: [UInt64]?
            var subjectCode: String?
            var subtitle: String?
            var topicIDs: [UInt64]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .description: description = try valueDeserializer.deserialize(String?.self)
                case .id: id = try valueDeserializer.deserialize(UInt64.self)
                case .logo: logo = try valueDeserializer.deserialize(String?.self)
                case .name: name = try valueDeserializer.deserialize(String?.self)
                case .subTopicIds: subTopicIds = try valueDeserializer.deserialize([UInt64].self)
                case .subjectCode: subjectCode = try valueDeserializer.deserialize(String?.self)
                case .subtitle: subtitle = try valueDeserializer.deserialize(String?.self)
                case .topicIds: topicIDs = try valueDeserializer.deserialize([UInt64]?.self)
                }
            }
            guard let id, let subTopicIds else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(description: description, id: id, logo: logo, name: name,
                        subTopicIds: subTopicIds, subjectCode: subjectCode,
                        subtitle: subtitle, topicIDs: topicIDs)
        }
    }
}

extension Catalog.Event: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 8) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.description, value: description)
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.logo, value: logo)
            try structSerializer.serialize(field: Field.name, value: name)
            try structSerializer.serialize(field: Field.subTopicIds, value: subTopicIds)
            try structSerializer.serialize(field: Field.subjectCode, value: subjectCode)
            try structSerializer.serialize(field: Field.subtitle, value: subtitle)
            try structSerializer.serialize(field: Field.topicIds, value: topicIDs)
        }
    }
}

extension Catalog.Event.Field: SerializationField {
}

// MARK: - Performance

extension Catalog.Performance: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var eventId: UInt64?
            var id: UInt64?
            var logo: String?
            var name: String?
            var prices: [Price]?
            var seatCategories: [SeatCategory]?
            var seatMapImage: String?
            var start: UInt64?
            var venueCode: String?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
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
            return .init(eventId: eventId, id: id, logo: logo, name: name,
                        prices: prices, seatCategories: seatCategories,
                        seatMapImage: seatMapImage, start: start, venueCode: venueCode)
        }
    }
}

extension Catalog.Performance: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 9) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.eventId, value: eventId)
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.logo, value: logo)
            try structSerializer.serialize(field: Field.name, value: name)
            try structSerializer.serialize(field: Field.prices, value: prices)
            try structSerializer.serialize(field: Field.seatCategories, value: seatCategories)
            try structSerializer.serialize(field: Field.seatMapImage, value: seatMapImage)
            try structSerializer.serialize(field: Field.start, value: start)
            try structSerializer.serialize(field: Field.venueCode, value: venueCode)
        }
    }
}

extension Catalog.Performance.Field: SerializationField {
}

// MARK: - SeatCategory

extension Catalog.Performance.SeatCategory: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var seatCategoryId: UInt64?
            var areas: [Catalog.Performance.SeatArea]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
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

extension Catalog.Performance.SeatCategory: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.seatCategoryId, value: seatCategoryId)
            try structSerializer.serialize(field: Field.areas, value: areas)
        }
    }
}

extension Catalog.Performance.SeatCategory.Field: SerializationField {
}

// MARK: - SeatArea

extension Catalog.Performance.SeatArea: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var areaId: UInt64?
            var blockIds: [UInt64]?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .areaId: areaId = try valueDeserializer.deserialize(UInt64.self)
                case .blockIds: blockIds = try valueDeserializer.deserialize([UInt64].self)
                default: break
                }
            }
            guard let areaId, let blockIds else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(areaId: areaId, blockIds: blockIds)
        }
    }
}

extension Catalog.Performance.SeatArea: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.areaId, value: areaId)
            try structSerializer.serialize(field: Field.blockIds, value: blockIds)
        }
    }
}

extension Catalog.Performance.SeatArea.Field: SerializationField {
}

// MARK: - Price

extension Catalog.Performance.Price: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var amount: UInt32?
            var audienceSubCategoryId: UInt32?
            var seatCategoryId: UInt32?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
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
            return .init(amount: amount, audienceSubCategoryId: audienceSubCategoryId,
                        seatCategoryId: seatCategoryId)
        }
    }
}

extension Catalog.Performance.Price: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 3) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.amount, value: amount)
            try structSerializer.serialize(field: Field.audienceSubCategoryId, value: audienceSubCategoryId)
            try structSerializer.serialize(field: Field.seatCategoryId, value: seatCategoryId)
        }
    }
}

extension Catalog.Performance.Price.Field: SerializationField {
}
