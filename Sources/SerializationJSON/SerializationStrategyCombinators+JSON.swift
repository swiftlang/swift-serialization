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

// MARK: - JSON conformances
//
// The combinators serialize and deserialize through the Common protocols; their JSON
// conformances are satisfied by those implementations.

extension LosslessStringSerializationStrategy: JSONSerializationStrategy, JSONDeserializationStrategy {}
extension PassthroughSerializationStrategy: JSONSerializationStrategy where Value: CommonSerializable & ~Copyable {}
extension PassthroughSerializationStrategy: JSONDeserializationStrategy where Value: CommonDeserializable & ~Copyable {}
extension ArrayElementSerializationStrategy: JSONSerializationStrategy where Element: CommonSerializationStrategy, Element.Value: Copyable {}
extension ArrayElementSerializationStrategy: JSONDeserializationStrategy where Element: CommonDeserializationStrategy, Element.Value: Copyable {}
extension DictionaryPairsSerializationStrategy: JSONSerializationStrategy where KeyStrategy: CommonSerializationStrategy, ValueStrategy: CommonSerializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {}
extension DictionaryPairsSerializationStrategy: JSONDeserializationStrategy where KeyStrategy: CommonDeserializationStrategy, ValueStrategy: CommonDeserializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {}
extension DictionarySerializationStrategy: JSONSerializationStrategy where KeyStrategy: CommonSerializationStrategy, ValueStrategy: CommonSerializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {}
extension DictionarySerializationStrategy: JSONDeserializationStrategy where KeyStrategy: CommonDeserializationStrategy, ValueStrategy: CommonDeserializationStrategy, KeyStrategy.Value: Hashable & Copyable, ValueStrategy.Value: Copyable {}

// MARK: - Convenience static members
//
// The JSON families accept the same component strategies as the Common ones.

extension JSONSerializationStrategy {
    /// Apply an inner strategy element-wise to an array.
    public static func array<S: CommonSerializationStrategy>(_ elementStrategy: S) -> ArrayElementSerializationStrategy<S> where Self == ArrayElementSerializationStrategy<S>, S.Value: Copyable {
        .init(elementStrategy)
    }

    /// Apply separate strategies to the keys and values of a sequence of pairs, as a dictionary.
    public static func dictionary<K: CommonSerializationStrategy, V: CommonSerializationStrategy>(key: K, value: V) -> DictionaryPairsSerializationStrategy<K, V> where Self == DictionaryPairsSerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Apply separate strategies to the keys and values of a `Dictionary`.
    public static func dictionary<K: CommonSerializationStrategy, V: CommonSerializationStrategy>(key: K, value: V) -> DictionarySerializationStrategy<K, V> where Self == DictionarySerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Use the value's own `CommonSerializable` conformance (the identity/passthrough strategy).
    public static func passthrough<T: CommonSerializable & ~Copyable>() -> PassthroughSerializationStrategy<T> where Self == PassthroughSerializationStrategy<T> {
        .init()
    }

    /// Use the value's `LosslessStringConvertible` conformance, represented as a string.
    public static func losslessStringConversion<T: LosslessStringConvertible>() -> LosslessStringSerializationStrategy<T> where Self == LosslessStringSerializationStrategy<T> {
        .init()
    }
}

extension JSONDeserializationStrategy {
    /// Apply an inner strategy element-wise to an array.
    public static func array<S: CommonDeserializationStrategy>(_ elementStrategy: S) -> ArrayElementSerializationStrategy<S> where Self == ArrayElementSerializationStrategy<S>, S.Value: Copyable {
        .init(elementStrategy)
    }

    /// Apply separate strategies to the keys and values of a sequence of pairs, as a dictionary.
    public static func dictionary<K: CommonDeserializationStrategy, V: CommonDeserializationStrategy>(key: K, value: V) -> DictionaryPairsSerializationStrategy<K, V> where Self == DictionaryPairsSerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Apply separate strategies to the keys and values of a `Dictionary`.
    public static func dictionary<K: CommonDeserializationStrategy, V: CommonDeserializationStrategy>(key: K, value: V) -> DictionarySerializationStrategy<K, V> where Self == DictionarySerializationStrategy<K, V>, K.Value: Hashable & Copyable, V.Value: Copyable {
        .init(key: key, value: value)
    }

    /// Use the value's own `CommonDeserializable` conformance (the identity/passthrough strategy).
    public static func passthrough<T: CommonDeserializable & ~Copyable>() -> PassthroughSerializationStrategy<T> where Self == PassthroughSerializationStrategy<T> {
        .init()
    }

    /// Use the value's `LosslessStringConvertible` conformance, represented as a string.
    public static func losslessStringConversion<T: LosslessStringConvertible>() -> LosslessStringSerializationStrategy<T> where Self == LosslessStringSerializationStrategy<T> {
        .init()
    }
}
