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

#if canImport(CollectionsInternal)
internal import CollectionsInternal
#elseif canImport(OrderedCollections)
internal import OrderedCollections
#endif

public struct JSONPrimitiveDeserializer: JSONDeserializerProtocol {
    public typealias Options = JSONDeserializer.Options
    
    // Structures with container nesting deeper than this limit are not valid.
    @usableFromInline
    internal static var maximumRecursionDepth: Int { 512 }
    
    @usableFromInline
    internal var value: JSONPrimitive
    
    @usableFromInline
    internal let options: Options
    
    @usableFromInline
    internal var depth: Int
    
    public internal(set) var structurePath: StructurePath
    
    public init(keysAndValues: JSONIntermediateKeyValueStorage, structurePath: StructurePath) {
        self.value = .dictionary(keysAndValues.storage)
        self.options = keysAndValues.options
        self.structurePath = structurePath
        self.depth = 0
    }
    
    // TODO: Public?
    public init(value: JSONPrimitive, options: Options = .init()) {
        self.value = value
        self.options = options
        self.structurePath = .init([])
        self.depth = 0
    }
    
    @usableFromInline
    internal init(value: JSONPrimitive, options: Options, structurePath: StructurePath) {
        self.value = value
        self.options = options
        self.structurePath = structurePath
        self.depth = 0
    }
    
    @usableFromInline
    internal init(value: JSONPrimitive, options: Options, structurePath: StructurePath, depth: Int) {
        self.value = value
        self.options = options
        self.structurePath = structurePath
        self.depth = depth
    }
    
    public struct StructDeserializer: CommonDictionaryDeserializer, CommonStructDeserializer, JSONDictionaryDeserializer {
        public typealias FieldDeserializer = JSONPrimitiveDeserializer.FieldDeserializer
        public typealias ValueDeserializer = JSONPrimitiveDeserializer
        public typealias KeyDeserializer = JSONPrimitiveDeserializer
        
        internal var dictionary: OrderedDictionary<String, JSONPrimitive>
        
        internal let options: Options
        internal let depth: Int
        
        public let capacityHint: Int?
        public let structurePath: StructurePath
        
        init(elements: some Sequence<(key: String, value: JSONPrimitive)>, options: Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw DeserializationError(kind: .dataCorrupted, debugDescription: "Too many nested arrays or dictionaries")
            }
            
            // TODO: I'm not exactly convinced this is right. We're hiding duplicate fields from the client that they would have seen with the parser variant.
            self.dictionary = OrderedDictionary(elements, uniquingKeysWith: { (existing, new) in existing })
            self.capacityHint = self.dictionary.count
            self.options = options
            self.structurePath = structurePath
            self.depth = depth + 1
        }
        
        init(dictionary: OrderedDictionary<String, JSONPrimitive>, options: Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw DeserializationError(kind: .dataCorrupted, debugDescription: "Too many nested arrays or dictionaries")
            }
            
