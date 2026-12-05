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

// MARK: - CoordinateFormat

extension CoordinateFormat: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> CoordinateFormat {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var features: [CoordinateFeature]?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .features: features = try valueDeserializer.deserialize([CoordinateFeature].self)
                default: break
                }
            }
            guard let features else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(features: features)
        }
    }
}

extension CoordinateFormat: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.features, value: features)
        }
    }
}

extension CoordinateFormat.Field: SerializationField {
}

// MARK: - CoordinateFeature

extension CoordinateFormat.CoordinateFeature: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var geometry: CoordinateFormat.CoordinateGeometry?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .geometry: geometry = try valueDeserializer.deserialize(CoordinateFormat.CoordinateGeometry.self)
                default: break
                }
            }
            guard let geometry else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return .init(geometry: geometry)
        }
    }
}

extension CoordinateFormat.CoordinateFeature: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.geometry, value: geometry)
        }
    }
}

extension CoordinateFormat.CoordinateFeature.Field: SerializationField {
}

// MARK: - CoordinateGeometry

extension CoordinateFormat.CoordinateGeometry: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var coordinates: CoordinateFormat.CoordinateDescription?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .coordinates: coordinates = try valueDeserializer.deserialize(CoordinateFormat.CoordinateDescription.self)
                default: break
                }
            }
            guard let coordinates else {
                fatalError("Missing required fields")
            }
            return .init(coordinates: coordinates)
        }
    }
}

extension CoordinateFormat.CoordinateGeometry: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.coordinates, value: coordinates)
        }
    }
}

extension CoordinateFormat.CoordinateGeometry.Field: SerializationField {
}

// MARK: - CoordinateDescription

extension CoordinateFormat.CoordinateDescription: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        let coordinateLists = try deserializer.deserialize([[Coordinate]].self)
        return .init(coordinateLists: coordinateLists)
    }
}

extension CoordinateFormat.CoordinateDescription: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try coordinateLists.serialize(to: &serializer)
    }
}

// MARK: - Coordinate

extension CoordinateFormat.CoordinateDescription.Coordinate: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        var lat: Double?
        var long: Double?
        
        try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
            lat = try arrayDeserializer.deserializeNext { valueDeserializer throws(DeserializationError) in
                try valueDeserializer.deserialize(Double.self)
            }
            long = try arrayDeserializer.deserializeNext { valueDeserializer throws(DeserializationError) in
                try valueDeserializer.deserialize(Double.self)
            }
        }
        
        guard let lat, let long else {
            throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
        }
        return .init(lat: lat, long: long)
    }
}

extension CoordinateFormat.CoordinateDescription.Coordinate: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 2) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(lat)
            try arraySerializer.serialize(long)
        }
    }
}
