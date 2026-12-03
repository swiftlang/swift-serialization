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


/// A type that can deserialize itself from an external representation based on "common" data types.
public protocol CommonDeserializable: ~Copyable {
    /// Creates a new instance by deserialization from the given deserializer.
    ///
    /// This initializer throws an error if reading from the deserializer fails, or
    /// if the data read is corrupted or otherwise invalid.
    ///
    /// - Parameter deserializer: The deserializer to read data from.
    static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Self
}

public protocol CommonDeserializableWithContext: ~Copyable {
    associatedtype CommonDeserializationContext: ~Copyable & ~Escapable
    @_lifetime(deserializer: copy deserializer)
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D, context: inout CommonDeserializationContext) throws(DeserializationError) -> Self
}

// Convenience for Copyable contexts - allows static member syntax
extension CommonDeserializableWithContext where Self: ~Copyable, CommonDeserializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(deserializer: copy deserializer)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D, context: CommonDeserializationContext) throws(DeserializationError) -> Self {
        var mutableContext = context
        return try Self.deserialize(from: &deserializer, context: &mutableContext)
    }
}

public protocol CommonFieldDeserializer: ~Escapable {
    @inlinable
    func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T
    
    @inlinable
    func matches(_ field: some DeserializationField) -> Bool
    
    @inlinable
    func matches(_ key: StaticString) -> Bool
}

