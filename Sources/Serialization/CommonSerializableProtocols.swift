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


/// A type that can serialize itself into an external representation based on "common" data types.
public protocol CommonSerializable: ~Copyable {
    /// Serializes this value into the given serializer.
    ///
    // TODO: Make sure this is true for the existing serializers.
    /// If the value does not actually serialize anything, `serializer` will serialize an empty
    /// dictionary in its place.
    ///
    /// This function throws(SerializationError) an error if any values are invalid for the given
    /// serializer's format.
    ///
    /// - Parameter serializer: The serializer to write data to.
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError)
}

public protocol CommonSerializableWithContext: ~Copyable {
    associatedtype CommonSerializationContext: ~Copyable & ~Escapable
    @_lifetime(serializer: copy serializer)
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable, context: inout CommonSerializationContext) throws(SerializationError)
}

// Convenience for Copyable contexts - allows static member syntax
extension CommonSerializableWithContext where Self: ~Copyable, CommonSerializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(serializer: copy serializer)
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable, context: CommonSerializationContext) throws(SerializationError) {
        var mutableContext = context
        try self.serialize(to: &serializer, context: &mutableContext)
    }
}

/// A type that can serialize values based on "common" data types into a native format
/// for external representation.
public protocol CommonSerializer: ~Copyable, ~Escapable {
    
    /// The concrete type used by this serializer to serialize array values.
    associatedtype ArraySerializer: CommonArraySerializer & ~Copyable & ~Escapable
    
    /// The concrete type used by this serializer to serialize dictionary values.
    associatedtype DictionarySerializer: CommonDictionarySerializer & ~Copyable & ~Escapable
    
    /// The concrete type used by this serializer to serialize struct values.
    associatedtype StructSerializer: CommonStructSerializer & ~Copyable & ~Escapable
    
