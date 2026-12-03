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

// MARK: CommonSerializable primitive types

extension String: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int8: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int16: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int32: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int64: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Int128: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt8: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt16: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt32: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt64: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension UInt128: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Float: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}
#endif

extension Double: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Bool: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self)
    }
}

extension Dictionary: CommonSerializable where Key: StructureKeyRepresentable, Value: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeDictionary(self)
    }
}

extension Array: CommonSerializable where Element: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.span)
    }
}

extension ContiguousArray: CommonSerializable where Element: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.span)
    }
}

#if compiler(>=6.4)
@available(anyAppleOS 27.0, *)
extension UniqueArray: CommonSerializable where Element: CommonSerializable & ~Copyable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.span)
    }
}
#endif

extension Optional: CommonSerializable where Wrapped: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        switch self {
        case .none: try serializer.serializeNil()
        case .some(let wrapped): try wrapped.serialize(to: &serializer)
        }
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: CommonSerializable, RawValue: CommonSerializable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(rawValue)
    }
}

// MARK: stdlib adoptions

extension InlineArray: CommonSerializable where Element: CommonSerializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize(self.span)
    }
}

extension Range: CommonSerializable where Bound: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 2) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(lowerBound)
            try arraySerializer.serialize(upperBound)
        }
    }
}

extension PartialRangeUpTo: CommonSerializable where Bound: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 1) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(upperBound)
        }
    }
}

// TODO: Etc.
