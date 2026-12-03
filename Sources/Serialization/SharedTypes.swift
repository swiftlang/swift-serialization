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

#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(ucrt)
import ucrt
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Unsafely discard any lifetime dependency on the `dependent` argument. Return
/// a value identical to `dependent` with a lifetime dependency on the caller's
/// borrow scope of the `source` argument.
@unsafe
@_unsafeNonescapableResult
@_alwaysEmitIntoClient
@_transparent
@_lifetime(borrow source)
internal func _overrideLifetime<
  T: ~Copyable & ~Escapable, U: ~Copyable & ~Escapable
>(
  _ dependent: consuming T, borrowing source: borrowing U
) -> T {
  // TODO: Remove @_unsafeNonescapableResult. Instead, the unsafe dependence
  // should be expressed by a builtin that is hidden within the function body.
  dependent
}

/// Unsafely discard any lifetime dependency on the `dependent` argument.
/// Return a value identical to `dependent` with a lifetime dependency
/// on the caller's exclusive borrow scope of the `source` argument.
@unsafe
@_unsafeNonescapableResult
@_alwaysEmitIntoClient
@_transparent
@_lifetime(&source)
internal func _overrideLifetime<
  T: ~Copyable & ~Escapable, U: ~Copyable & ~Escapable
>(
  _ dependent: consuming T,
  mutating source: inout U
) -> T {
  dependent
}

extension RawSpan {
    @inlinable
    @inline(__always)
    package func _loadByteUnchecked(_ offset: Int) -> UInt8 {
        unsafeLoadUnaligned(fromUncheckedByteOffset: offset, as: UInt8.self)
    }
}

extension String {
    @usableFromInline
    package static func _tryFromUTF8(_ span: borrowing RawSpan) -> String? {
        return span.withUnsafeBytes {
            _tryFromUTF8($0.bindMemory(to: UInt8.self))
        }
    }
}

/// The base protocol for all deserialization visitors.
public protocol BaseDeserializationVisitor: ~Copyable & ~Escapable {
    /// The type of value being deserialized.
    associatedtype DeserializedValue: ~Copyable
}

/// A type that will visit a boolean value from a deserializer to produce a deserialized value.
public protocol DeserializationBoolVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the boolean encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ bool: Bool) throws(DeserializationError) -> DeserializedValue
}

public protocol DeserializationNumberVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int8) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int16) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int32) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt8) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt16) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt32) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the integer encountered by the deserializer
    /// or throws an error if the value is invalid.
    func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Produces a `DeserializedValue` from the half-precision value encountered by the deserializer
    /// or throws an error if the value is invalid. The default implementation calls `visit(_:Float)`.
    func visit(_ float16: Float16) throws(DeserializationError) -> DeserializedValue
#endif
}

/// A type that will visit a numerical value from a deserializer to produce a deserialized value.
public extension DeserializationNumberVisitor where Self: ~Copyable & ~Escapable {
    func visit(_ integer: Int) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    func visit(_ integer: Int8) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    func visit(_ integer: Int16) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    func visit(_ integer: Int32) throws(DeserializationError) -> DeserializedValue { try visit(Int64(integer)) }
    func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue { throw DeserializationError.unsupportedDeserializationType("Int64") }
    func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue { throw DeserializationError.unsupportedDeserializationType("Int128") }
    func visit(_ integer: UInt) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    func visit(_ integer: UInt8) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    func visit(_ integer: UInt16) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    func visit(_ integer: UInt32) throws(DeserializationError) -> DeserializedValue { try visit(UInt64(integer)) }
    func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue { throw DeserializationError.unsupportedDeserializationType("UInt64") }
    func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue { throw DeserializationError.unsupportedDeserializationType("UInt128") }
    func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue { try visit(Double(float)) }
#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    func visit(_ float16: Float16) throws(DeserializationError) -> DeserializedValue { try visit(Float(float16)) }
#endif
    func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue { throw DeserializationError.unsupportedDeserializationType("Double") }
}