    // TODO: This overload is a workaround for the inability for serializers to dynamically cast to particular Copyable types. It has a default implementation that calls into the normal ~Copyable path.
    @_lifetime(self: copy self)
    mutating func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError)
    
    /// Serializes a nil value.
    ///
    /// - throws: TBD
    mutating func serializeNil() throws(SerializationError)
    
    /// Serializes a boolean value.
    ///
    /// - parameter value: The boolean to serialize.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serialize(_ bool: Bool) throws(SerializationError)
    
    /// Serializes a integer value.
    ///
    /// - parameter value: The integer to serialize.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int) throws(SerializationError)
    
    // TODO: etc.
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int8) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int16) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int32) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int64) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int128) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt8) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt16) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt32) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt64) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt128) throws(SerializationError)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Float) throws(SerializationError)
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Serializes a half-precision value. The default implementation serializes it as a `Float`.
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Float16) throws(SerializationError)
#endif
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Double) throws(SerializationError)
    
    /// Serializes a string value.
    ///
    /// The default implementation calls `serialize(_:UTF8Span)`.
    ///
    /// - parameter string: The string to serialize..
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeString(_ string: String) throws(SerializationError)
    
    /// Serializes `UTF8Span` as a string.
    ///
    /// - parameter span: The span to serialize.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeString(_ span: UTF8Span) throws(SerializationError)
    
    /// Serializes an sequence of `UInt8`s as bytes, in whatever representation
    /// is best for the format implemented by the serializer.
    ///
    /// This function has a default implementation that calls `serializeArray` and then calls
    /// `ArraySerializer.serialize()`inside the closure for each element in the sequence.
    ///
    /// - parameter bytes: The sequence of bytes to serialize.
    /// - parameter byteCount: A hint indicating the exact number of bytes
    /// in the sequence. A non-nil value should always be passed if and only if the exact number
    /// is known. Some serialization formats serialize this in advance of a byte sequence,
    /// so providing an incorrect value may result in undefined behavior, including potential
    /// data corruption in the resulting payload. Providing no value may result in the data
    /// being copied first before serialization.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeBytes(_ bytes: some Sequence<UInt8>, count: Int?) throws(SerializationError)
    
    /// Serializes a `RawSpan`as bytes, in whatever representation
    /// is best for the format implemented by the serializer.
    ///
    /// - parameter span: The span of bytes to serialize..
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeBytes(_ span: RawSpan) throws(SerializationError)

    /// Serializes bytes generated directly into the serializer's output.
    ///
    /// The default implementation stages the bytes in a temporary buffer and calls
    /// `serializeBytes(_: RawSpan)`.
    ///
    /// - parameter capacity: An upper bound on the number of bytes `body` appends. The
    /// bytes serialized are those in the span when `body` returns.
    /// - parameter body: A closure that appends at most `capacity` bytes to the span.
    /// - throws: `SerializationError` if `body` throws or the serializer does not support bytes.
    @_lifetime(self: copy self)
    mutating func serializeBytes(capacity: Int, initializingWith body: (inout OutputRawSpan) throws(SerializationError) -> Void) throws(SerializationError)

    /// Serializes a struct's fields.
    ///
    /// - parameter count: A hint indicating the exact number of struct fields that will be
    /// serialized. A non-nil value should always be passed if and only if the exact number is
    /// known. Some serialization formats serialize this in advance of the struct contents, so
    /// providing an incorrect value may result in undefined behavior, including potential data
    /// corruption in the resulting payload. Providing no value may result in the struct values copied first before serialization.
    /// - parameter closure: A closure in which the struct's fields are serialized.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeStructFields(count: Int?, _ closure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError)

    /// Serializes a dictionary of keys and values.
    ///
    /// Because serializers are encouraged to serialize values immediately, the order in which
    /// dictionary key-value pairs is important and will often have a direct impact on the resulting
    /// serialized data. For example, if you desire a particular ordering of keys in the output, the
    /// closure passed to this function should serialize the key-value pairs in that order.
    ///
    /// - parameter elementCount: A hint indicating the exact number of key-value
    /// pairs in the dictionary. A non-nil value should always be passed if and only if the exact
    /// number is known. Some serialization formats serialize this in advance of the dictionary
    /// contents, so providing an incorrect value may result in undefined behavior, including
    /// potential data corruption in the resulting payload. Providing no value may result in the
    /// dictionary contents being copied first before serialization.
    /// - parameter closure: A closure in which the dictionary's contents are serialized.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeDictionary(elementCount: Int?, _ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    /// Serializes a dictionary of keys and values.
    ///
    /// The default implementation calls `self.serializeDictionary` with the dictionary's
    /// element cout and serializes key-value pairs in an unpredicable order.
    ///
    /// - parameter dictionary: The dictionary to serialize
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeDictionary<Key: StructureKeyRepresentable, Value: CommonSerializable>(_ dictionary: [Key:Value]) throws(SerializationError)
        
    /// Serializes an array of values.
    ///
    /// - parameter elementCount: A hint indicating the exact number of elements
    /// in the array. A non-nil value should always be passed if and only if the exact number
    /// is known. Some serialization formats serialize this in advance of the array contents,
    /// so providing an incorrect value may result in undefined behavior, including potential
    /// data corruption in the resulting payload. Providing no value may result in the array
    /// contents being copied first before serialization.
    /// - parameter closure: A closure in which the array's contents are serialized in
    /// order.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeArray(elementCount: Int?, _ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    /// Serializes an array of values.
    ///
    /// - parameter elementCount: A hint indicating the exact number of elements
    /// in the array. A non-nil value should always be passed if and only if the exact number
    /// is known. Some serialization formats serialize this in advance of the array contents,
    /// so providing an incorrect value may result in undefined behavior, including potential
    /// data corruption in the resulting payload. Providing no value may result in the array
    /// contents being copied first before serialization.
    /// - parameter closure: A closure in which the array's contents are serialized in
    /// order.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeArray<Element: CommonSerializable>(_ array: [Element]) throws(SerializationError)
    
    /// Serializes an enum case with no associated values.
    ///
    /// This function has an inlinable default implementation that calls through to
    /// `serializeEnumCase(field.key)`. This is more convenient for the caller and
    /// also enables the optimizer to eliminate the `switch` statement that usually exists
    /// inside the `SerializationField.key` property's implementation.
    ///
    /// This is typically used for `enum` types that are not `RawRepresentable`,
    /// but also have no associated values. The standardized representation of these
    /// is dictionary whose key identifies the case, and whose value is an empty dictionary.
    ///
    /// - parameter name: The name of the enum case.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ field: some SerializationField) throws(SerializationError)
    
    /// Serializes an enum case with no associated values.
    ///
    /// This is typically used for `enum` types that are not `RawRepresentable`,
    /// but also have no associated values. The standardized representation of these
    /// is dictionary whose key identifies the case, and whose value is an empty dictionary.
    ///
    /// Some serialization formats do not serialize string-based names for enums, so calling this
    /// function directly is typically discouraged without some knowledge about what serialization
    /// format is being used.
    ///
    /// - parameter name: The name of the enum case.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: UTF8Span) throws(SerializationError)
        
    /// Serializes an enum case with associated values.
    ///
    /// This function has an inlinable default implementation that calls through to the variant
    /// of this function that takes a `String`, passing `SerializationField.key`.
    /// This is more convenient for the caller and also enables the optimizer to eliminate the
    /// `switch` statement that usually exists inside the `SerializationField.key` property's
    /// implementation.
    ///
    /// This is typically used for `enum` types that have associated values.
    /// The standardized representation of these is a struct whose field identifies the case,
    /// and whose value is a struct containing the associated values. If the serialization format
    /// uses strings, the associated are values keyed by label names, if any or `"_0"`, `"_1"`,
    /// etc. for any values that have no explicit label.
    ///
    /// - parameter field: The field of the enum case.
    /// - parameter associatedValueCount: The number of associated values
    /// that will be serialized. Some serialization formats serialize this in advance of the struct
    /// contents; providing an incorrect value may result in undefined behavior, including potential
    /// data corruption in the resulting payload.
    /// - parameter closure: A closure in which the associated values are serialized in order.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ field: some SerializationField, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    /// Serializes an enum case with associated values.
    ///
    /// This is typically used for `enum` types that have associated values.
    /// The standardized representation of these is a struct whose key identifies the case,
    /// and whose value is a struct containing the associated values. If the serialization format
    /// uses strings, the associated are values keyed by label names, if any or `"_0"`, `"_1"`,
    /// etc. for any values that have no explicit label.
    ///
    /// Some serialization formats do not serialize string-based names for enums or, so calling this
    /// function directly is typically discouraged without some knowledge about what serialization
    /// format is being used.
    ///
    /// - parameter name: The name of the enum case.
    /// - parameter associatedValueCount: The number of associated values
    /// that will be serialized. Some serialization formats serialize this in advance of the struct
    /// contents; providing an incorrect value may result in undefined behavior, including potential
    /// data corruption in the resulting payload.
    /// - parameter closure: A closure in which the associated values are serialized in order.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: UTF8Span, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError)
        
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    mutating func serialize(_ value: some Encodable) throws(SerializationError)
#endif
    
    var structurePath: StructurePath { get }
}

