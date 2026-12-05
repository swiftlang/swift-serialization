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

public struct UnderlyingError: Error, Equatable, Sendable {
    public let description: String
    public let debugDescription: String?
    
    public init(description: String, debugDescription: String? = nil) {
        self.description = description
        self.debugDescription = debugDescription
    }
}


@frozen
public struct DeserializationError: Error, Sendable {
    @usableFromInline
    final class Internals: Sendable {
        public let kind: Kind
        public let structurePath: StructurePath?
        public let userDebugDescription: String?
        public let underlyingError: UnderlyingError?
        public let sourceLocation: SourceLocation?
        
        public init(kind: Kind, structurePath: StructurePath? = nil, debugDescription: String? = nil, underlyingError: UnderlyingError? = nil, sourceLocation: SourceLocation? = nil) {
            self.kind = kind
            self.structurePath = structurePath
            self.userDebugDescription = debugDescription
            self.underlyingError = underlyingError
            self.sourceLocation = sourceLocation
        }
    }
    let internals: Internals
    
    public init(kind: Kind, structurePath: StructurePath? = nil, debugDescription: String? = nil, underlyingError: UnderlyingError? = nil, sourceLocation: SourceLocation? = nil) {
        self.internals = Internals(kind: kind, structurePath: structurePath, debugDescription: debugDescription, underlyingError: underlyingError, sourceLocation: sourceLocation)
    }
    
    public var kind: Kind { internals.kind }
    public var structurePath: StructurePath? { internals.structurePath }
    public var userDebugDescription: String? { internals.userDebugDescription }
    public var underlyingError: UnderlyingError? { internals.underlyingError }
    public var sourceLocation: SourceLocation? { internals.sourceLocation }
    
    public enum Kind: Sendable {
        case typeMismatch(expectedTypeDescription: String, actualValueDescription: String)
        case keyNotFound(expectedKey: StructurePath.Component)
        case valueNotFound(expectedTypeDescription: String)
        case unknownKey(StructurePath.Component)
        case dataCorrupted
        case unsupportedType(expectedTypeDescription: String)
        case custom(description: String)
    }
    
    public struct SourceLocation: Equatable, Sendable {
        public let line: Int?
        public let column: Int?
        public let byteOffset: Int?
        
        public init(line: Int? = nil, column: Int? = nil, byteOffset: Int? = nil) {
            self.line = line
            self.column = column
            self.byteOffset = byteOffset
        }
    }
}


@frozen
public struct SerializationError: Error, Sendable {
    @usableFromInline
    final class Internals: Sendable {
    public let kind: Kind
    public let structurePath: StructurePath?
    public let userDebugDescription: String?
    public let underlyingError: UnderlyingError?
    
    public init(kind: Kind, structurePath: StructurePath? = nil, debugDescription: String? = nil, underlyingError: UnderlyingError? = nil) {
        self.kind = kind
        self.structurePath = structurePath
        self.userDebugDescription = debugDescription
        self.underlyingError = underlyingError
    }
    }
    let internals: Internals
    
    public var kind: Kind { internals.kind }
    public var structurePath: StructurePath? { internals.structurePath }
    public var userDebugDescription: String? { internals.userDebugDescription }
    public var underlyingError: UnderlyingError? { internals.underlyingError }
    
    public init(kind: Kind, structurePath: StructurePath? = nil, debugDescription: String? = nil, underlyingError: UnderlyingError? = nil) {
        self.internals = .init(kind: kind, structurePath: structurePath, debugDescription: debugDescription, underlyingError: underlyingError)
    }
    
    public enum Kind: Equatable, Sendable {
        case invalidValue(valueDescription: String)
        case unsupportedType(expectedTypeDescription: String)
        case custom(description: String)
    }
}


extension DeserializationError {
    public func addingIfNecessary(structurePath: StructurePath) -> Self {
        .init(kind: self.kind, structurePath: self.structurePath ?? structurePath, debugDescription: self.userDebugDescription, underlyingError: self.underlyingError, sourceLocation: self.sourceLocation)
    }
}