/// A type that will visit a string value from a deserializer to produce a deserialized value.
public protocol DeserializationStringVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the `UTF8Span` encountered by the deserializer
    /// or throws an error if the value is invalid. This method must be implemented.
    func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the string encountered by the deserializer
    /// or throws an error if the value is invalid. The default implementation calls `visitUTF8Bytes`.
    func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue
}

public extension DeserializationStringVisitor where Self: ~Copyable & ~Escapable {
    func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
        // TODO: watchOS/32-bit.
        return try visitUTF8Bytes(string.utf8Span)
    }
}

/// A type that will visit a collection of serialized bytes from a deserializer to produce a deserialized value.
public protocol DeserializationBytesVisitor: BaseDeserializationVisitor & ~Copyable & ~Escapable {
    /// Produces a `DeserializedValue` from the `RawSpan` encountered by the deserializer
    /// or throws an error if the bytes are invalid.
    ///
    /// Deserializers may invoke this function if the serialized data directly includes the bytes inline.
    /// Implement this function to avoid making an extra copy of the bytes, when possible. If you do
    /// you must still implement `visitBytes(_:[UInt8])`. The default implementation creates
    /// a `[UInt8]` from the `span` and calls `visitBytes(_:[UInt8])`.
    func visitBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the byte iterator created by the deserializer or throws
    /// an error if the bytes are invalid.
    ///
    /// Deserializers may invoke this function if the byte sequence can be produced while referencing
    /// the serialized data without copying it. For example, if a serialization format serializes bytes as
    /// a Base64 string, the deserializer can avoid making an extra full copy of the data by supplying
    /// an iterator to this function that progressively deserializes one byte at a time from the Base64
    /// string.
    ///
    /// Implement this function to avoid making an extra copy of the bytes, when possible. If you do
    /// you must still implement `visitBytes(_:[UInt8])`. The default implementation creates
    /// a `[UInt8]` from values emitted by the `iterator` and calls `visitBytes(_:[UInt8])`.
    @_lifetime(iterator: copy iterator)
    func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue
    
    /// Produces a `DeserializedValue` from the `[UInt8]` created by the deserializer or throws
    /// an error if the bytes are invalid.
    ///
    /// Deserializers should invoke this function only if it isn't possible or reasonably efficient to invoke either
    /// of the above two functions.
    ///
    /// This function must be implemented by conformers.
    func visitBytes(_ array: [UInt8]) throws(DeserializationError) -> DeserializedValue
}

public extension DeserializationBytesVisitor where Self: ~Copyable & ~Escapable {
    func visitBytes(_ span: RawSpan) throws(DeserializationError) -> DeserializedValue {
        try span.withUnsafeBytes { bytes throws(DeserializationError) in
            return try visitBytes([UInt8](bytes))
        }
        
    }
    @_lifetime(iterator: copy iterator)
    func visitBytes(_ iterator: inout some (DeserializationBytesIterator & ~Copyable & ~Escapable)) throws(DeserializationError) -> DeserializedValue {
        var bytes = [UInt8]()
        while let b = try iterator.next() {
            bytes.append(b)
        }
        return try visitBytes(bytes)
    }
}


/// A non-escapable iterator of bytes originating from a deserializer.
public protocol DeserializationBytesIterator: ~Copyable & ~Escapable {
    /// Advances to the next byte and returns it, or nil if no next byte exists.
    /// - throws: An error if deserialization the next byte fails.
    mutating func next() throws(DeserializationError) -> UInt8?
}

public protocol DeserializationFieldUTF8SpanComparator: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    init(_ span: UTF8Span)
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func matchesSpan(_ span: UTF8Span) -> Bool
    
    @_alwaysEmitIntoClient
    @inline(__always)
    static func ~= (lhs: StaticString, rhs: Self) -> Bool
}