            self.dictionary = dictionary
            self.capacityHint = self.dictionary.count
            self.options = options
            self.structurePath = structurePath
            self.depth = depth + 1
        }
                
        public mutating func deserializeEachField(_ fieldDeserializerClosure: (inout FieldDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
            var fieldDeserializer = FieldDeserializer(string: "")
            var valueDeserializer = JSONPrimitiveDeserializer(value: .null, options: self.options, structurePath: self.structurePath.appending(""), depth: self.depth)
            while let (key, value) = dictionary.elements.first {
                fieldDeserializer.string = key
                valueDeserializer.value = value
                valueDeserializer.structurePath.replaceLast(with: key)
                try fieldDeserializerClosure(&fieldDeserializer)
                try valueDeserializerClosure(&valueDeserializer)
                dictionary.elements.removeFirst()
            }
        }
        
        public mutating func deserializeExpectedOrderField(required: Bool, matchingClosure: (UTF8Span) -> Bool, optimizedSafeStringKey: JSONSafeStringKey?, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            guard let (key, value) = dictionary.elements.first else {
                return !required
            }
            
            let matches: Bool
            if let safeStringKey = optimizedSafeStringKey {
                matches = key == safeStringKey.string.description
            } else {
                matches = matchingClosure(key.utf8Span)
            }
            
            guard matches else {
                return !required
            }
            
            var valueDeserializer = JSONPrimitiveDeserializer(value: value, options: self.options, structurePath: self.structurePath.appending(key), depth: self.depth)
            try valueDeserializerClosure(&valueDeserializer)
            dictionary.elements.removeFirst()
            
            return true
        }
        
        public mutating func deserializeExpectedOrderField(required: Bool, matchingClosure: (UTF8Span) -> Bool, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            return try deserializeExpectedOrderField(required: required, matchingClosure: matchingClosure, optimizedSafeStringKey: nil, andValue: valueDeserializerClosure)
        }

        public mutating func deserializeEachKeyAndValue(_ closure: (String, inout ValueDeserializer) throws(DeserializationError) -> Bool) throws(DeserializationError) {
            var valueDeserializer = JSONPrimitiveDeserializer(value: .null, options: self.options, structurePath: self.structurePath.appending(""), depth: self.depth)
            var stop = false
            while let (key, value) = dictionary.elements.first, !stop {
                valueDeserializer.structurePath.replaceLast(with: key)
                valueDeserializer.value = value
                stop = try closure(key, &valueDeserializer)
                dictionary.elements.removeFirst()
            }
        }
        
        public mutating func deserializeKeyAndValue(_ closure: (String, inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            guard let (key, value) = dictionary.elements.first else { return false }
            
            var valueDeserializer = JSONPrimitiveDeserializer(value: value, options: self.options, structurePath: self.structurePath.appending(key), depth: self.depth)
            try closure(key, &valueDeserializer)
            dictionary.elements.removeFirst()
            
            return true
        }
        
        public mutating func deserializeEachKey(_ keyDeserializationClosure: (inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
            var deserializer = JSONPrimitiveDeserializer(value: .null, options: self.options, structurePath: self.structurePath.appending(""))
            while let (key, value) = dictionary.elements.first {
                deserializer.structurePath.replaceLast(with: key)
                deserializer.value = .string(key)
                try keyDeserializationClosure(&deserializer)
                
                deserializer.value = value
                try valueDeserializerClosure(&deserializer)
                dictionary.elements.removeFirst()
            }
        }
        
        public mutating func deserializeKey(_ keyDeserializationClosure: (inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout JSONPrimitiveDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            guard let (key, value) = dictionary.elements.first else { return false }
            
            var deserializer = JSONPrimitiveDeserializer(value: .string(key), options: self.options, structurePath: self.structurePath.appending(key), depth: self.depth)
            try keyDeserializationClosure(&deserializer)
            
            deserializer.value = value
            try valueDeserializerClosure(&deserializer)
            dictionary.elements.removeFirst()
            
            return true
        }
        
        
        public mutating func withWrappingDeserializer<T>(_ closure: (inout ValueDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
            // TODO: Is this the right behavior with regards to the diictionary? Should we empty the dictionary after this?
            var subDeserializer = JSONPrimitiveDeserializer(value: .dictionary(Array(self.dictionary)), options: self.options, structurePath: self.structurePath, depth: self.depth)
            return try closure(&subDeserializer)
        }
        
        public func prepareIntermediateValueStorage() -> JSONIntermediateKeyValueStorage {
            .init(options: self.options)
        }
    }
    
    public struct FieldDeserializer: CommonFieldDeserializer, JSONFieldDeserializer {
        @usableFromInline
        internal var string: String
        
        @_alwaysEmitIntoClient
        @inlinable
        public func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T {
            return try T.field(for: string)
        }
        
        @inlinable
        public func matches(_ field: some DeserializationField) -> Bool {
            return field.matches(self.string)
        }
        
        public func matches(_ key: StaticString) -> Bool {
            return key.description == self.string
        }

    }
    
    public struct ArrayDeserializer: CommonArrayDeserializer, JSONArrayDeserializer {
        public typealias ElementDeserializer = JSONPrimitiveDeserializer
        
        let array: [JSONPrimitive]
        let options: JSONDeserializer.Options
        let depth: Int
        public let structurePath: StructurePath
        var elementStructurePath: StructurePath
        var idx: Int = 0
        
        init(array: [JSONPrimitive], options: JSONDeserializer.Options, structurePath: StructurePath, depth: Int = 0) throws(DeserializationError) {
            // Check depth limit before creating container
            guard depth < JSONPrimitiveDeserializer.maximumRecursionDepth else {
                throw DeserializationError(kind: .dataCorrupted, debugDescription: "Too many nested arrays or dictionaries")
            }
            
            self.array = array
            self.options = options
            self.structurePath = structurePath
            self.elementStructurePath = structurePath.appending(index: -1)
            self.depth = depth + 1
        }
        
        public var capacityHint: Int? {
            array.count
        }
                
        public mutating func deserializeNext<T: ~Copyable>(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T? {
            if idx == array.endIndex { return nil }
            let value = array[idx]
            idx += 1
            self.elementStructurePath.replaceLast(withIndex: idx)
            var deserializer = JSONPrimitiveDeserializer(value: value, options: options, structurePath: self.elementStructurePath, depth: self.depth)
            return try closure(&deserializer)
        }
        
        public mutating func deserializeEachElement(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
            var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: self.elementStructurePath, depth: self.depth)
            for value in array {
                deserializer.structurePath.incrementLast()
                deserializer.value = value
                try closure(&deserializer)
            }
        }
    }

    public mutating func deserializeStruct<T: ~Copyable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        guard case let .dictionary(elements) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }

        var deserializer = try StructDeserializer(elements: elements, options: self.options, structurePath: self.structurePath, depth: self.depth)
        return try closure(&deserializer)
    }
    
    public mutating func deserializeArray<T: ~Copyable>(_ closure: (inout ArrayDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        guard case let .array(array) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "array", at: self.structurePath)
        }

        var deserializer = try ArrayDeserializer(array: array, options: self.options, structurePath: self.structurePath, depth: self.depth)
        return try closure(&deserializer)
    }
    
    // MARK: - Enum Deserialization

    /// Deserializes an enum case from `{"caseName":{...}}` format using a two-phase callback pattern.
    public mutating func deserializeEnumCase<T: ~Copyable>(
        _ caseDeserializer: (inout FieldDeserializer) throws(DeserializationError) -> Void,
        associatedValues valueDeserializer: (inout StructDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        guard case let .dictionary(elements) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }

        guard elements.count == 1 else {
            throw DeserializationError.dataCorrupted(at: self.structurePath, debugDescription: "Expected exactly one key-value pair for enum case, has \(elements.count)")
        }

        let (caseName, caseValue) = elements.first!

        // Phase 1: deserialize the case field
        var fieldDeserializer = FieldDeserializer(string: caseName)
        try caseDeserializer(&fieldDeserializer)

        // Phase 2: deserialize associated values via struct deserializer
        guard case let .dictionary(associatedElements) = caseValue else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }

        var structDeserializer = try StructDeserializer(elements: associatedElements, options: self.options, structurePath: self.structurePath.appending(caseName), depth: self.depth)
        return try valueDeserializer(&structDeserializer)
    }
        
    // TODO: See below on [Element] deserializer for relevant comments.
    public mutating func deserialize<Key: StructureKeyRepresentable, Value: JSONDeserializable>(_: [Key:Value].Type, capacityHint: Int = 0) throws(DeserializationError) -> [Key:Value] {
        guard case let .dictionary(elements) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }
        
        let options = self.options
        var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: self.structurePath.appending(""), depth: self.depth)
        let mapped = try elements.map { pair throws(DeserializationError) in
            deserializer.structurePath.replaceLast(with: pair.key)
            deserializer.value = pair.value
            return (try Key.serializationStringKeyVisitor.visitString(pair.key), try deserializer.deserialize(Value.self))
        }
        return Dictionary(mapped, uniquingKeysWith: { (existing, new) in existing })
    }
        
    public mutating func deserialize<Element: JSONDeserializable>(_: [Element].Type, capacityHint: Int = 0) throws(DeserializationError) -> [Element] {
        guard case let .array(array) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "array", at: self.structurePath)
        }
        
        let options = self.options
        var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: self.structurePath.appending(index: -1), depth: self.depth)
        return try array.map { el throws(DeserializationError) in
            deserializer.structurePath.incrementLast()
            deserializer.value = el
            return try deserializer.deserialize(Element.self)
        }
    }
    
    public mutating func deserialize<Element: JSONDeserializableWithContext>(_: [Element].Type, context: inout Element.JSONDeserializationContext, capacityHint: Int = 0) throws(DeserializationError) -> [Element] {
        guard case let .array(array) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "array", at: self.structurePath)
        }
        
        let options = self.options
        var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: self.structurePath.appending(index: -1), depth: self.depth)
        return try array.map { el throws(DeserializationError) in
            deserializer.structurePath.incrementLast()
            deserializer.value = el
            return try deserializer.deserialize(Element.self, context: &context)
        }
    }
}