extension SerializationError {
    public func addingIfNecessary(structurePath: StructurePath) -> Self {
        .init(kind: self.kind, structurePath: self.structurePath ?? structurePath, debugDescription: self.userDebugDescription, underlyingError: self.underlyingError)
    }
}

extension DeserializationError {
    public static func typeMismatch<Expected, Value>(
        expectedType: Expected.Type,
        actualValue: Value,
    at structurePath: StructurePath? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        typeMismatch(
            expectedTypeDescription: "\(Expected.self)",
            actualValueDescription: "\(actualValue)",
            at: structurePath,
            sourceLocation: sourceLocation)
    }

    public static func typeMismatch(
        expectedTypeDescription: String,
        actualValueDescription: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        .init(
            kind: .typeMismatch(
                expectedTypeDescription: expectedTypeDescription,
                actualValueDescription: actualValueDescription
            ),
            structurePath: structurePath,
            debugDescription: "Expected to deserialize \(expectedTypeDescription) but found \(actualValueDescription) instead",
            underlyingError: nil,
            sourceLocation: sourceLocation
        )
    }

    public static func keyNotFound(
        _ key: StructurePath.Component,
        at structurePath: StructurePath? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        keyNotFound(
            key.description,
            at: structurePath,
            sourceLocation: sourceLocation
        )
    }

    public static func keyNotFound(
        _ key: String,
        at structurePath: StructurePath? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        .init(
            kind: .keyNotFound(
                expectedKey: .stringKey(key)
            ),
            structurePath: structurePath,
            debugDescription: "No value associated with key \"\(key)\".",
            underlyingError: nil,
            sourceLocation: sourceLocation
        )
    }

    public static func unknownKey(
        _ key: UTF8Span,
        at structurePath: StructurePath? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        .init(
            kind: .unknownKey(
                .stringKey(String(copying: key))
            ),
            structurePath: structurePath,
            debugDescription: nil,
            underlyingError: nil,
            sourceLocation: sourceLocation
        )
    }

    public static func valueNotFound<Expected>(
        expectedType: Expected,
        at structurePath: StructurePath? = nil,
        debugDescription: String? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        valueNotFound(
            expectedTypeDescription: "\(Expected.self)",
            at: structurePath,
            debugDescription: debugDescription,
            sourceLocation: sourceLocation
        )
    }

    public static func valueNotFound(
        expectedTypeDescription: String,
        at structurePath: StructurePath? = nil,
        debugDescription: String? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        .init(
            kind: .valueNotFound(
                expectedTypeDescription: expectedTypeDescription
            ),
            structurePath: structurePath,
            debugDescription: debugDescription,
            sourceLocation: sourceLocation
        )
    }

    public static func dataCorrupted(
        at structurePath: StructurePath? = nil,
        debugDescription: String? = nil,
        underlyingError: UnderlyingError? = nil,
        sourceLocation: DeserializationError.SourceLocation? = nil
    ) -> DeserializationError {
        .init(
            kind: .dataCorrupted,
            structurePath: structurePath,
            debugDescription: debugDescription,
            underlyingError: underlyingError,
            sourceLocation: sourceLocation
        )
    }

    public static func unsupportedDeserializationType(_ description: String) -> DeserializationError {
        .unsupportedType(description)
    }
}

extension SerializationError {
    public static func invalidSerializedValue(
        valueDescription: String,
        at structurePath: StructurePath? = nil,
        debugDescription: String? = nil,
        underlyingError: UnderlyingError? = nil,
    ) -> SerializationError {
        .init(
            kind: .invalidValue(valueDescription: valueDescription),
            structurePath: structurePath,
            debugDescription: debugDescription,
            underlyingError: underlyingError
        )
    }

    public static func unsupportedSerializationType(_ description: String) -> SerializationError {
        .unsupportedType(description)
    }
}