public extension DeserializationFieldUTF8SpanComparator where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    static func ~= (lhs: StaticString, rhs: Self) -> Bool {
        if lhs.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: lhs.utf8Start, count: lhs.utf8CodeUnitCount), isKnownASCII: lhs.isASCII)
            return rhs.matchesSpan(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            return rhs.matchesSpan(String(lhs.unicodeScalar).utf8Span)
#endif
        }
    }
}
 
// TODO: This comparator needs testing.

@frozen
public struct DeserializationFieldUTF8SpanCanonicalEquivalenceComparator: DeserializationFieldUTF8SpanComparator, ~Escapable {
    public let span: UTF8Span
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    public init(_ span: UTF8Span) {
        self.span = span
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public func matchesSpan(_ span: UTF8Span) -> Bool {
        self.span.isCanonicallyEquivalent(to: span)
    }
}

@frozen
public struct DeserializationFieldUTF8SpanRawByteEquivalanceComparator: DeserializationFieldUTF8SpanComparator, ~Escapable {
//    public let span: UTF8Span
    public let buffer: UnsafeBufferPointer<UInt8>
    
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(copy span)
    public init(_ span: UTF8Span) {
//        self.span = span
        // TODO: This is **AWFUL** but the UTF8Span version isn't getting optimized into the memcmp, which is necessary for the optimized length-bucketed binary search `switch` implementation we want.
        self.buffer = span.span.withUnsafeBufferPointer {
            $0
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public func matchesSpan(_ span: UTF8Span) -> Bool {
        guard self.buffer.count == span.count else { return false }
        guard !self.buffer.isEmpty else { return false }
        
        return span.span.withUnsafeBufferPointer { buf2 in
            memcmp(self.buffer.baseAddress!, buf2.baseAddress!, self.buffer.count) == 0
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func ~= (lhs: StaticString, rhs: Self) -> Bool {
        guard lhs.utf8CodeUnitCount == rhs.buffer.count else {
            return false
        }

        return memcmp(lhs.utf8Start, rhs.buffer.baseAddress!, lhs.utf8CodeUnitCount) == 0

    }
}

public protocol DeserializationField: ~Escapable {
    associatedtype UTF8SpanComparator: DeserializationFieldUTF8SpanComparator & ~Escapable = DeserializationFieldUTF8SpanCanonicalEquivalenceComparator
    
    // TODO: Reconsider these callouts. Should there be a `RawSpan/Span<UInt8>` callout when we want to opt in the literal byte comparison (e.g. DeserializationFieldUTF8SpanRawByteEquivalanceComparator) to skip the effort of validating the input's UTF-8? If it matches another valid UTF8Span and the client doesn't care about canonical equivalance, then this is redundant work.
    
    /// Converts the given `String` into the corresponding `Field`. If the value is
    /// unexpected, this can return `.unknown` or throw an error, depending on the
    /// desired deserialization semantics.
    ///
    /// The default implementation calls `field(for key: UTF8Span)` with `key`'s
    /// `UTF8Span` and returns the result.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: String) throws(DeserializationError) -> Self
    
    /// Converts the given `UTF8Span` into the corresponding `Field`. If the value is
    /// unexpected, this can return `.unknown` or throw an error, depending on the
    /// desired deserialization semantics.
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: UTF8Span) throws(DeserializationError) -> Self

    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: UTF8Span) -> Bool
    
    @_alwaysEmitIntoClient
    @inline(__always)
    // TODO: This doesn't work in the unfortunate case where a StaticString is not a pointer representation.
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T
}

public extension DeserializationField where Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    @_lifetime(immortal)
    static func field(for key: String) throws(DeserializationError) -> Self {
        try self.field(for: key.utf8Span)
    }
    
    @_alwaysEmitIntoClient
    func matches(_ key: UTF8Span) -> Bool {
        return self.withUTF8Span { thisSpan in
            let comparator = UTF8SpanComparator(thisSpan)
            return comparator.matchesSpan(key)
        }
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: String) -> Bool {
        return matches(key.utf8Span)
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    var exactUTF8BCodeUnitCount: Int? { nil }
}

public protocol StaticStringDeserializationField: DeserializationField & ~Escapable {
    @inline(__always)
    var staticString: StaticString { get }
}

public extension DeserializationField where Self: ~Escapable, Self: StaticStringDeserializationField {
    @_alwaysEmitIntoClient
    @inline(__always)
    func matches(_ key: UTF8Span) -> Bool {
        let comparator = UTF8SpanComparator(key)
        return self.staticString ~= comparator
    }
    
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}

public extension SerializationField where Self: ~Escapable, Self: StaticStringSerializationField {
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}

public protocol RawByteEquivalenceDeserializationField: DeserializationField & ~Escapable where UTF8SpanComparator == DeserializationFieldUTF8SpanRawByteEquivalanceComparator {
}

public extension RawByteEquivalenceDeserializationField where Self: ~Escapable & StaticStringDeserializationField {
    var exactUTF8BCodeUnitCount: Int? { self.staticString.utf8CodeUnitCount }
}

public protocol SerializationField: ~Escapable {
    
    @_alwaysEmitIntoClient
    @inline(__always)
    // TODO: This doesn't work in the unfortunate case where a StaticString is not a pointer representation.
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T

}

public protocol StaticStringSerializationField: SerializationField, ~Escapable {
    @inline(__always)
    var staticString: StaticString { get }
}

public extension StaticStringSerializationField where Self: StaticStringDeserializationField, Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
//    var utf8Span: UTF8Span { @_lifetime(borrow self) get }
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}


extension StaticString {
    @_alwaysEmitIntoClient
    @inline(__always)
    package func withUTF8SpanForSerializable<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        if self.hasPointerRepresentation {
            let utf8Span = UTF8Span(unchecked: .init(_unsafeStart: self.utf8Start, count: self.utf8CodeUnitCount), isKnownASCII: isASCII)
            return try closure(utf8Span)
        } else {
#if $Embedded
            fatalError("non-pointer representation not supported in embedded Swift")
#else
            // TODO: More efficient without allocations.
            return try closure(String(self.unicodeScalar).utf8Span)
#endif
        }
    }
}

public protocol StructureKeyRepresentable: ~Copyable {
    associatedtype KeyDeserializationVisitor: DeserializationStringVisitor & ~Copyable where KeyDeserializationVisitor.DeserializedValue == Self
    static var serializationStringKeyVisitor: KeyDeserializationVisitor { get }
    
