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

// TODO: Sorting
// TODO: Pretty

public struct JSONSerializer {
    public struct Options {
        /// The strategy to use for non-JSON-conforming floating-point values (IEEE 754 infinity and NaN).
        public enum NonConformingFloatSerializationStrategy : Sendable {
            /// Throw upon encountering non-conforming values. This is the default strategy.
            case `throw`
            
            /// Serialize the values using the given representation strings.
            case convertToString(positiveInfinity: String, negativeInfinity: String, nan: String)
            
            private func _positiveInfinityOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw SerializationError.invalidSerializedValue(valueDescription: "infinity")
                case .convertToString(let positiveInfinity, _, _):
                    return positiveInfinity
                }
            }
            
            private func _negativeInfinityOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw SerializationError.invalidSerializedValue(valueDescription: "-infinity")
                case .convertToString(_, let negativeInfinity, _):
                    return negativeInfinity
                }
            }
            
            private func _nanOrThrow() throws(SerializationError) -> String {
                // TODO: How to add structurePath?
                switch self {
                case .throw: throw SerializationError.invalidSerializedValue(valueDescription: "NaN")
                case .convertToString(_, _, let nan):
                    return nan
                }
            }
            
            @inline(__always)
            internal func handleNonConformingFloat<T: BinaryFloatingPoint>(_ value: T) throws(SerializationError) -> String? {
                switch value {
                case T.infinity:
                    return try _positiveInfinityOrThrow()
                case -T.infinity:
                    return try _negativeInfinityOrThrow()
                default:
                    if value.isNaN {
                        return try _nanOrThrow()
                    }
                    return nil
                }
            }
        }
        
        var assumesTopLevelDictionary = false // TODO: Unimplemented
        internal var nonConformingFloatSerializationStrategy: NonConformingFloatSerializationStrategy
        internal var withoutEscapingSlashes: Bool
        internal var pretty: Bool
        
        // WORKAROUND: Nontrivial (existential container) field to work around
        // sil_movechecking_bug_missed_copy compiler bug.
        // Remove once the compiler bug is fixed.
        private let _compilerWorkaround: (any Sendable)? = nil
        
        public init(assumesTopLevelDictionary: Bool = false,
                    nonConformingFloatSerializationStrategy: NonConformingFloatSerializationStrategy = .throw,
                    withoutEscapingSlashes: Bool = false,
                    pretty: Bool = false
        ) {
            self.assumesTopLevelDictionary = assumesTopLevelDictionary
            self.nonConformingFloatSerializationStrategy = nonConformingFloatSerializationStrategy
            self.withoutEscapingSlashes = withoutEscapingSlashes
            self.pretty = pretty
        }
    }
    
    let options: Options
    
    public init(options: Options = .init()) {
        self.options = options
    }
    
    // TODO: Temporarily public
    
    @_disfavoredOverload
    public func serialize(_ value: borrowing some JSONSerializable & ~Copyable) throws(SerializationError) -> GrowableSerializationBytes {
        var rootNodeArray: InlineArray = [JSONDirectSerializer.StructurePathNode.root]
        var nodeSpan = rootNodeArray.mutableSpan
        return try nodeSpan.withUnsafeMutableBufferPointer { ptr throws(SerializationError) in
            var inner = JSONDirectSerializer(options: self.options, topStructurePathNode: ptr.baseAddress!)
            try value.serialize(to: &inner)
            return inner.takeBytes()
        }
    }
    
    // Inlinable so the client specializes the value's `serialize(to:)` for `JSONDirectSerializer`:
    // `CommonSerializable`'s requirement is generic over the serializer, and a call through the witness runs
    // its unspecialized body. The root setup stays out of line in `_serializeWithRootSerializer`.
    @_disfavoredOverload
    @inlinable
    public func serialize(_ value: borrowing some CommonSerializable & ~Copyable) throws(SerializationError) -> GrowableSerializationBytes {
        try _serializeWithRootSerializer { inner throws(SerializationError) in
            try value.serialize(to: &inner)
        }
    }

    @usableFromInline
    internal func _serializeWithRootSerializer(_ body: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) -> GrowableSerializationBytes {
        var rootNodeArray: InlineArray = [JSONDirectSerializer.StructurePathNode.root]
        var nodeSpan = rootNodeArray.mutableSpan
        return try nodeSpan.withUnsafeMutableBufferPointer { ptr throws(SerializationError) in
            var inner = JSONDirectSerializer(options: self.options, topStructurePathNode: ptr.baseAddress!)
            try body(&inner)
            return inner.takeBytes()
        }
    }
    
    // TODO: Replace with a more desirable span-based interface
    public func serialize<T: ~Copyable>(_ value: borrowing some JSONSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        let bytes: GrowableSerializationBytes = try self.serialize(value)
        return try resultSpanClosure(bytes.span.bytes)
    }
    
    public func serialize<T: ~Copyable>(_ value: borrowing some JSONSerializable & CommonSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        @_transparent func asJSON<TAsJSON: JSONSerializable & ~Copyable>(_ value: borrowing TAsJSON) throws(SerializationError) -> T {
            try self.serialize(value, resultSpanClosure)
        }
        return try asJSON(value)
    }
    
    @inlinable
    public func serialize<T: ~Copyable>(_ value: borrowing some CommonSerializable & ~Copyable, _ resultSpanClosure: (RawSpan) throws(SerializationError) -> T) throws(SerializationError) -> T {
        let bytes: GrowableSerializationBytes = try self.serialize(value)
        return try resultSpanClosure(bytes.span.bytes)
    }
}