public extension CommonSerializer where Self: ~Copyable & ~Escapable {
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Float16) throws(SerializationError) {
        try serialize(Float(value))
    }
#endif

    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeBytes(_ bytes: some Sequence<UInt8>, count: Int?) throws(SerializationError) {
        try serializeArray(elementCount: count) { arraySerializer throws(SerializationError) in
            for byte in bytes {
                try arraySerializer.serialize(byte)
            }
        }
    }
    
    @_lifetime(self: copy self)
    mutating func serializeBytes(capacity: Int, initializingWith body: (inout OutputRawSpan) throws(SerializationError) -> Void) throws(SerializationError) {
        precondition(capacity >= 0, "Negative capacity")
        try withTemporaryAllocation(byteCount: capacity, alignment: 1) { (output: inout OutputRawSpan) throws(SerializationError) in
            try body(&output)
            try self.serializeBytes(output.bytes)
        }
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeDictionary<Key: StructureKeyRepresentable, Value: CommonSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) {
        try serializeDictionary(elementCount: dictionary.count) { dictSerializer throws(SerializationError) in
            for (key, value) in dictionary {
                try key.withSerializationStringUTF8Span { keySpan throws(SerializationError) in
                    try dictSerializer.serialize(key: keySpan, value: value)
                }
            }
        }
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeArray<Element: CommonSerializable>(_ array: [Element]) throws(SerializationError) {
        try serializeArray(elementCount: array.count) { arraySerializer throws(SerializationError) in
            for element in array {
                try arraySerializer.serialize(element)
            }
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ field: some SerializationField) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serializeEnumCase(span)
        }
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: String) throws(SerializationError) {
        // TODO: watchOS 32-bit
        try self.serializeEnumCase(name.utf8Span)
    }

    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: StaticString) throws(SerializationError) {
        if name.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: name.utf8Start, count: name.utf8CodeUnitCount), isKnownASCII: false)
            try self.serializeEnumCase(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            try self.serializeEnumCase(String(name.unicodeScalar).utf8Span)
#endif
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ field: some SerializationField, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serializeEnumCase(span, associatedValueCount: associatedValueCount, associatedValueClosure)
        }
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: String, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        // TODO: watchOS 32-bit
        try self.serializeEnumCase(name.utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: StaticString, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        if name.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: name.utf8Start, count: name.utf8CodeUnitCount), isKnownASCII: false)
            try self.serializeEnumCase(utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            try self.serializeEnumCase(String(name.unicodeScalar).utf8Span, associatedValueCount: associatedValueCount, associatedValueClosure)
#endif
        }
    }
}

