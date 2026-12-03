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

public protocol JSONSerializable: ~Copyable {
    func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError)
}

/// Types that can be serialized to JSON with a context.
public protocol JSONSerializableWithContext: ~Copyable {
    associatedtype JSONSerializationContext: ~Copyable & ~Escapable
    @_lifetime(serializer: copy serializer)
    func serialize(to serializer: inout JSONDirectSerializer, context: inout JSONSerializationContext) throws(SerializationError)
}

// Convenience for Copyable contexts - allows static member syntax
extension JSONSerializableWithContext where Self: ~Copyable, JSONSerializationContext: Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(serializer: copy serializer)
    public func serialize(to serializer: inout JSONDirectSerializer, context: JSONSerializationContext) throws(SerializationError) {
        var mutableContext = context
        try self.serialize(to: &serializer, context: &mutableContext)
    }
}

public protocol JSONOptimizedSerializationField: StaticStringSerializationField, ~Escapable {
    // TODO: Ideally we'd only allow this to be created for keys that don't require escapes, but it'd need to be constant-folded.
}

public extension JSONOptimizedSerializationField where Self: JSONOptimizedDeserializationField, Self: ~Escapable {
    @_alwaysEmitIntoClient
    @inline(__always)
    func withUTF8Span<T: ~Copyable, E>(_ closure: (UTF8Span) throws(E) -> T) throws(E) -> T {
        try self.staticString.withUTF8SpanForSerializable(closure)
    }
}


// Adoptions:

extension String: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeString(self)
    }
}

extension Int: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int8: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int16: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int32: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int64: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int128: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt8: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt16: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt32: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt64: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt128: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Float: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}
#endif

extension Double: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Bool: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Optional: JSONSerializable where Wrapped: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        switch self {
        case .none: try serializer.serializeNil()
        case .some(let wrapped): try wrapped.serialize(to: &serializer)
        }
    }
}

extension Array: JSONSerializable where Element: JSONSerializable {
    @inlinable
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeArray { arraySerializer throws(SerializationError) in
            for element in self {
                try arraySerializer.serialize(element)
            }
        }
    }
}

extension Dictionary: JSONSerializable where Key: StructureKeyRepresentable, Value: JSONSerializable {
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: JSONSerializable, RawValue: JSONSerializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serialize(rawValue)
    }
}

// MARK: stdlib adoptions

extension InlineArray: JSONSerializable where Element: JSONSerializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeArray(elementCount: count) { arraySerializer throws(SerializationError) in
            for i in indices {
                try arraySerializer.serialize(self[i])
            }
        }
    }
}

extension Range: JSONSerializable where Bound: JSONSerializable {
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 2) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(lowerBound)
            try arraySerializer.serialize(upperBound)
        }
    }
}

extension PartialRangeUpTo: JSONSerializable where Bound: JSONSerializable {
    public func serialize(to serializer: inout JSONDirectSerializer) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 1) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(upperBound)
        }
    }
}
