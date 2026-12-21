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

// JSON object keys are always strings. A key deserializer reads a key as a string, or reads an integer from the key's
// text, so that `[Int: Value]` round-trips through `{"1": …}`. Any other kind of value is unsupported as a key.

/// Parses an integer from a dictionary key's text: an optional sign, then decimal digits.
@usableFromInline
internal struct _IntegerKeyVisitor<T: FixedWidthInteger>: DeserializationStringVisitor {
    @usableFromInline
    typealias DeserializedValue = T

    @usableFromInline
    init() {}

    @inlinable
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> T {
        // The standard library rejects empty text, a lone sign, non-digits and overflow, and accepts `T.min`.
        guard let value = T(String(copying: buffer), radix: 10) else {
            throw .dataCorrupted(message: "String '\(String(copying: buffer))' cannot be converted to \(T.self) key")
        }
        return value
    }
}

extension JSONParserDeserializer {
    /// Deserializes a JSON object key, which is always a string. It reads the key as a string, or an integer from the
    /// key's text. Anything else is unsupported.
    // Frozen only so its conformances are fragile (clients can devirtualize and specialize through them). Its one
    // stored property is the non-frozen core, so this commits to nothing about its state.
    @frozen public struct KeyDeserializer: CommonDeserializer, ~Copyable, ~Escapable {
        public typealias StructDeserializer = JSONParserDeserializer.StructDeserializer
        public typealias DictionaryDeserializer = JSONParserDeserializer.DictionaryDeserializer
        public typealias ArrayDeserializer = JSONParserDeserializer.ArrayDeserializer
        public typealias FieldDeserializer = JSONParserDeserializer.FieldDeserializer

        var _core: _KeyDeserializerCore

        @_lifetime(copy inner)
        internal init(inner: consuming JSONParserDeserializer) {
            _core = _KeyDeserializerCore(inner: inner)
        }

        public var structurePath: StructurePath {
            _core.inner.structurePath
        }

        public consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
            try _core.inner.deserialize(String.self)
        }

        @_lifetime(copy self)
        public consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
            try _core.inner.deserializeString(visitor)
        }

        @usableFromInline
        internal consuming func deserializeInteger<T: FixedWidthInteger>(_: T.Type) throws(DeserializationError) -> T {
            try _core.inner.deserializeString(_IntegerKeyVisitor<T>())
        }

        @inlinable public consuming func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128 { try deserializeInteger(type) }

        /// A key is never null.
        @inlinable
        @_lifetime(self: copy self)
        public mutating func deserializeNil() throws(DeserializationError) -> Bool {
            false
        }

        public consuming func skip() throws(DeserializationError) {
            try _core.inner.skip()
        }

        public var supportsDeserializeAny: Bool { true }

        /// Visits the key as a string.
        @_lifetime(copy self)
        public consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
            try _core.inner.deserializeAny(visitor)
        }
    }
}

extension JSONParserDeserializer {
    // The non-frozen core of `JSONParserDeserializer.KeyDeserializer`. Its contents can change freely between versions.
    @usableFromInline struct _KeyDeserializerCore: ~Copyable, ~Escapable {
        // Positioned at the key's opening quote.
        var inner: JSONParserDeserializer

        @_lifetime(copy inner)
        init(inner: consuming JSONParserDeserializer) {
            self.inner = inner
        }
    }
}

extension JSONPrimitiveDeserializer {
    /// Deserializes a JSON object key, which is always a string. It reads the key as a string, or an integer from the
    /// key's text. Anything else is unsupported.
    // Frozen only so its conformances are fragile (clients can devirtualize and specialize through them). Its one
    // stored property is the non-frozen core, so this commits to nothing about its state.
    @frozen public struct KeyDeserializer: CommonDeserializer {
        public typealias StructDeserializer = JSONPrimitiveDeserializer.StructDeserializer
        public typealias DictionaryDeserializer = JSONPrimitiveDeserializer.DictionaryDeserializer
        public typealias ArrayDeserializer = JSONPrimitiveDeserializer.ArrayDeserializer
        public typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer

        // The state lives in the core; these accessors keep the old names.
        var _core: _PrimitiveKeyDeserializerCore

        @usableFromInline
        internal var key: String { _core.key }

        public var structurePath: StructurePath { _core.structurePath }

        internal init(key: String, structurePath: StructurePath) {
            self._core = _PrimitiveKeyDeserializerCore(key: key, structurePath: structurePath)
        }

        @inlinable
        public consuming func deserialize(_: String.Type) throws(DeserializationError) -> String {
            key
        }

        @inlinable
        @_lifetime(immortal)
        public consuming func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
            try visitor.visitString(key)
        }

        @inlinable
        internal func deserializeInteger<T: FixedWidthInteger>(_: T.Type) throws(DeserializationError) -> T {
            try _IntegerKeyVisitor<T>().visitString(key)
        }

        @inlinable public consuming func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64 { try deserializeInteger(type) }
        @inlinable public consuming func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128 { try deserializeInteger(type) }

        /// A key is never null.
        @inlinable
        public mutating func deserializeNil() throws(DeserializationError) -> Bool {
            false
        }

        @inlinable
        public consuming func skip() throws(DeserializationError) {}

        public var supportsDeserializeAny: Bool { true }

        /// Visits the key as a string.
        @_lifetime(immortal)
        public consuming func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
            try visitor.visitString(key)
        }
    }
}

// The non-frozen core of `JSONPrimitiveDeserializer.KeyDeserializer`. Its contents can change freely between versions.
@usableFromInline struct _PrimitiveKeyDeserializerCore {
    let key: String
    let structurePath: StructurePath

    init(key: String, structurePath: StructurePath) {
        self.key = key
        self.structurePath = structurePath
    }
}