    func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R
}

extension String: StructureKeyRepresentable {
    public static var serializationStringKeyVisitor: String.Visitor {
        String.Visitor()
    }
    
    public func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R {
        try body(self.utf8Span)
    }
}

extension Int: StructureKeyRepresentable {
    public struct KeyDeserializationVisitor: DeserializationStringVisitor {
        public typealias DeserializedValue = Int
        
        public init() {}
        
        public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> Int {
            // Try to parse directly from UTF8 bytes for efficiency
            let bytes = buffer.span
            guard bytes.count > 0 else {
                throw DeserializationError.dataCorrupted(debugDescription: "Empty string cannot be converted to Int key")
            }
            
            var result = 0
            var isNegative = false
            var startIndex = 0
            
            // Check for negative sign
            if bytes[startIndex] == UInt8(ascii: "-") {
                isNegative = true
                startIndex &+= 1
                guard startIndex < bytes.count else {
                    throw DeserializationError.dataCorrupted(debugDescription: "String '-' cannot be converted to Int key")
                }
            } else if bytes[startIndex] == UInt8(ascii: "+") {
                startIndex &+= 1
                guard startIndex < bytes.count else {
                    throw DeserializationError.dataCorrupted(debugDescription: "String '+' cannot be converted to Int key")
                }
            }
            
            // Parse digits
            for i in startIndex..<bytes.count {
                let byte = bytes[i]
                guard byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") else {
                    throw DeserializationError.dataCorrupted(debugDescription: "String with non-digit character cannot be converted to Int key")
                }
                
                let digit = Int(byte - UInt8(ascii: "0"))
                let (newResult, overflow) = result.multipliedReportingOverflow(by: 10)
                guard !overflow else {
                    throw DeserializationError.dataCorrupted(debugDescription: "Integer overflow when converting string to Int key")
                }
                
                let (finalResult, addOverflow) = newResult.addingReportingOverflow(digit)
                guard !addOverflow else {
                    throw DeserializationError.dataCorrupted(debugDescription: "Integer overflow when converting string to Int key")
                }
                
                result = finalResult
            }
            