public protocol CommonDeserializationVisitor: DeserializationBoolVisitor, DeserializationNumberVisitor, DeserializationStringVisitor, DeserializationBytesVisitor, ~Copyable, ~Escapable {
    @_lifetime(deserializer: copy deserializer)
    func visit(deserializer: inout some CommonStructDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue
    @_lifetime(deserializer: copy deserializer)
    func visit(deserializer: inout some CommonArrayDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue

    func visitNone() throws(DeserializationError) -> DeserializedValue
}

// TODO: Traditional Decodable support

/// A type that can deserialize values based on "common" data types from a native format
///  into in-memory representations.
public protocol CommonDeserializer: ~Escapable {
    associatedtype StructDeserializer: CommonStructDeserializer & ~Escapable
    associatedtype DictionaryDeserializer: CommonDictionaryDeserializer & ~Escapable
    associatedtype ArrayDeserializer: CommonArrayDeserializer & ~Escapable
    associatedtype FieldDeserializer: CommonFieldDeserializer & ~Escapable
    
    // TODO: This overload is a workaround for the inability for deserializer to dynamically cast particular Copyable types to T: CommonDeserializable & ~Copyable. It has a default implementation that calls into the normal ~Copyable path.
    @_lifetime(self: copy self)
    mutating func deserialize<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T
    
    @_lifetime(self: copy self)
    mutating func deserializeStruct<T: ~Copyable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T
    
    @_lifetime(self: copy self)
    mutating func deserializeDictionary<T: ~Copyable>( _ closure: (inout DictionaryDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T
        
    @_lifetime(self: copy self)
    mutating func deserializeArray<T: ~Copyable>(_ closure: (inout ArrayDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T
    
    // MARK: - Enum Deserialization

    /// Deserializes an enum case using a two-phase callback pattern.
    ///
    /// The first closure deserializes the case field/name. The second closure deserializes the
    /// associated values.
    @_lifetime(self: copy self)
    mutating func deserializeEnumCase<T: ~Copyable>(
        _ caseDeserializer: (inout FieldDeserializer) throws(DeserializationError) -> Void,
        associatedValues valueDeserializer: (inout StructDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T
    
    @_lifetime(self: copy self)
    mutating func deserialize<Key: StructureKeyRepresentable, Value: CommonDeserializable>(_: [Key:Value].Type, capacityHint: Int) throws(DeserializationError) -> [Key:Value]
    
    @_lifetime(self: copy self)
    mutating func deserialize<Element: CommonDeserializable>(_: [Element].Type, capacityHint: Int) throws(DeserializationError) -> [Element]
        
    @_lifetime(self: copy self)
    mutating func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Float.Type) throws(DeserializationError) -> Float
    
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Deserializes a half-precision value. The default implementation deserializes a `Float` and
    /// throws if it is not representable as `Float16`.
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16
#endif

    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Double.Type) throws(DeserializationError) -> Double
    
    @_lifetime(self: copy self)
    mutating func deserialize(_: String.Type) throws(DeserializationError) -> String
    
    @_lifetime(self: copy self)
    mutating func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue
    
    @_lifetime(self: copy self)
    mutating func deserializeNil() throws(DeserializationError) -> Bool
    
    @_lifetime(self: copy self)
    mutating func deserializeOptional(_ closure: (inout Self) throws(DeserializationError) -> Void) throws(DeserializationError)
    
    // TODO: Require this, or just have `deserializeAny` throw?
    var supportsDeserializeAny: Bool { get }
    
    @_lifetime(self: copy self)
    mutating func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue
    
    /// Deserialize a value using a visitor, with a hint that a collection of bytes is expected in the serialized data.
    ///
    /// - parameter visitor: An instance of the type that will create the `DeserializedValue`
    ///   from the bytes the deserializer makes it visit.
    /// - returns: The value created by the `visitor`.
    /// - throws: TBD. An error thrown by the `visitor`. Others?
    @_lifetime(self: copy self)
    mutating func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue
    
#if !hasFeature(Embedded)
    /// Deserializes a value conforming to the standard `Decodable` protocol using `deserializeAny` and an `AdaptorDecoder`.
    ///
    /// This method provides a bridge between the new `CommonDeserializer` protocol and the existing `Decodable` protocol
    /// by using `deserializeAny` to capture the raw value and then wrapping it in an `AdaptorDecoder` for standard deserialization.
    ///
    /// - parameter type: The type of value to deserialize.
    /// - returns: The deserialized value.
    /// - throws: `DeserializationError` if deserialization fails.
    @_disfavoredOverload
    @_lifetime(self: copy self)
    mutating func deserialize<D: Decodable>(_: D.Type) throws(DeserializationError) -> D
#endif
    
    var structurePath: StructurePath { get }
}

extension CommonDeserializer where Self: ~Escapable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializable & ~Copyable>(_: T.Type) throws(DeserializationError) -> T {
        try T.deserialize(from: &self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializable>(_: T.Type) throws(DeserializationError) -> T {
        try T.deserialize(from: &self)
    }
    
    /// Convenience: deserialize a CommonDeserializable type using its default implementation, using return value type inference to determine the deserializable type
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializable & ~Copyable>() throws(DeserializationError) -> T {
        try T.deserialize(from: &self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializableWithContext & ~Copyable>(context: inout T.CommonDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: &self, context: &context)
    }
    
    /// Convenience: deserialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializableWithContext & ~Copyable>(_ type: T.Type, context: inout T.CommonDeserializationContext) throws(DeserializationError) -> T {
        try T.deserialize(from: &self, context: &context)
    }
    
    /// Convenience: deserialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `deserializer.deserialize(Date.self, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializableWithContext & ~Copyable>(_ type: T.Type, context: T.CommonDeserializationContext) throws(DeserializationError) -> T where T.CommonDeserializationContext: Copyable {
        try T.deserialize(from: &self, context: context)
    }
}

/// A deserializer that allows a dictionary visitor to deserialize string-based keys and values
/// one at a time from an serialized dictionary.
public protocol CommonStructDeserializer: ~Escapable {
    associatedtype FieldDeserializer: CommonFieldDeserializer & ~Escapable
    associatedtype ValueDeserializer: CommonDeserializer & ~Escapable
    
    @_lifetime(self: copy self)
    mutating func deserializeExpectedOrderField(required: Bool, matchingClosure: (UTF8Span) -> Bool, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool

    @_lifetime(self: copy self)
    mutating func deserializeEachField(_ fieldDeserializerClosure: (inout FieldDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError)
    
    @_lifetime(self: copy self)
    mutating func deserializeEachKeyAndValue(_ closure: (String, inout ValueDeserializer) throws(DeserializationError) -> Bool) throws(DeserializationError)
    
    var capacityHint: Int? { get }
    var structurePath: StructurePath { get }
}

public extension CommonStructDeserializer where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    mutating func deserializeExpectedOrderField(matchingClosure: (UTF8Span) -> Bool, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
        try deserializeExpectedOrderField(required: true, matchingClosure: matchingClosure, andValue: valueDeserializerClosure)
    }

    @_lifetime(self: copy self)
    mutating func deserializeEachKeyAndValue(_ closure: (String, inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        try self.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
            try closure(key, &valueDeserializer)
            return false
        }
    }
}

public extension CommonStructDeserializer where Self: ~Escapable {
    var capacityHint: Int? { nil }
}

public protocol CommonDictionaryDeserializer: ~Escapable {
    associatedtype KeyDeserializer: CommonDeserializer & ~Escapable
    associatedtype ValueDeserializer: CommonDeserializer & ~Escapable
    
    @_lifetime(self: copy self)
    mutating func deserializeEachKey(_ keyDeserializationClosure: (inout KeyDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError)
    
    @_lifetime(self: copy self)
    mutating func deserializeKey(_ keyDeserializationClosure: (inout KeyDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool
    
    var structurePath: StructurePath { get }
}

public protocol CommonArrayDeserializer: ~Escapable {
    associatedtype ElementDeserializer: CommonDeserializer & ~Escapable
    
    @_lifetime(self: copy self)
    mutating func deserializeNext<T: ~Copyable>(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T?
    
    @_lifetime(self: copy self)
    mutating func deserializeEachElement(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError)
    
    var capacityHint: Int? { get }
    var structurePath: StructurePath { get }
}

public extension CommonArrayDeserializer where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeNext<T: CommonDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T? {
        try self.deserializeNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: ~Copyable>(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        guard let result = try self.deserializeNext(closure) else {
            throw DeserializationError.valueNotFound(expectedType: T.self)
        }
        return result
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: CommonDeserializable & ~Copyable>(_ t: T.Type) throws(DeserializationError) -> T {
        return try deserializeRequiredNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeNext<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T? {
        try self.deserializeNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
    
    @_disfavoredOverload
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(self: copy self)
    mutating func deserializeRequiredNext<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        return try deserializeRequiredNext { elementDeserializer throws(DeserializationError) in
            try elementDeserializer.deserialize(t)
        }
    }
#endif
    
    var capacityHint: Int? { nil }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16 {
    /// Converts a deserialized `Float`, returning `nil` for finite values that overflow to infinity or
    /// underflow to zero, matching the JSON deserializers' policy for `Float` and `Double`.
    package init?(deserialization float: Float) {
        let result = Float16(float)
        if float.isFinite && (result.isInfinite || (result == 0 && float != 0)) {
            return nil
        }
        self = result
    }

    package static func notRepresentableError(_ float: Float, at structurePath: StructurePath) -> DeserializationError {
        DeserializationError.dataCorrupted(at: structurePath, debugDescription: "Number \(float) is not representable as Float16")
    }
}
#endif

public extension CommonDeserializer where Self: ~Escapable {
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Float16.Type) throws(DeserializationError) -> Float16 {
        let float = try deserialize(Float.self)
        guard let result = Float16(deserialization: float) else {
            throw Float16.notRepresentableError(float, at: structurePath)
        }
        return result
    }
#endif

    @_lifetime(self: copy self)
    mutating func deserialize<Key: StructureKeyRepresentable, Value: CommonDeserializable>(_: [Key:Value].Type, capacityHint: Int) throws(DeserializationError) -> [Key:Value] {
        return try self.deserializeDictionary { dictDeserializer throws(DeserializationError) in
            var accumulatedDictionary = [Key:Value]()
            accumulatedDictionary.reserveCapacity(capacityHint)
            
            var key: Key? = nil
            try dictDeserializer.deserializeEachKey { keyDeserializer throws(DeserializationError) in
                key = try keyDeserializer.deserializeString(Key.serializationStringKeyVisitor)
            } andValue: { valueDeserializer throws(DeserializationError) in
                let value = try valueDeserializer.deserialize(Value.self)
                accumulatedDictionary[key!] = value
            }
            
            return accumulatedDictionary
        }
    }
    
    @_lifetime(self: copy self)
    mutating func deserialize<Element: CommonDeserializable>(_: [Element].Type, capacityHint: Int) throws(DeserializationError) -> [Element] {
        return try self.deserializeArray { arrayDeserializer throws(DeserializationError) in
            var accumulatedArray = [Element]()
            accumulatedArray.reserveCapacity(capacityHint)
            
            try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                let element = try elementDeserializer.deserialize(Element.self)
                accumulatedArray.append(element)
            }
            return accumulatedArray
        }
    }
}

public extension CommonDeserializer where Self: ~Escapable {
    @_lifetime(self: copy self)
    mutating func deserializeStruct<T: ~Copyable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        throw DeserializationError.unsupportedDeserializationType("struct")
    }
    
    @_lifetime(self: copy self)
    mutating func deserializeDictionary<T: ~Copyable>( _ closure: (inout DictionaryDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        throw DeserializationError.unsupportedDeserializationType("dictionary")
    }
    
    @_lifetime(self: copy self)
    mutating func deserializeArray<T: ~Copyable>(_ closure: (inout ArrayDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        throw DeserializationError.unsupportedDeserializationType("array")
    }
    
    // MARK: - Enum Deserialization

    @_lifetime(self: copy self)
    mutating func deserializeEnumCase<T: ~Copyable>(
        _ caseDeserializer: (inout FieldDeserializer) throws(DeserializationError) -> Void,
        associatedValues valueDeserializer: (inout StructDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        throw DeserializationError.unsupportedDeserializationType("enum")
    }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool { throw DeserializationError.unsupportedDeserializationType("boolean") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int.Type) throws(DeserializationError) -> Int { throw DeserializationError.unsupportedDeserializationType("Int") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int8.Type) throws(DeserializationError) -> Int8 { throw DeserializationError.unsupportedDeserializationType("Int8") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int16.Type) throws(DeserializationError) -> Int16 { throw DeserializationError.unsupportedDeserializationType("Int16") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int32.Type) throws(DeserializationError) -> Int32 { throw DeserializationError.unsupportedDeserializationType("Int32") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int64.Type) throws(DeserializationError) -> Int64 { throw DeserializationError.unsupportedDeserializationType("Int64") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Int128.Type) throws(DeserializationError) -> Int128 { throw DeserializationError.unsupportedDeserializationType("Int128") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt.Type) throws(DeserializationError) -> UInt { throw DeserializationError.unsupportedDeserializationType("UInt") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt8.Type) throws(DeserializationError) -> UInt8 { throw DeserializationError.unsupportedDeserializationType("UInt8") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt16.Type) throws(DeserializationError) -> UInt16 { throw DeserializationError.unsupportedDeserializationType("UInt16") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt32.Type) throws(DeserializationError) -> UInt32 { throw DeserializationError.unsupportedDeserializationType("UInt32") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt64.Type) throws(DeserializationError) -> UInt64 { throw DeserializationError.unsupportedDeserializationType("UInt64") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: UInt128.Type) throws(DeserializationError) -> UInt128 { throw DeserializationError.unsupportedDeserializationType("UInt128") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Float.Type) throws(DeserializationError) -> Float { throw DeserializationError.unsupportedDeserializationType("Float") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_ type: Double.Type) throws(DeserializationError) -> Double { throw DeserializationError.unsupportedDeserializationType("Double") }
    
    @_lifetime(self: copy self)
    mutating func deserialize(_: String.Type) throws(DeserializationError) -> String { throw DeserializationError.unsupportedDeserializationType("string") }
    
    @_lifetime(self: copy self)
    mutating func deserializeString<V: DeserializationStringVisitor & ~Copyable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue { throw DeserializationError.unsupportedDeserializationType("string") }

    @_lifetime(self: copy self)
    mutating func deserializeNil() throws(DeserializationError) -> Bool { throw DeserializationError.unsupportedDeserializationType("nil") }
    
    @_lifetime(self: copy self)
    mutating func deserializeOptional(_ closure: (inout Self) throws(DeserializationError) -> Void) throws(DeserializationError) { throw DeserializationError.unsupportedDeserializationType("optional") }
    
    var supportsDeserializeAny: Bool { false }
    
    @_lifetime(self: copy self)
    mutating func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue  { throw DeserializationError.unsupportedDeserializationType("any") }
    
    //    @_lifetime(self: copy self)
    //    mutating func deserializePrimitive() throws(DeserializationError) -> CommonSerializationPrimitive { throw DeserializationError.unsupportedDeserializationType("primitive") }
    
    
    /// Deserialize a value using a visitor, with a hint that a collection of bytes is expected in the serialized data.
    ///
    /// - parameter visitor: An instance of the type that will create the `DeserializedValue`
    ///   from the bytes the deserializer makes it visit.
    /// - returns: The value created by the `visitor`.
    /// - throws: TBD. An error thrown by the `visitor`. Others?
    @_lifetime(self: copy self)
    mutating func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue  { throw DeserializationError.unsupportedDeserializationType("bytes") }
}

public extension CommonDeserializationVisitor where Self: ~Copyable & ~Escapable {
    @_lifetime(deserializer: copy deserializer)
    func visit(deserializer: inout some CommonStructDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        throw DeserializationError.unsupportedDeserializationType("struct")
    }
    
    @_lifetime(deserializer: copy deserializer)
    func visit(deserializer: inout some CommonArrayDeserializer & ~Escapable) throws(DeserializationError) -> DeserializedValue {
        throw DeserializationError.unsupportedDeserializationType("sequence")
    }

    func visitNone() throws(DeserializationError) -> DeserializedValue {
        throw DeserializationError.unsupportedDeserializationType("none")
    }
    
    // A conformer of just DeserializationBytesVisitor or DeserializationStringVisitor is expected to implement these methods, but a general CommonDeserializationVisitor does not.
    
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
        throw DeserializationError.unsupportedDeserializationType("UTF8 string bytes")
    }
    
    func visitBytes(_ array: [UInt8]) throws(DeserializationError) -> DeserializedValue {
        throw DeserializationError.unsupportedDeserializationType("bytes")
    }
}

#if !hasFeature(Embedded)
public extension CommonDeserializer where Self: ~Escapable {
    /// Default implementation for deserialization standard `Decodable` types using `deserializeAny` and `AdaptorDecoder`.
    ///
    /// This implementation uses a visitor pattern to capture the raw value as `LegacyCodablePrimitive` via `deserializeAny`,
    /// then wraps it in an `AdaptorDecoder` to provide the standard `Decoder` interface expected by `Decodable` types.
    @_disfavoredOverload
    @_lifetime(self: copy self)
    mutating func deserialize<D: Decodable>(_: D.Type) throws(DeserializationError) -> D {
        guard self.supportsDeserializeAny else {
            throw DeserializationError.unsupportedDeserializationType("any")
        }
        
        let visitor = CommonPrimitiveVisitor()
        let element = try self.deserializeAny(visitor)
        let deserializer = AdaptorDecoder(value: element, decoderContext: [:], codingPath: self.structurePath.toCodingKeys())
        
        do {
            return try D(from: deserializer)
        } catch {
            // TODO: Wrap error better.
            throw DeserializationError.unsupportedDeserializationType("Failed to deserialize \(D.self): \(error)")
        }
    }
}
#endif