extension SerializationError {
    static func unsupportedType(_ description: String) -> SerializationError {
        return .init(kind: .unsupportedType(expectedTypeDescription: description))
    }
}

extension DeserializationError {
    static func unsupportedType(_ description: String) -> DeserializationError {
        return .init(kind: .unsupportedType(expectedTypeDescription: description))
    }
}

extension DeserializationError.SourceLocation {
    public static func countingLinesAndColumns(
      upTo location: Int, in fullSource: borrowing RawSpan
    ) -> Self {
        precondition(0 <= location && location <= fullSource.byteCount)
        var index = 0
        var line = 1
        var col = 0
        let end = min(location + 1, fullSource.byteCount)
        while index < end {
            switch fullSource._loadByteUnchecked(index){
            case ._return:
                let next = index + 1
                if next <= location, fullSource._loadByteUnchecked(next) == ._newline {
                    index = next
                }
                line += 1
                col = 0
            case ._newline:
                line += 1
                col = 0
            default:
                col += 1
            }
            index &+= 1
        }
        return Self(line: line, column: col, byteOffset: location)
    }
}

extension DeserializationError.SourceLocation: CustomDebugStringConvertible {
    public var debugDescription: String {
        var result = ""
        var space: String {
            result.count == 0 ? "" : " "
        }
        if let line {
            result += "Line: \(line)"
        }
        if let column {
            result += space + "Column: \(column)"
        }
        if let byteOffset {
            result += space + "Offset: \(byteOffset)"
        }
        return result
    }
}

extension DeserializationError: CustomDebugStringConvertible {
    public var debugDescription: String {
        var components: [String] = []
        
        // Add the main error kind description
        switch kind {
        case .typeMismatch(let expectedTypeDescription, let actualValueDescription):
            components.append("Type mismatch: expected \(expectedTypeDescription), found \(actualValueDescription)")
        case .keyNotFound(let expectedKey):
            components.append("Key not found: \(expectedKey)")
        case .valueNotFound(let expectedTypeDescription):
            components.append("Value not found for type: \(expectedTypeDescription)")
        case .unknownKey(let key):
            components.append("Unknown key: \(key)")
        case .dataCorrupted:
            components.append("Data corrupted")
        case .unsupportedType(let expectedTypeDescription):
            components.append("Unsupported type: \(expectedTypeDescription)")
        case .custom(let description):
            components.append("Custom error: \(description)")
        }
        
        // Add serialization path if available
        if let structurePath = structurePath {
            components.append("at path: \(structurePath)")
        }
        
        // Add debug description if available and different from the main description
        if let debugDesc = self.userDebugDescription, !debugDesc.isEmpty {
            components.append("(\(debugDesc))")
        }
        
        // Add source location if available
        if let sourceLocation = sourceLocation {
            components.append("at \(sourceLocation.debugDescription)")
        }
        
        // Add underlying error if available
        if let underlyingError = underlyingError {
            components.append("underlying: \(underlyingError.description)")
        }
        
        return "DeserializationError: \(components.joined(separator: ", "))"
    }
}

extension SerializationError: CustomDebugStringConvertible {
    public var debugDescription: String {
        var components: [String] = []
        
        // Add the main error kind description
        switch kind {
        case .invalidValue(let valueDescription):
            components.append("Invalid value: \(valueDescription)")
        case .unsupportedType(let expectedTypeDescription):
            components.append("Unsupported type: \(expectedTypeDescription)")
        case .custom(let description):
            components.append("Custom error: \(description)")
        }
        
        // Add serialization path if available
        if let structurePath = structurePath {
            components.append("at path: \(structurePath)")
        }
        
        // Add debug description if available and different from the main description
        if let debugDesc = self.userDebugDescription, !debugDesc.isEmpty {
            components.append("(\(debugDesc))")
        }
        
        // Add underlying error if available
        if let underlyingError = underlyingError {
            components.append("underlying: \(underlyingError.description)")
        }
        
        return "SerializationError: \(components.joined(separator: ", "))"
    }
}