extension JSONPrimitiveDeserializer {
    public func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool {
        guard case let .bool(bool) = value else {
            throw value.typeMismatchError(expectedType: Bool.self, at: self.structurePath)
        }
        return bool
    }
    
    public func deserialize(_ hint: Int.Type) throws(DeserializationError) -> Int {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int8.Type) throws(DeserializationError) -> Int8 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int16.Type) throws(DeserializationError) -> Int16 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int32.Type) throws(DeserializationError) -> Int32 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Int64.Type) throws(DeserializationError) -> Int64 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt.Type) throws(DeserializationError) -> UInt {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt8.Type) throws(DeserializationError) -> UInt8 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt16.Type) throws(DeserializationError) -> UInt16 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt32.Type) throws(DeserializationError) -> UInt32 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: UInt64.Type) throws(DeserializationError) -> UInt64 {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Float.Type) throws(DeserializationError) -> Float {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_ hint: Double.Type) throws(DeserializationError) -> Double {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedType: hint, at: self.structurePath)
        }
        do {
            return try number[hint]
        } catch {
            fatalError("TODO: Wrap/convert error")
        }
    }
    
    public func deserialize(_: String.Type) throws(DeserializationError) -> String {
        guard case let .string(string) = value else {
            throw value.typeMismatchError(expectedType: String.self, at: self.structurePath)
        }
        return string
    }
    
    public func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        let string = try self.deserialize(String.self)
        return try visitor.visitString(string)
    }
    
    public func deserializeNumber() throws(DeserializationError) -> JSONPrimitive.Number {
        guard case let .number(number) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "number", at: self.structurePath)
        }
        return number
    }
    
    public func deserializeNil() throws(DeserializationError) -> Bool {
        return value == .null
    }
    
    public func deserializeOptional(_ closure: (inout Self) throws(DeserializationError) -> Void) throws(DeserializationError) {
        if try self.deserializeNil() {
            return
        }
        var copy = self
        try closure(&copy)
    }
    
    func deserializeUnhintedNumber<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V, number: JSONPrimitive.Number) throws(DeserializationError) -> V.DeserializedValue {
        // Check if the visitor wants arbitrary precision numbers
        if visitor.prefersArbitraryPrecisionNumbers {
            return try visitor.visitArbitraryPrecisionNumber(number.extendedPrecisionRepresentation.utf8Span)
        }
        
        return try deserializeUnhintedNumberCommon(visitor, number: number)
    }
    
    func deserializeUnhintedNumberCommon<V: DeserializationNumberVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V, number: JSONPrimitive.Number) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            return try number.visit(visitor)
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public func deserializeAny<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        switch value {
        case .string(let string):
            return try visitor.visitString(string)
        case .number(let number):
            return try deserializeUnhintedNumber(visitor, number: number)
        case .null:
            return try visitor.visitNone()
        case .bool(let bool):
            return try visitor.visit(bool)
        case .dictionary(let elements):
            var deserializer = try JSONPrimitiveDeserializer.StructDeserializer(elements: elements, options: self.options, structurePath: self.structurePath, depth: self.depth)
            return try visitor.visit(deserializer: &deserializer)
        case .array(let array):
            var deserializer = try JSONPrimitiveDeserializer.ArrayDeserializer(array: array, options: self.options, structurePath: self.structurePath, depth: self.depth)
            return try visitor.visit(deserializer: &deserializer)
        }
    }
    
    public func deserializeJSONPrimitive() -> JSONPrimitive {
        self.value
    }
    
    @inline(__always)
    @_alwaysEmitIntoClient
    public mutating func deserialize<T: JSONDeserializable & CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        @_transparent func asJSON<TAsJSON: JSONDeserializable & ~Copyable>(_ type: TAsJSON.Type) throws(DeserializationError) -> TAsJSON {
            try deserialize(TAsJSON.self)
        }
        return try asJSON(type)
    }
    
    public mutating func deserialize<T: CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        return try T.deserialize(from: &self)
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    public mutating func deserialize<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        // JSONPrimitiveDeserializer already has a JSONPrimitive, so we can directly create an AdaptorDecoder
        let deserializer = AdaptorDecoder(
            value: self.value,
            decoderContext: JSONPrimitive.DecoderContext(
                userInfo: [:], // JSONPrimitiveDeserializer doesn't currently track userInfo
                options: self.options
            ),
            codingPath: self.structurePath.toCodingKeys()
        )
        
        do {
            return try T(from: deserializer)
        } catch { fatalError("TODO: Wrap/convert error" ) }
    }
