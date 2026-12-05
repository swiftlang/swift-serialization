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

/// A strategy for deserializing a value from a format-agnostic `CommonDeserializer`.
///
/// When a property is annotated with `@DeserializeBy` or `@SerializeBy`, the
/// macro-generated deserialization code delegates to the strategy's `deserialize(from:)`
/// method instead of using the type's default `CommonDeserializable` conformance.
///
/// Conforming types receive the deserializer directly and can call any of its
/// methods — deserialize primitives, structs, arrays, visit raw bytes, etc.
///
///     @SerializeBy(.losslessStringConversion)
///     let port: UInt16  // deserialized from "8080" instead of 8080
public protocol CommonDeserializationStrategy {
    associatedtype Value: ~Copyable
    func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Value
}

/// A strategy for serializing a value into a format-agnostic `CommonSerializer`.
///
/// When a property is annotated with `@SerializeBy` or `@SerializeBy`, the
/// macro-generated serialization code delegates to the strategy's `serialize(_:to:)`
/// method instead of using the type's default `CommonSerializable` conformance.
///
/// Conforming types receive the serializer directly and can call any of its
/// methods — serialize primitives, strings, bytes, structs, etc.
public protocol CommonSerializationStrategy {
    associatedtype Value: ~Copyable
    func serialize(_ value: borrowing Value, to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError)
}

// MARK: - Extension methods for macro-generated code

extension CommonDeserializer where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    public mutating func deserialize<S: CommonDeserializationStrategy>(using strategy: S) throws(DeserializationError) -> S.Value {
        try strategy.deserialize(from: &self)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    public mutating func deserialize<S: CommonDeserializationStrategy>(_: S.Value.Type, using strategy: S) throws(DeserializationError) -> S.Value {
        try strategy.deserialize(from: &self)
    }
}

extension CommonSerializer where Self: ~Copyable & ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public mutating func serialize<S: CommonSerializationStrategy>(_ value: borrowing S.Value, using strategy: S) throws(SerializationError) {
        try strategy.serialize(value, to: &self)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    public mutating func serialize<S: CommonSerializationStrategy>(_ value: borrowing S.Value, as: S.Value.Type, using strategy: S) throws(SerializationError) {
        try strategy.serialize(value, to: &self)
    }
}