extension CommonSerializer where Self: ~Copyable & ~Escapable {
    /// Convenience: serialize a JSONSerializable value using its default implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: &self)
    }
    
    // Copyable overload by default calls back into the ~Copyable one. See above.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: &self)
    }
    
    /// Convenience: serialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializableWithContext & ~Copyable>(_ value: borrowing T, context: inout T.CommonSerializationContext) throws(SerializationError) {
        try value.serialize(to: &self, context: &context)
    }
    
    /// Convenience: serialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `serializer.serialize(date, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializableWithContext & ~Copyable>(_ value: borrowing T, context: T.CommonSerializationContext) throws(SerializationError) where T.CommonSerializationContext: Copyable {
        try value.serialize(to: &self, context: context)
    }
}

/// A type that can serialize a string-based dictionary based on "common"
/// data types into a native format for external representation.
public protocol CommonDictionarySerializer: ~Copyable, ~Escapable {
    associatedtype KeySerializer: CommonSerializer & ~Copyable & ~Escapable
    associatedtype ValueSerializer: CommonSerializer & ~Copyable & ~Escapable
    
    @_lifetime(self: copy self)
    mutating func serializeKey(keySerializer: (inout KeySerializer) throws(SerializationError) -> Void, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    var structurePath: StructurePath { get }
}

public extension CommonDictionarySerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, valueSerializer: valueSerializer)
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    // TODO: This overload is a workaround for the inability for serializers to dynamically cast to particular Copyable types.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: some CommonSerializable & Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    // TODO: This overload is a workaround for the inability for serializers to dynamically cast to particular Copyable types.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: some CommonSerializable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: some Encodable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
#endif
}