#endif
}

extension JSONPrimitiveDeserializer: CommonDeserializer {
    // TODO: Default implementation?
    public mutating func deserializeDictionary<T: ~Copyable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        try deserializeStruct(closure)
    }
    
    // TODO: These two methods might require the JSONDeserializable & CommonDeserializable technique for disambiguation. Also, consider `: Decodable`?
    public mutating func deserialize<Key: StructureKeyRepresentable & Hashable, Value: CommonDeserializable>(_: [Key : Value].Type, capacityHint: Int) throws(DeserializationError) -> [Key : Value] {
        guard case let .dictionary(elements) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "dictionary", at: self.structurePath)
        }
        
        let options = self.options
        var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: structurePath.appending(""), depth: self.depth)
        let mapped = try elements.map { pair throws(DeserializationError) in
            deserializer.structurePath.replaceLast(with: pair.key)
            deserializer.value = pair.value
            return (try Key.serializationStringKeyVisitor.visitString(pair.key), try deserializer.deserialize(Value.self))
        }
        return Dictionary(mapped, uniquingKeysWith: { (existing, new) in existing })
    }
    
    public mutating func deserialize<Element: CommonDeserializable>(_: [Element].Type, capacityHint: Int) throws(DeserializationError) -> [Element] {
        guard case let .array(array) = value else {
            throw value.typeMismatchError(expectedTypeDescription: "array", at: self.structurePath)
        }
        
        let options = self.options
        var deserializer = JSONPrimitiveDeserializer(value: .null, options: options, structurePath: structurePath.appending(index: -1), depth: self.depth)
        return try array.map { el throws(DeserializationError) in
            deserializer.structurePath.incrementLast()
            deserializer.value = el
            return try deserializer.deserialize(Element.self)
        }
    }
    
    // TODO: Default implementation?
    public var supportsDeserializeAny: Bool {
        true
    }
    
    public mutating func deserializeAny<V : CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        let result: V.DeserializedValue
        switch self.value {
        case .string:
            result = try self.deserializeString(visitor)
        case .dictionary:
            result = try self.deserializeDictionary { dictDeserializer throws(DeserializationError) in
                try visitor.visit(deserializer: &dictDeserializer)
            }
        case .array:
            result = try self.deserializeArray { seqDeserializer throws(DeserializationError) in
                try visitor.visit(deserializer: &seqDeserializer)
            }
        case .bool(let bool):
            result = try visitor.visit(bool)
        case .null:
            result = try visitor.visitNone()
        case .number(let number):
            result = try deserializeUnhintedNumberCommon(visitor, number: number)
        }
        return result
    }
    
    struct JSONPrimitiveStringByteIterator: JSONByteIterator {
        var iterator: String.UTF8View.Iterator
        
        init(string: String) {
            self.iterator = string.utf8.makeIterator()
        }
        
        mutating func nextByte() -> UInt8? {
            self.iterator.next()
        }
        
        func finish() {}
    }
    
    struct JSONPrimitiveArrayByteIterator: DeserializationBytesIterator {
        var iterator: [JSONPrimitive].Iterator
        
        mutating func next() throws(DeserializationError) -> UInt8? {
            guard let nextValue = iterator.next() else {
                return nil
            }
            do {
                return try nextValue.deserialize(UInt8.self)
            } catch {
                fatalError("TODO: Convert/wrap error")
            }
        }
    }
    
    
    public mutating func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            switch self.value {
            case .string(let string):
                var iterator = JSONBase64ByteIterator(iterator: JSONPrimitiveStringByteIterator(string: string))
                let result = try visitor.visitBytes(&iterator) ^^ .deserializationError
                try iterator.finish() ^^ .jsonError
                return result
            case .array(let array):
                var iterator = JSONPrimitiveArrayByteIterator(iterator: array.makeIterator())
                let result = try visitor.visitBytes(&iterator) ^^ .deserializationError
                return result
            default:
                throw .deserialization(self.value.typeMismatchError(expectedTypeDescription: "base64 string or byte array", at: self.structurePath))
            }
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public typealias DictionaryDeserializer = StructDeserializer
}