            return isNegative ? -result : result
        }
        
        public func visitString(_ string: String) throws(DeserializationError) -> Int {
            // Fallback to standard parsing for String case
            guard let intValue = Int(string) else {
                throw DeserializationError.dataCorrupted(debugDescription: "String '\(string)' cannot be converted to Int key")
            }
            return intValue
        }
    }
    
    public static var serializationStringKeyVisitor: KeyDeserializationVisitor {
        KeyDeserializationVisitor()
    }
    
    public func withSerializationStringUTF8Span<R, E>(_ body: (UTF8Span) throws(E) -> R) throws(E) -> R {
        try self.withDecimalDescriptionUTF8Span(body)
    }
}

extension String {
    public struct Visitor: DeserializationStringVisitor {
        public typealias DeserializedValue = String
        
        public func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
            return string
        }
        
        public func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> String {
            String(copying: buffer)
        }
    }
}

extension Bool {
    @frozen
    @usableFromInline
    struct Visitor: DeserializationBoolVisitor {
        @usableFromInline
        typealias DeserializedValue = Bool
        
        @_alwaysEmitIntoClient
        @inline(__always)
        func visit(_ bool: Bool) throws(DeserializationError) -> Bool { bool }
        
        @_alwaysEmitIntoClient
        @inline(__always)
        init(){}
    }
}

struct IntegerVisitor<DeserializedValue: FixedWidthInteger>: DeserializationNumberVisitor {
    @inline(__always) func visit(_ integer: DeserializedValue) throws(DeserializationError) -> DeserializedValue { integer }
    @inline(__always) func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: float) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: double) else {
            fatalError("TODO: Error")
        }
        return exact
    }
}

struct FloatingPointVisitor<DeserializedValue: BinaryFloatingPoint>: DeserializationNumberVisitor {
    @inline(__always) func visit(_ fp: DeserializedValue) throws(DeserializationError) -> DeserializedValue { fp }
    @inline(__always) func visit(_ integer: Int64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: Int128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt64) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ integer: UInt128) throws(DeserializationError) -> DeserializedValue {
        guard let exact = DeserializedValue(exactly: integer) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ float: Float) throws(DeserializationError) -> DeserializedValue {
        if float.isNaN { return .nan }
        
        guard let exact = DeserializedValue(exactly: float) else {
            fatalError("TODO: Error")
        }
        return exact
    }
    @inline(__always) func visit(_ double: Double) throws(DeserializationError) -> DeserializedValue {
        if double.isNaN { return .nan }
        
        guard let exact = DeserializedValue(exactly: double) else {
            fatalError("TODO: Error")
        }
        return exact
    }
}

extension BinaryInteger {
    
