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

struct CoordinateFormat : Codable, Equatable {
    struct CoordinateDescription : Codable, Equatable {
        struct Coordinate : Codable, Equatable {
            let lat : Double
            let long : Double
            init(lat: Double, long: Double) {
                self.lat = lat
                self.long = long
            }

            init(from decoder: Decoder) throws {
                var container = try decoder.unkeyedContainer()
                lat = try container.decode(Double.self)
                long = try container.decode(Double.self)
            }

            func encode(to encoder: Encoder) throws {
                var container = encoder.unkeyedContainer()
                try container.encode(lat)
                try container.encode(long)
            }
        }

        let coordinateLists : [[Coordinate]]
        init(coordinateLists: [[Coordinate]]) {
            self.coordinateLists = coordinateLists
        }

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var result = [[Coordinate]]()
            while !container.isAtEnd {
                try result.append(container.decode([Coordinate].self))
            }
            self.coordinateLists = result
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.unkeyedContainer()
            for coordinateList in coordinateLists {
                try container.encode(coordinateList)
            }
        }
    }
    struct CoordinateGeometry : Codable, Equatable {
        let coordinates: CoordinateDescription
        init(coordinates: CoordinateDescription) {
            self.coordinates = coordinates
        }
    }
    struct CoordinateFeature : Codable, Equatable {
        let geometry : CoordinateGeometry
        init(geometry: CoordinateGeometry) {
            self.geometry = geometry
        }
    }

    let features : [CoordinateFeature]
    init(features: [CoordinateFeature]) {
        self.features = features
    }
}

extension CoordinateFormat: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case features
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .features: "features"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "features" : .features
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var features: [CoordinateFeature]? = nil
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .features: features = try valueDeserializer.deserialize([CoordinateFeature].self)
                default: return
                }
            }
            guard let features else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(features: features)
        }
    }
}

extension CoordinateFormat: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.features) { valueSerializer throws(SerializationError) in
                try valueSerializer.serialize(features)
            }
        }
    }
}

extension CoordinateFormat.CoordinateFeature: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case geometry
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .geometry: "geometry"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "geometry" : .geometry
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var geometry: CoordinateFormat.CoordinateGeometry? = nil
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .geometry: geometry = try valueDeserializer.deserialize(CoordinateFormat.CoordinateGeometry.self)
                default: return
                }
            }
            guard let geometry else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(geometry: geometry)
        }
    }
}

extension CoordinateFormat.CoordinateFeature: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.geometry) { valueSerializer throws(SerializationError) in
                try valueSerializer.serialize(geometry)
            }
        }
    }
}

extension CoordinateFormat.CoordinateGeometry: JSONDeserializable {
    enum Field: Int, JSONOptimizedSerializationField, JSONOptimizedDeserializationField {
        case coordinates
        case unknown
        
        var staticString: StaticString {
            switch self {
            case .coordinates: "coordinates"
            case .unknown: "unknown"
            }
        }
        
        static func field(for key: UTF8Span) -> Self {
            switch UTF8SpanComparator(key) {
            case "coordinates" : .coordinates
            default: .unknown
            }
        }
    }
    
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var coordinates: CoordinateFormat.CoordinateDescription? = nil
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { fieldDeserializer throws(DeserializationError) in
                field = try fieldDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .coordinates: coordinates = try valueDeserializer.deserialize(CoordinateFormat.CoordinateDescription.self)
                default: return
                }
            }
            guard let coordinates else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(coordinates: coordinates)
        }
    }
}

extension CoordinateFormat.CoordinateGeometry: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeDictionary { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(field: Field.coordinates) { valueSerializer throws(SerializationError) in
                try valueSerializer.serialize(coordinates)
            }
        }
    }
}

extension CoordinateFormat.CoordinateDescription: JSONDeserializable {
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        let coordinateLists = try deserializer.deserialize([[Coordinate]].self)
        return .init(coordinateLists: coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: JSONDeserializable {
    static func deserialize<D: JSONDeserializerProtocol & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        let coords = try deserializer.deserialize(InlineArray<2, Double>.self)
        return .init(lat: coords[0], long: coords[1])
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: JSONSerializable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 2) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(lat)
            try arraySerializer.serialize(long)
        }
    }
}