public struct JSONIntermediateKeyValueStorage {
    var storage: [(key: String, value: JSONPrimitive)] = .init()
    let options: JSONDeserializer.Options
    
    internal init(options: JSONDeserializer.Options) {
        self.options = options
    }
    
    public var isEmpty: Bool { storage.isEmpty }
    
    public mutating func append(_ pair: (key: String, value: JSONPrimitive)) {
        self.storage.append(pair)
    }
}

extension JSONPrimitive {
    @usableFromInline
    func typeMismatchError<T>(expectedType: T.Type, at path: StructurePath) -> DeserializationError {
        switch self {
        case .array(let array): DeserializationError.typeMismatch(expectedType: expectedType, actualValue: array, at: path)
        case .dictionary(let dict): DeserializationError.typeMismatch(expectedType: expectedType, actualValue: dict, at: path)
        case .bool(let bool): DeserializationError.typeMismatch(expectedType: expectedType, actualValue: bool, at: path)
        case .number(let number): DeserializationError.typeMismatch(expectedTypeDescription: "\(expectedType)", actualValueDescription: number.extendedPrecisionRepresentation)
        case .string(let string): DeserializationError.typeMismatch(expectedTypeDescription: "\(expectedType)", actualValueDescription: "\"\(string)\"")
        case .null: DeserializationError.typeMismatch(expectedTypeDescription: "\(expectedType)", actualValueDescription: "null")
        }
    }
    
    @usableFromInline
    func typeMismatchError(expectedTypeDescription: String, at path: StructurePath) -> DeserializationError {
        switch self {
        case .array(let array): DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: "\(array)", at: path)
        case .dictionary(let dict): DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: "\(dict)", at: path)
        case .bool(let bool): DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: bool.description, at: path)
        case .number(let number): DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: number.extendedPrecisionRepresentation)
        case .string(let string): DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: "\"\(string)\"")
        case .null: DeserializationError.typeMismatch(expectedTypeDescription: expectedTypeDescription, actualValueDescription: "null")
        }
    }
}