/// A type that can serialize a struct type based on "common" data types into a native format for
/// external representation.
public protocol CommonStructSerializer: ~Copyable, ~Escapable {
    associatedtype ValueSerializer: CommonSerializer & ~Copyable & ~Escapable
    
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    var structurePath: StructurePath { get }
}

public extension CommonStructSerializer where Self: ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, valueSerializer: valueSerializer)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span, valueSerializer: valueSerializer)
        }
    }

    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span) { serializer throws(SerializationError) in try serializer.serialize(value) }
        }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key.utf8Span) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, value: some Encodable) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span) { serializer throws(SerializationError) in try serializer.serialize(value) }
        }
    }
    
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: some Encodable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
#endif
}

// To avoid duplicate implementations for types that conform to both.
public extension CommonStructSerializer where Self: CommonDictionarySerializer & ~Copyable & ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, valueSerializer: (inout ValueSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, valueSerializer: valueSerializer)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: UTF8Span, value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(field: some SerializationField, value: some Encodable) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span) { serializer throws(SerializationError) in try serializer.serialize(value) }
        }
    }
    
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func serialize(key: String, value: some Encodable) throws(SerializationError) {
        try self.serialize(key: key) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
#endif
}

/// A type that can serialize an array based on "common" data types into
/// a native format for external representation.
public protocol CommonArraySerializer: ~Copyable, ~Escapable {
    associatedtype ElementSerializer: CommonSerializer & ~Copyable & ~Escapable
    
    /// Serializes an array element.
    ///
    /// - parameter element: The element to serialize.
    /// - throws: TBD
    @_lifetime(self: copy self)
    mutating func serializeElement(_ elementSerializer: (inout ElementSerializer) throws(SerializationError) -> Void) throws(SerializationError)
    
    var structurePath: StructurePath { get }
}

extension CommonArraySerializer where Self: ~Copyable & ~Escapable {
    /// Convenience: serialize a CommonSerializable value.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try self.serializeElement { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
#if !hasFeature(Embedded)
    /// Convenience: serialize an Encodable value.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(_ value: T) throws(SerializationError) {
        try self.serializeElement { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
#endif
}


// Fall back error implementations:
public extension CommonSerializer where Self: ~Copyable & ~Escapable {
    @_lifetime(self: copy self)
    mutating func serializeNil() throws(SerializationError) { throw SerializationError.unsupportedSerializationType("nil") }
    @_lifetime(self: copy self)
    mutating func serialize(_ bool: Bool) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("boolean") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int8) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int8") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int16) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int16") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int32) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int32") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int64) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int64") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Int128) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Int128") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt8) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt8") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt16) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt16") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt32) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt32") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt64) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt64") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: UInt128) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("UInt128") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Float) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Float") }
    @_lifetime(self: copy self)
    mutating func serialize(_ value: Double) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Double") }
    @_lifetime(self: copy self)
    mutating func serializeString(_ string: String) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("string") }
    @_lifetime(self: copy self)
    mutating func serializeString(_ span: UTF8Span) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("string (UTF8Span)") }
    @_lifetime(self: copy self)
    mutating func serializeBytes(_ span: RawSpan) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("bytes") }
    @_lifetime(self: copy self)
    mutating func serializeStructFields(count: Int?, _ closure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) -> Void { throw SerializationError.unsupportedSerializationType("struct") }
    @_lifetime(self: copy self)
    mutating func serializeDictionary(elementCount: Int?, _ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError) -> Void { throw SerializationError.unsupportedSerializationType("dictionary") }
    @_lifetime(self: copy self)
    mutating func serializeArray(elementCount: Int?, _ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError) -> Void { throw SerializationError.unsupportedSerializationType("array") }
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: UTF8Span) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("enum") }
    @_lifetime(self: copy self)
    mutating func serializeEnumCase(_ name: UTF8Span, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("enum") }
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    mutating func serialize(_ value: some Encodable) throws(SerializationError) { throw SerializationError.unsupportedSerializationType("Encodable") }
#endif
}