    // Copied from EmbeddedSwift's version of `.description` and simplified down for Base 10 only.
    // TODO: "public" only as a proxy for a similar API the stdlib hopefully exposes. This needs to be used by Twitter's IntString for full coverage.
    @inlinable
    @inline(never)
    public func withDecimalDescriptionSpan<T, E>(_ closure: (Span<UInt8>) throws(E) -> T) throws(E) -> T {
        if self == (0 as Self) {
            let array: InlineArray<1, UInt8> = [UInt8(("0" as Unicode.Scalar).value)]
            return try closure(array.span)
        }
        
        return try withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 40) { buffer throws(E) in
            func _ascii(_ digit: UInt8) -> UTF8.CodeUnit {
                UInt8(("0" as Unicode.Scalar).value) + digit
            }
            let isNegative = Self.isSigned && self < (0 as Self)
            var value = magnitude
            
            var index = buffer.count&-1
            while value != 0 {
                let (quotient, remainder) = value.quotientAndRemainder(dividingBy: 10)
                buffer[index] = _ascii(UInt8(truncatingIfNeeded: remainder))
                index -= 1
                value = quotient
            }
            if isNegative {
                buffer[index] = UInt8(("-" as Unicode.Scalar).value)
                index -= 1
            }
            let length = buffer.count &- (index &+ 1)
            
            return try closure(buffer.span.extracting(last: length))
        }

    }
    
    public func withDecimalDescriptionUTF8Span<T, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try withDecimalDescriptionSpan { (rawSpan) throws(E) -> T in
            try closure(UTF8Span(unchecked: rawSpan, isKnownASCII: true))
        }
    }
    
}

// TODO: Adopt UniqueArray publicly.
public struct StructurePath: Sendable {
    public var components: [Component]
    
    public init(_ components: [Component]) {
        self.components = components
    }
}

extension StructurePath: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        components.reduce(into: "") {
            $0.append($1.pathDescription(asFirst: $0.isEmpty))
        }
    }
    
    public var debugDescription: String {
        description
    }
}

extension StructurePath {
    public enum Component: Sendable {
        case stringKey(String)
        case integerKey(Int)
        case index(Int)
    }
}

extension StructurePath {
    public func appending(_ key: String) -> StructurePath {
        .init(self.components + [.stringKey(key)])
    }
    public func appending(index: Int) -> StructurePath {
        .init(self.components + [.index(index)])
    }
    @usableFromInline
    package mutating func replaceLast(with key: String) {
        self.components = self.components.dropLast() + [.stringKey(key)]
    }
    @usableFromInline
    package mutating func replaceLast(withIndex idx: Int) {
        self.components = self.components.dropLast() + [.index(idx)]
    }
    @usableFromInline
    package mutating func incrementLast() {
        guard case let .index(idx) = components.last else {
            fatalError("Wrong serialization path component type")
        }
        self.components = self.components.dropLast() + [.index(idx + 1)]
    }
}

extension StructurePath.Component: CustomStringConvertible, CustomDebugStringConvertible {
    public var description: String {
        switch self {
        case .stringKey(let string): string
        case .integerKey(let integer): integer.description
        case .index(let integer): "Index \(integer)"
        }
    }
    
    public var debugDescription: String {
        description
    }
}

extension StructurePath.Component {
    internal func pathDescription(asFirst: Bool) -> String {
        switch self {
        case .stringKey(let string): (asFirst ? "" : ".") + string
        case .integerKey(let integer): (asFirst ? "" : ".") + integer.description
        case .index(let index): "[\(index)]"
        }
    }
}
#if !hasFeature(Embedded)
extension StructurePath {
    /// Converts the serialization path components to an array of `CodingKey` values
    /// for use with traditional `Decoder` APIs.
    public func toCodingKeys() -> [any CodingKey] {
        components.map { component in
            switch component {
            case .stringKey(let string):
                return _StringCodingKey(stringValue: string)
            case .integerKey(let integer):
                return _IntCodingKey(intValue: integer)
            case .index(let index):
                return _IntCodingKey(intValue: index)
            }
        }
    }
}

/// A simple `CodingKey` implementation for string keys.
private struct _StringCodingKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    
    init(stringValue: String) {
        self.stringValue = stringValue
    }
    
    init?(intValue: Int) {
        return nil
    }
}

/// A simple `CodingKey` implementation for integer keys/indices.
private struct _IntCodingKey: CodingKey {
    let _intValue: Int
    var stringValue: String { "\(_intValue)" }
    var intValue: Int? { _intValue }
    
    init(intValue: Int) {
        self._intValue = intValue
    }
    
    init?(stringValue: String) {
        guard let intValue = Int(stringValue) else {
            return nil
        }
        self._intValue = intValue
    }
}
#endif
