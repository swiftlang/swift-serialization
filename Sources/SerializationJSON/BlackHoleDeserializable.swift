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


@frozen
@usableFromInline
enum BlackHoleDeserializable {
    case blackhole
}

extension BlackHoleDeserializable: JSONDeserializable {
    @usableFromInline
    static func deserialize<D>(from deserializer: inout D) throws(DeserializationError) -> BlackHoleDeserializable where D : JSONDeserializerProtocol, D : ~Escapable {
        try deserializer.deserializeAny(BlackHoleVisitor())
    }
}

@frozen
@usableFromInline
struct BlackHoleVisitor: JSONDeserializationVisitor {
    @usableFromInline
    typealias DeserializedValue = BlackHoleDeserializable
        
    @usableFromInline
    func visit(deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        try deserializer.deserializeEachField { _ in
            // Do nothing.
        } andValue: { valueDeserializer throws(DeserializationError) in
            _ = try valueDeserializer.deserialize(BlackHoleDeserializable.self)
        }
        
        return .blackhole
    }
    
    @usableFromInline
    func visit(deserializer: inout some JSONArrayDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        try deserializer.deserializeEachElement { valueDeserializer throws(DeserializationError) in
            _ = try valueDeserializer.deserialize(BlackHoleDeserializable.self)
        }
        
        return .blackhole
    }
    
    @inlinable func visit<T: FixedWidthInteger>(_ integer: T) throws(DeserializationError) -> BlackHoleDeserializable { .blackhole }
    @inlinable func visit<T: BinaryFloatingPoint>(_ number: T) throws(DeserializationError) -> BlackHoleDeserializable { .blackhole }
    
    @usableFromInline
    var prefersArbitraryPrecisionNumbers: Bool { true }
    
    @usableFromInline
    func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> DeserializedValue {
        .blackhole
    }
    
    @usableFromInline
    func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> DeserializedValue {
        .blackhole
    }
    
    @inlinable func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> BlackHoleDeserializable { .blackhole }
    @inlinable func visitString(_ string: String) throws(DeserializationError) -> BlackHoleDeserializable { .blackhole }
    
    @inlinable
    func visit(_ bool: Bool) throws(DeserializationError) -> BlackHoleDeserializable {
        .blackhole
    }
    
    @inlinable
    func visitNone() throws(DeserializationError) -> BlackHoleDeserializable {
        .blackhole
    }
}
