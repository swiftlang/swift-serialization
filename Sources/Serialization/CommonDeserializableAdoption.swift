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

// MARK: CommonDeserializable primitive types

extension String: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int8: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int32: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int64: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Int128: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt8: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt32: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt64: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension UInt128: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Float: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}
#endif

extension Double: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Bool: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserialize(Self.self)
    }
}

extension Optional: CommonDeserializable where Wrapped: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        var result: Self = nil
        try deserializer.deserializeOptional { valueDeserializer throws(DeserializationError) in
            result = try valueDeserializer.deserialize(Wrapped.self)
        }
        return result
    }
}

extension Array: CommonDeserializable where Element: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Self {
        try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
            var result = [Element]()
            if let hint = arrayDeserializer.capacityHint {
                result.reserveCapacity(hint)
            }
            try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                result.append(try elementDeserializer.deserialize(Element.self))
            }
            return result
        }
    }
}

extension Dictionary: CommonDeserializable where Key: StructureKeyRepresentable, Value: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Self {
        try deserializer.deserializeDictionary { dictDeserializer throws(DeserializationError) in
            var result = [Key: Value]()
            if let hint = dictDeserializer.capacityHint {
                result.reserveCapacity(hint)
            }
            var key: Key? = nil
            try dictDeserializer.deserializeEachKey { keyDeserializer throws(DeserializationError) in
                key = try keyDeserializer.deserializeString(Key.serializationStringKeyVisitor)
            } andValue: { valueDeserializer throws(DeserializationError) in
                result[key!] = try valueDeserializer.deserialize(Value.self)
            }
            return result
        }
    }
}

// MARK: RawRepresentable extension

extension RawRepresentable where Self: CommonDeserializable, RawValue: CommonDeserializable {
    @_alwaysEmitIntoClient
    @inline(__always)
    public static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        let rawValue = try deserializer.deserialize(RawValue.self)
        guard let result = Self(rawValue: rawValue) else {
            throw DeserializationError.dataCorrupted(debugDescription: "Invalid raw value \(rawValue) for type \(Self.self)")
        }
        return result
    }
}

// MARK: stdlib adoptions

extension InlineArray: CommonDeserializable where Element: CommonDeserializable & ~Copyable {
    @inline(__always)
    @_alwaysEmitIntoClient
    public static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> InlineArray<count, Element> {
        try .init(initializingWith: { outputSpan throws(DeserializationError) in
            try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
                var total = 0
                try arrayDeserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                    total &+= 1
                    // TODO: Error.
                    guard total <= Self.count else { throw DeserializationError.dataCorrupted() }
                    let element = try elementDeserializer.deserialize(Element.self)
                    outputSpan.append(element)
                }
                // TODO: Error.
                guard total == Self.count else {
                    throw DeserializationError.dataCorrupted()
                }
            }
        })
    }
}

extension Range: CommonDeserializable where Bound: CommonDeserializable {
    public static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> Range {
        try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
            // TODO: Deal with nils
            let lowerBound = try arrayDeserializer.deserializeNext(Bound.self)!
            let upperBound = try arrayDeserializer.deserializeNext(Bound.self)!
            
            guard lowerBound <= upperBound else {
                throw DeserializationError.dataCorrupted(
                  debugDescription: "Cannot initialize \(Range.self) with a lowerBound (\(lowerBound)) greater than upperBound (\(upperBound))"
                )
            }
            return self.init(uncheckedBounds: (lower: lowerBound, upper: upperBound))
        }
    }
}

extension PartialRangeUpTo: CommonDeserializable where Bound: CommonDeserializable {
    public static func deserialize(from deserializer: inout some (CommonDeserializer & ~Escapable)) throws(DeserializationError) -> PartialRangeUpTo {
        try deserializer.deserializeArray { arrayDeserializer throws(DeserializationError) in
            // TODO: Deal with nils
            let upperBound = try arrayDeserializer.deserializeNext(Bound.self)!
            return .init(upperBound)
        }
    }
}