extension UnsafeMutablePointer<JSONDirectSerializer.StructurePathNode> {
    mutating func unwindToParent() {
        switch self.pointee {
        case .root: fatalError("Can't unwind serialization path past root")
        case .array(_, parent: let ptr): self = ptr
        case .dictionary(_, parent: let ptr): self = ptr
        }
    }
}

public struct JSONDirectSerializer: CommonSerializer, ~Copyable, ~Escapable {
    enum StructurePathNode {
        case root
        case array(Int, parent: UnsafeMutablePointer<StructurePathNode>)
        // TODO: If/when we can make StructurePathNode: ~Escapable, I believe we can have `.dictionary` contain a `String` instead of a UTF8Span, which will avoid the cost of BOTH retain/release AND `.utf8Span`.
        case dictionary(UnsafeBufferPointer<UInt8>, parent: UnsafeMutablePointer<StructurePathNode>)
        
        @usableFromInline
        @inline(__always)
        static func newDictionaryNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .dictionary(UnsafeBufferPointer(_empty: ()), parent: parent)
        }
        
        @usableFromInline
        @inline(__always)
        static func newArrayNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .array(-1, parent: parent)
        }

        @inline(__always)
        mutating func setDictionaryKey(_ key: UTF8Span) {
            guard case .dictionary(_, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            key.span.withUnsafeBufferPointer {
                self = .dictionary($0, parent: parent)
            }
        }

        @inline(__always)
        mutating func incrementArrayIndex() {
            guard case .array(let idx, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            self = .array(idx + 1, parent: parent)
        }

        func printStructurePathAddrs() {
            switch self {
            case .root:
                print("root")
            case .array(_, let parent):
                parent.pointee.printStructurePathAddrs()
                print("array: \(parent)")
            case .dictionary(_, let parent):
                parent.pointee.printStructurePathAddrs()
                print("dict: \(parent)")
            }
        }
        
        var pathComponents: [StructurePath.Component] {
            switch self {
            case .root: return []
            case .dictionary(let buffer, let parentPtr):
                // TODO: Actually parse the JSON
                var components = parentPtr.pointee.pathComponents
                if buffer.baseAddress != nil {
                    components.append(.stringKey(String._tryFromUTF8(buffer)!))
                }
                return components
            case .array(let index, let parentPtr):
                var components = parentPtr.pointee.pathComponents
                if index != -1 {
                    components.append(.index(index))
                }
                return components
            }
        }
        
        var path: StructurePath {
            .init(self.pathComponents)
        }
    }

    typealias Options = JSONSerializer.Options

    private var state: State
    
    @_lifetime(immortal)
    internal init(options: Options, topStructurePathNode: UnsafeMutablePointer<StructurePathNode>) {
        let writer = JSONWriter(pretty: options.pretty, withoutEscapingSlashes: options.withoutEscapingSlashes)
        self.state = State(writer: writer, options: options, depth: 0, topStructurePathNode: topStructurePathNode)
    }
    
    @_lifetime(copy state)
    internal init(state: consuming State) {
        self.state = state
    }
    
    public var structurePath: StructurePath {
        state.currentTopStructurePathNode.pointee.path
    }

    public func printStructurePathAddrs() {
        self.state.currentTopStructurePathNode.pointee.printStructurePathAddrs()
    }
    
    consuming func takeBytes() -> GrowableSerializationBytes {
        return self.state.writer.data
    }
    
    public mutating func serializeNil() throws(SerializationError) {
        state.writer.write("null")
    }
    
    @_lifetime(self: copy self)
    public mutating func serialize(_ bool: Bool) throws(SerializationError) {
        if bool {
            state.writer.write("true")
        } else {
            state.writer.write("false")
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int8) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int16) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int32) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int64) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Int128) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt8) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt16) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt32) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt64) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: UInt128) throws(SerializationError) {
        value.withDecimalDescriptionSpan { self.state.writer.serializeSimpleStringContentsSpan($0) }
    }
    
    @inline(__always)
    @_lifetime(self: copy self)
    private mutating func serializeFloat<T: BinaryFloatingPoint & CustomStringConvertible>(_ value: T) throws(SerializationError) {
        if let string = try state.options.nonConformingFloatSerializationStrategy.handleNonConformingFloat(value) {
            self.state.writer.serializeString(string, checkForEscapes: false)
        } else {
            var description = value.description
            if description.hasSuffix(".0") {
                description.removeLast(2)
            }
            self.state.writer.serializeSimpleStringContents(description)
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Float) throws(SerializationError) {
        try serializeFloat(value)
    }
    
    @_lifetime(self: copy self)
    public mutating func serialize(_ value: Double) throws(SerializationError) {
        try serializeFloat(value)
    }
    @_lifetime(self: copy self)
    public mutating func serialize(arbitraryPrecisionNumber: UTF8Span) throws(SerializationError) {
        self.state.writer.serializeSimpleStringContentsSpan(arbitraryPrecisionNumber)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeString(_ string: String) throws(SerializationError) {
        state.writer.serializeString(string, checkForEscapes: true)
    }
    @_lifetime(self: copy self)
    public mutating func serializeString(_ span: UTF8Span) throws(SerializationError) {
        state.writer.serializeStringSpan(span, checkForEscapes: true)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeBytes(_ span: RawSpan) throws(SerializationError) {
        // TODO: Do we still need a "bytes serialization strategy"? TBH, this should probably be base64 by default? Would this be specified by a parameter, or globally on the serializer?
        // musli serializes bytes as an array. There's no configuration option. It probably relies on an attribute to force a base64 string.
        
        do {
            try state.writer.prepareForArray(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "bytes")
        }
        
        state.depth &+= 1
        defer {
            state.depth &-= 1
            state.writer.finishArray()
        }
        
        try span.withUnsafeBytes { bytes throws(SerializationError) in
            var byteIter = bytes.makeIterator()
            guard let first = byteIter.next() else {
                return
            }
            
            state.writer.prepareForArrayElement(first: true)
            try self.serialize(first)
            
            while let byte = byteIter.next() {
                state.writer.prepareForArrayElement(first: false)
                try self.serialize(byte)
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeBytes(_ bytes: [UInt8]) throws(SerializationError) {
        try self.serializeBytes(bytes.span.bytes)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeDictionary(_ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "dictionary")
        }

        var dictionaryNode: InlineArray = [
            StructurePathNode.dictionary(UnsafeBufferPointer(_empty: ()), parent: state.currentTopStructurePathNode)
        ]
        var nodeSpan = dictionaryNode.mutableSpan
        state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
            $0.baseAddress!
        }

        state.depth += 1
        var serializer = DictionarySerializer(wrappingSerializer: self)
        
        do {
            try closure(&serializer)
        } catch {
            self = serializer.takeSerializer()
            state.depth -= 1
            
            withExtendedLifetime(nodeSpan) {
                state.currentTopStructurePathNode.unwindToParent()
            }
            
            throw error
        }
        
        self = serializer.takeSerializer()
        state.depth -= 1
        self.state.writer.finishObject()
        
        withExtendedLifetime(nodeSpan) {
            state.currentTopStructurePathNode.unwindToParent()
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeArray(_ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        do {
            try state.writer.prepareForArray(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "array")
        }
        
        var arrayNode: InlineArray = [
            StructurePathNode.array(-1, parent: state.currentTopStructurePathNode)
        ]
        var nodeSpan = arrayNode.mutableSpan
        state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
            $0.baseAddress!
        }
        
        state.depth += 1
        var serializer = ArraySerializer(wrappingSerializer: self)
        
        do {
            try closure(&serializer)
        } catch {
            self = serializer.takeSerializer()
            state.depth -= 1
            
            withExtendedLifetime(nodeSpan) {
                state.currentTopStructurePathNode.unwindToParent()
            }
            
            throw error
        }
        
        self = serializer.takeSerializer()
        state.depth -= 1
        self.state.writer.finishArray()
        
        withExtendedLifetime(nodeSpan) {
            state.currentTopStructurePathNode.unwindToParent()
        }
    }
    
    // Overload for enums with no associated values.
    @_lifetime(self: copy self)
    public mutating func serializeEnumCase(_ name: UTF8Span) throws(SerializationError) {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "enum case named \(String(copying: name))")
        }
        state.depth += 1
        state.writer.prepareForObjectKey(first: true)
        state.writer.serializeStringSpan(name, checkForEscapes: true) // TODO: Make this parameterizable.
        state.writer.prepareForObjectValue()
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            state.depth -= 1
            throw error.at(self.structurePath, serializationValueDescription: "associated values for enum case named \(String(copying: name))")
        }
        state.writer.finishObject()
        state.depth -= 1
        state.writer.finishObject()
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeEnumCase(_ name: UTF8Span, associatedValueCount: Int, _ associatedValueClosure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        do {
            try state.writer.prepareForObject(depth: state.depth)
        } catch {
            throw error.at(self.structurePath, serializationValueDescription: "enum case named \(String(copying: name))")
        }
        state.depth += 1
        state.writer.prepareForObjectKey(first: true)
        state.writer.serializeStringSpan(name, checkForEscapes: true) // TODO: Make this parameterizable.
        
        state.writer.prepareForObjectValue()
        
        // Note: serializeStructFields will handle its own depth increment/decrement
        try self.serializeStructFields(count: associatedValueCount, associatedValueClosure)
        
        state.depth -= 1
        state.writer.finishObject()
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func serialize<Key: StructureKeyRepresentable, Value: JSONSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) -> Void {
        try serializeDictionary { dictSerializer throws(SerializationError) in
            for (key, value) in dictionary {
                try key.withSerializationStringUTF8Span { utf8Span throws(SerializationError) in
                    try dictSerializer.serialize(key: utf8Span, value: value)
                }
            }
        }
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func serialize<Key: StructureKeyRepresentable, Value: JSONSerializable & CommonSerializable>(_ dictionary: [Key:Value]) throws(SerializationError) -> Void {
        try serializeDictionary { dictSerializer throws(SerializationError) in
            for (key, value) in dictionary {
                try key.withSerializationStringUTF8Span { utf8Span throws(SerializationError) in
                    try dictSerializer.serialize(key: utf8Span) { valueSerializer throws(SerializationError) in
                        @_transparent func asJSON<TAsJSON: JSONSerializable & ~Copyable>(_ jsonValue: borrowing TAsJSON) throws(SerializationError) {
                            try valueSerializer.serialize(jsonValue)
                        }
                        try asJSON(value)
                    }
                }
            }
        }
    }
}

extension JSONDirectSerializer {
    struct State: ~Copyable, ~Escapable {
        let options: Options
        var writer: JSONWriter
        var depth: Int
        var currentTopStructurePathNode: UnsafeMutablePointer<StructurePathNode>
        
        @_lifetime(copy writer)
        init(writer: consuming JSONWriter, options: Options, depth: Int, topStructurePathNode: UnsafeMutablePointer<StructurePathNode>) {
            self.writer = writer
            self.options = options
            self.depth = depth
            self.currentTopStructurePathNode = topStructurePathNode
        }
    }
}

extension JSONDirectSerializer {
    public struct DictionarySerializer: CommonDictionarySerializer, CommonStructSerializer, ~Copyable, ~Escapable {
        public typealias KeySerializer = DictionaryKeySerializer
        public typealias ValueSerializer = JSONDirectSerializer
        
        var innerSerializer: JSONDirectSerializer
        var serializedFirstKey: Bool = false
        
        @_lifetime(copy wrappingSerializer)
        init(wrappingSerializer: consuming JSONDirectSerializer) {
            self.innerSerializer = wrappingSerializer
        }
        
        @_lifetime(copy self)
        consuming func takeSerializer() -> JSONDirectSerializer {
            return innerSerializer
        }
        
        @_lifetime(self: copy self)
        public mutating func serializeKey(keySerializer: (inout JSONDirectSerializer.DictionaryKeySerializer) throws(SerializationError) -> Void, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            innerSerializer.state.writer.prepareForObjectKey(first: !serializedFirstKey)
            try DictionaryKeySerializer.withWrapper(&innerSerializer, closure: keySerializer)
            
            serializedFirstKey = true
            
            innerSerializer.state.writer.prepareForObjectValue()
            try valueSerializer(&innerSerializer)
        }
        
        @inline(__always)
        @_alwaysEmitIntoClient
        @_lifetime(self: copy self)
        public mutating func serialize(key: UTF8Span, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            try self.serialize(key: key, checkForEscapes: true, valueSerializer: valueSerializer)
        }
        
        @_lifetime(self: copy self)
        public mutating func serialize(key: UTF8Span, checkForEscapes: Bool, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            innerSerializer.state.writer.prepareForObjectKey(first: !serializedFirstKey)
            innerSerializer.state.writer.serializeStringSpan(key, checkForEscapes: checkForEscapes)
            serializedFirstKey = true
            
            innerSerializer.state.writer.prepareForObjectValue()
            
            innerSerializer.state.currentTopStructurePathNode.pointee.setDictionaryKey(key)
            try valueSerializer(&innerSerializer)
        }
        
        public var structurePath: StructurePath {
            innerSerializer.structurePath
        }
    }
   
    public struct DictionaryKeySerializer: CommonSerializer, ~Copyable, ~Escapable {
        var innerSerializer: JSONDirectSerializer
        
        // TODO: Would prefer Never
        public typealias ArraySerializer = JSONDirectSerializer.ArraySerializer
        public typealias DictionarySerializer = JSONDirectSerializer.DictionarySerializer
        public typealias StructSerializer = JSONDirectSerializer.StructSerializer

        @_lifetime(self: copy self)
        public mutating func serializeString(_ string: String) throws(SerializationError) {
            try innerSerializer.serializeString(string)
            innerSerializer.state.currentTopStructurePathNode.pointee.setDictionaryKey(string.utf8Span)
        }
        
        @_lifetime(self: copy self)
        public mutating func serializeString(_ span: UTF8Span) throws(SerializationError) {
            try innerSerializer.serializeString(span)
            innerSerializer.state.currentTopStructurePathNode.pointee.setDictionaryKey(span)
        }
        
        // TODO: Integer implementations.
        
        public var structurePath: StructurePath {
            innerSerializer.structurePath
        }
        
        @_transparent
        @inline(__always)
        @_lifetime(serializer: copy serializer)
        static func withWrapper(_ serializer: inout JSONDirectSerializer, closure: (inout DictionaryKeySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            var wrapper = DictionaryKeySerializer(innerSerializer: serializer)
            do {
                try closure(&wrapper)
                serializer = wrapper.innerSerializer
            } catch {
                serializer = wrapper.innerSerializer
                throw error
            }
        }
    }
   
    public typealias StructSerializer = DictionarySerializer
}

// MARK: - Convenience Extensions for DictionarySerializer

extension JSONDirectSerializer.DictionarySerializer {
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize(key: String, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, checkForEscapes: true, valueSerializer: valueSerializer)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize(field: some SerializationField, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span, checkForEscapes: true, valueSerializer: valueSerializer)
        }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize(field: some JSONOptimizedSerializationField, valueSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try field.withUTF8Span { span throws(SerializationError) in
            try self.serialize(key: span, checkForEscapes: false, valueSerializer: valueSerializer)
        }
    }
    
    /// Convenience: serialize a JSONSerializable value for a key.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(key: UTF8Span, checkForEscapes: Bool = true, value: borrowing T) throws(SerializationError) {
        try self.serialize(key: key, checkForEscapes: checkForEscapes) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    /// Convenience: serialize a JSONSerializable value for a key.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(key: String, value: borrowing T) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, checkForEscapes: true, value: value)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(field: some SerializationField, value: borrowing T) throws(SerializationError) {
        try self.serialize(field: field) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(field: some JSONOptimizedSerializationField, value: borrowing T) throws(SerializationError) {
        try self.serialize(field: field) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
#if !hasFeature(Embedded)
    /// Convenience: serialize an Encodable value for a key.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(key: UTF8Span, checkForEscapes: Bool = true, value: T) throws(SerializationError) {
        try self.serialize(key: key, checkForEscapes: checkForEscapes) { serializer throws(SerializationError) in try serializer.serialize(value) }
    }
    
    /// Convenience: serialize an Encodable value for a key.
    @_disfavoredOverload
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(key: String, value: T) throws(SerializationError) {
        try self.serialize(key: key.utf8Span, checkForEscapes: true, value: value)
    }
#endif
}

extension JSONDirectSerializer {
    public struct ArraySerializer: CommonArraySerializer, ~Copyable, ~Escapable {
        var innerSerializer: JSONDirectSerializer
        var serializedFirstValue: Bool
        
        @_lifetime(copy state)
        init(serializedFirstValue: Bool = false, state: consuming State) {
            self.innerSerializer = JSONDirectSerializer(state: state)
            self.serializedFirstValue = serializedFirstValue
        }
        
        @_lifetime(copy wrappingSerializer)
        init(serializedFirstValue: Bool = false, wrappingSerializer: consuming JSONDirectSerializer) {
            self.innerSerializer = wrappingSerializer
            self.serializedFirstValue = serializedFirstValue
        }
        
        @_lifetime(copy self)
        consuming func takeSerializer() -> JSONDirectSerializer {
            return innerSerializer
        }
        
        @_lifetime(self: copy self)
        public mutating func serializeElement(_ elementSerializer: (inout JSONDirectSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
            innerSerializer.state.writer.prepareForArrayElement(first: !serializedFirstValue)
            serializedFirstValue = true
            
            innerSerializer.state.currentTopStructurePathNode.pointee.incrementArrayIndex()
            try elementSerializer(&innerSerializer)
        }

        public var structurePath: StructurePath {
            innerSerializer.structurePath
        }
    }
}

// MARK: - Convenience Extensions for ArraySerializer

extension JSONDirectSerializer.ArraySerializer {
    /// Convenience: serialize a JSONSerializable value.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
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

extension JSONDirectSerializer {
    @_lifetime(self: copy self)
    public mutating func serializeStructFields(count: Int?, _ closure: (inout StructSerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serializeDictionary(elementCount: count, closure)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeDictionary(elementCount _: Int?, _ closure: (inout DictionarySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serializeDictionary(closure)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeArray(elementCount _: Int?, _ closure: (inout ArraySerializer) throws(SerializationError) -> Void) throws(SerializationError) {
        try self.serializeArray(closure)
    }
    
    @_lifetime(self: copy self)
    public mutating func serializeBytes(_ bytes: some Sequence<UInt8>, count: Int?) throws(SerializationError) {
        // TODO: Use JSON Data serialization policy.
        try self.serializeArray { arraySerializer throws(SerializationError) in
            for byte in bytes {
                try arraySerializer.serialize(byte)
            }
        }
    }
}

// MARK: - Convenience Extensions for Context-based Serialization

extension JSONDirectSerializer {
    /// Convenience: serialize a JSONSerializable value using its default implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: &self)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & CommonSerializable & ~Copyable>(_ value: borrowing T) throws(SerializationError) {
        @_transparent func asJSON<TAsJSON: JSONSerializable & ~Copyable>(_ jsonValue: borrowing TAsJSON) throws(SerializationError) {
            try self.serialize(jsonValue)
        }
        return try asJSON(value)
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializable & CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        @_transparent func asJSON<TAsJSON: JSONSerializable>(_ jsonValue: borrowing TAsJSON) throws(SerializationError) {
            try self.serialize(jsonValue)
        }
        return try asJSON(value)
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func serialize<T: CommonSerializable>(_ value: borrowing T) throws(SerializationError) {
        try value.serialize(to: &self)
    }
    
    /// Convenience: serialize using an explicit context (inout version for stateful contexts).
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializableWithContext & ~Copyable>(_ value: borrowing T, context: inout T.JSONSerializationContext) throws(SerializationError) {
        try value.serialize(to: &self, context: &context)
    }
    
    /// Convenience: serialize using an explicit context (copyable version for static member syntax).
    /// This enables clean syntax: `serializer.serialize(date, context: .iso8601)`
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func serialize<T: JSONSerializableWithContext & ~Copyable>(_ value: borrowing T, context: T.JSONSerializationContext) throws(SerializationError) where T.JSONSerializationContext: Copyable {
        try value.serialize(to: &self, context: context)
    }
}

#if !hasFeature(Embedded)
// MARK: - Convenience Extension for Encodable support

extension JSONDirectSerializer {
    @_disfavoredOverload
    @_lifetime(self: copy self)
    public mutating func serialize<T: Encodable>(_ value: T) throws(SerializationError) {
        do {
            let serializer = AdaptorEncoder<JSONPrimitive>(encoderContext: .init(userInfo: [:], options: state.options), codingPath: self.structurePath.toCodingKeys())
            try serializer.encode(value)
            let encodedValue = serializer.encodedValue
            try encodedValue.serialize(to: &self)
        } catch {
            fatalError("TODO: Wrap/translate error")
        }
    }
}
#endif
