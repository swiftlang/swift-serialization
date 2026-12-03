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

#if canImport(CollectionsInternal)
internal import CollectionsInternal
#elseif canImport(BasicContainers)
internal import BasicContainers
#endif

// TODO: EMBEDDED: Don't use the `final class` Internals type for Embedded only. We shouldn't have the same typed-throws overhead there anyway.

public struct JSONParserDeserializer: JSONDeserializerProtocol, ~Escapable {
    @usableFromInline
    internal typealias Options = JSONDeserializer.Options
    
    // Structures with container nesting deeper than this limit are not valid.
    @usableFromInline
    internal static var maximumRecursionDepth: Int { 512 }
    
    @usableFromInline
    internal var state: ParserState
    
    @usableFromInline
    internal var midContainer: Bool
        
    @usableFromInline
    @_lifetime(copy state)
    init(state: ParserState, midContainer: Bool = false) {
        self.state = state
        self.midContainer = midContainer
    }
    
    public var structurePath: StructurePath {
        state.currentTopStructurePathNode.pointee.path
    }
    
    public typealias StructDeserializer = DictionaryDeserializer
    public struct DictionaryDeserializer: JSONDictionaryDeserializer, ~Escapable {
        public typealias FieldDeserializer = JSONParserDeserializer.FieldDeserializer
        public typealias ValueDeserializer = JSONParserDeserializer
        
        @usableFromInline
        var parserState: ParserState
                
        @usableFromInline
        @_lifetime(copy parserState)
        init(parserState: ParserState, midContainer: Bool) throws(JSONError) {
            // Only check depth and increment when creating a new container
            if !midContainer {
                // Check depth limit before creating container
                guard parserState.depth < JSONParserDeserializer.maximumRecursionDepth else {
                    throw JSONError.tooManyNestedArraysOrDictionaries()
                }
                
                self.parserState = parserState
                self.parserState.depth += 1
                
                let brace = try self.parserState.reader.consumeWhitespaceAndPeek()
                try self.parserState.reader.expectBeginningOfObject(brace)
                self.parserState.reader.moveReaderIndex(forwardBy: 1) // consume open brace
            } else {
                // For midContainer, just copy the state without depth changes
                self.parserState = parserState
            }
        }
        
        public var structurePath: StructurePath {
            parserState.currentTopStructurePathNode.pointee.path
        }
        
        @_lifetime(self: copy self)
        public mutating func deserializeExpectedOrderField(required: Bool, matchingClosure: (UTF8Span) -> Bool, optimizedSafeStringKey: JSONSafeStringKey?, andValue valueDeserializerClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            do throws(_JSONDeserializationError) {
                // The dictionary could be empty.
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return !required
                }
                
                _ = try parserState.reader.expectBeginningOfObjectKey(nextChar) ^^ .jsonError
                
                let savedPosition = parserState.reader.readOffset
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                let matches: Bool
                if let key = optimizedSafeStringKey {
                    matches = try parserState.reader.matchExpectedString(key.string) ^^ .jsonError
                } else {
                    let parsed = try parserState.reader.parsedStringContentAndTrailingQuote()
                    switch parsed {
                    case .span(let span):
                        matches = matchingClosure(span)
                    case .string(let str, _):
                        matches = matchingClosure(str.utf8Span)
                    }
                }
                
                guard matches, parserState.reader.read() == ._quote else {
                    parserState.reader.readOffset = savedPosition
                    return !required
                }
                
                let sourceKeyBytes: UnsafeRawBufferPointer = parserState.reader.bytes.extracting(unchecked: savedPosition+1..<parserState.reader.readOffset-1).withUnsafeBytes{ $0 }
                
                let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                
                // Cheating a bit, using the StaticString parameter for the key here.
                parserState.currentTopStructurePathNode.pointee.setDictionaryKey(sourceKeyBytes)
                
                let preValueOffset = self.parserState.reader.readOffset
                var valueDeserializer = JSONParserDeserializer(state: self.parserState)
                valueDeserializer.state.copyRelevantState(from: self.parserState)
                try valueDeserializerClosure(&valueDeserializer) ^^ .deserializationError
                if valueDeserializer.state.reader.readOffset == preValueOffset {
                    try valueDeserializer.state.skipValue() ^^ .deserializationError
                }
                self.parserState.copyRelevantState(from: valueDeserializer.state)
                
                // TODO: What about EOF for assumed dictionary contents.
                let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                switch next {
                case ._comma:
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
                    _ = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                case ._closebrace:
                    break // Wait for something else to consume brace
                default:
                    throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
                }
                
                return true
            } catch {
                switch error {
                case .json(let error):
                    throw error.at(self.structurePath)
                case .deserialization(let error):
                    throw error
                }
            }
        }
        
        @_lifetime(self: copy self)
        public mutating func deserializeEachField(_ fieldDeserializerClosure: (inout FieldDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializerClosure: (inout JSONParserDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
            
            do throws(_JSONDeserializationError) {
                // The dictionary could be empty.
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    return
                }
                
                // A single deserializer value that will be reused for each individual sub-value.
                var valueDeserializer = JSONParserDeserializer(state: self.parserState)
                var foundQuote = nextChar == ._quote
                var foundCloseBrace = false
                while !foundCloseBrace {
                    guard foundQuote else {
                        throw .json(JSONError.unexpectedCharacter(context: "at beginning of object key", ascii: parserState.reader.peek()!, location: parserState.reader.sourceLocation))
                    }
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                    
                    let key = try parserState.reader.parsedStringContentAndTrailingQuote()
                    var fieldDeserializer = FieldDeserializer(string: key)
                    try fieldDeserializerClosure(&fieldDeserializer) ^^ .deserializationError
                    
                    let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                    
                    parserState.currentTopStructurePathNode.pointee.setDictionaryKey(key.buffer)
                    
                    let preValueOffset = self.parserState.reader.readOffset
                    valueDeserializer.state.copyRelevantState(from: self.parserState)
                    try valueDeserializerClosure(&valueDeserializer) ^^ .deserializationError
                    if valueDeserializer.state.reader.readOffset == preValueOffset {
                        try valueDeserializer.state.skipValue() ^^ .deserializationError
                    }
                    self.parserState.copyRelevantState(from: valueDeserializer.state)
                    
                    // TODO: What about EOF for assumed dictionary contents.
                    let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    switch next {
                    case ._comma:
                        parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
                        
                        switch try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError {
                        case ._quote: foundQuote = true
                        case ._closebrace: foundCloseBrace = true
                        default: break
                        }
                    case ._closebrace:
                        foundCloseBrace = true
                    default:
                        throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
                    }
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
        
        // TODO: Take care of all this code duplication here and above--without sacrificing performance.
        @_lifetime(self: copy self)
        public mutating func deserializeEachKeyAndValue(_ closure: (String, inout ValueDeserializer) throws(DeserializationError) -> Bool) throws(DeserializationError) {
            do throws(_JSONDeserializationError) {
                // The dictionary could be empty.
                let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                if nextChar == ._closebrace {
                    // TODO: Can we support multiple flattens? When if the first invocation got everything and stopped on the close brace, the second one saw the close brace and consumed it, and then the third one sees data outside the object?
                    return
                }
                
                // A single deserializer value that will be reused for each individual sub-value.
                var valueDeserializer = JSONParserDeserializer(state: self.parserState)
                var foundQuote = nextChar == ._quote
                var foundCloseBrace = false
                while !foundCloseBrace {
                    guard foundQuote else {
                        throw .json(JSONError.unexpectedCharacter(context: "at beginning of object key", ascii: parserState.reader.peek()!, location: parserState.reader.sourceLocation))
                    }
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume open quote
                    
                    var key = ""
                    let keySpan: RawSpan
                    do throws(JSONError) { keySpan = try parserState.reader.parseStringContentAndTrailingQuote(&key) } catch { throw .json(error) }
                    
                    let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    try parserState.reader.expectObjectKeyValueColon(colon) ^^ .jsonError
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                    
                    // Update serialization path with the key
                    keySpan.withUnsafeBytes {
                        parserState.currentTopStructurePathNode.pointee.setDictionaryKey($0)
                    }
                    
                    let preValueOffset = self.parserState.reader.readOffset
                    valueDeserializer.state.copyRelevantState(from: self.parserState)
                    let stopped = try closure(key, &valueDeserializer) ^^ .deserializationError
                    if valueDeserializer.state.reader.readOffset == preValueOffset {
                        try valueDeserializer.state.skipValue() ^^ .deserializationError
                    }
                    self.parserState.copyRelevantState(from: valueDeserializer.state)
                    
                    // TODO: What about EOF for assumed dictionary contents.
                    let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    switch next {
                    case ._comma:
                        parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
                        
                        switch try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError {
                        case ._quote: foundQuote = true
                        case ._closebrace: foundCloseBrace = true
                        default: break
                        }
                    case ._closebrace:
                        foundCloseBrace = true
                    default:
                        throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
                    }
                    
                    // If stopped, exit loop by returning early, before potentially consuming a close brace. Parser should be queued up to the next quote or the close brace.
                    if stopped { return }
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
        
        @_lifetime(self: copy self)
        public mutating func deserializeKeyAndValue(_ closure: (String, inout JSONParserDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
            var key: String = ""
            return try self.deserializeKey { keyDeserializer throws(DeserializationError) in
                key = try keyDeserializer.deserialize(String.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                try closure(key, &valueDeserializer)
            }
        }
        
        @_lifetime(self: copy self)
        public mutating func withWrappingDeserializer<T>(_ closure: (inout ValueDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
            var deserializer = JSONParserDeserializer(state: self.parserState, midContainer: true)
            let result = try closure(&deserializer)
            self.parserState.copyRelevantState(from: deserializer.state)
            return result
        }
        
        public func prepareIntermediateValueStorage() -> JSONIntermediateKeyValueStorage {
            .init(options: self.parserState.options[])
        }
        
        @usableFromInline
        @_lifetime(self: copy self)
        internal mutating func _finish() throws(DeserializationError) {
            // In many cases we may have already fouund the close brace. If we haven't, then we have to deserialize and skip value any remaining values.
            if parserState.reader.peek() != ._closebrace {
                try self.deserializeEachField { _ in /* do nothing */ } andValue: { _ in /* do nothing */ }
                assert(parserState.reader.peek() == ._closebrace)
            }
            parserState.reader.moveReaderIndex(forwardBy: 1) // consume close brace
            parserState.depth -= 1
        }
    }
    
    public struct FieldDeserializer: JSONFieldDeserializer, ~Escapable {
        @usableFromInline
        let string: ParserState.DocumentReader.ParsedString
        
        @_lifetime(copy string)
        init(string: ParserState.DocumentReader.ParsedString) {
            self.string = string
        }
        
        @_alwaysEmitIntoClient
        @inlinable
        public func deserialize<T: DeserializationField>(_: T.Type) throws(DeserializationError) -> T {
            switch string {
            case .span(let span):
                return try T.field(for: span)
            case .string(let string, _):
                return try T.field(for: string)
            }
        }
        
        @_alwaysEmitIntoClient
        public func matches(_ field: some DeserializationField) -> Bool {
            switch string {
            case .span(let span):
                field.matches(span)
            case .string(let string, _):
                field.matches(string)
            }
        }
        
        // TODO: Only testing this because the above don't appear to inline like I want.
        @_alwaysEmitIntoClient
        public func matches(_ key: StaticString) -> Bool {
            switch string {
            case .span(let span):
                return span.span.withUnsafeBufferPointer { buff in
                    guard key.utf8CodeUnitCount == buff.count else {
                        return false
                    }
                    return memcmp(key.utf8Start, buff.baseAddress!, key.utf8CodeUnitCount) == 0
                }
            case .string(let string, _):
                return key.description == string
            }
        }
    }
    
    public struct ArrayDeserializer: JSONArrayDeserializer, ~Escapable {
        public typealias ElementDeserializer = JSONParserDeserializer
        
        var innerParser: JSONParserDeserializer
        var hasNext: Bool
        
        @_lifetime(copy parserState)
        init(parserState: ParserState, midContainer: Bool) throws(JSONError) {
            self.innerParser = .init(state: parserState)
            
            if !midContainer {
                // Check depth limit before creating container
                guard parserState.depth < JSONParserDeserializer.maximumRecursionDepth else {
                    throw JSONError.tooManyNestedArraysOrDictionaries()
                }
                
                self.innerParser.state.depth += 1
                try innerParser.parseArrayBeginning()
            }
            hasNext = try innerParser.prepareForArrayElement(first: true, consumingCloseBracket: false)
        }
        
        public var structurePath: StructurePath {
            innerParser.structurePath
        }
        
        @_lifetime(self: copy self)
        public mutating func deserializeNext<T: ~Copyable>(_ closure: (inout JSONParserDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T? {
            do throws(_JSONDeserializationError) {
                guard hasNext else {
                    return nil
                }
                let result = try closure(&innerParser) ^^ .deserializationError
                hasNext = try innerParser.prepareForArrayElement(first: false, consumingCloseBracket: false) ^^ .jsonError
                self.innerParser.state.currentTopStructurePathNode.pointee.incrementArrayIndex()
                return result
            } catch {
                switch error {
                case .json(let error):
                    throw error.at(self.structurePath)
                case .deserialization(let error):
                    throw error
                }
            }
        }
        
        @_lifetime(self: copy self)
        public mutating func deserializeEachElement(_ closure: (inout ElementDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
            // noop for empty array
            guard hasNext else { return }
            do throws(_JSONDeserializationError) {
                repeat {
                    self.innerParser.state.currentTopStructurePathNode.pointee.incrementArrayIndex()
                    try closure(&innerParser) ^^ .deserializationError
                } while try self.innerParser.prepareForArrayElement(first: false, consumingCloseBracket: false) ^^ .jsonError
                hasNext = false
            } catch {
                switch error {
                case .json(let error):
                    throw error.at(self.structurePath)
                case .deserialization(let error):
                    throw error
                }
            }
        }
        
        @_lifetime(self: copy self)
        internal mutating func _finish() throws(DeserializationError) {
            while let _ = try deserializeNext(BlackHoleDeserializable.self) { }
            self.innerParser.finishArray()
        }
    }
    


    @_lifetime(self: copy self)
    public mutating func deserializeStruct<T: ~Copyable>(_ closure: (inout StructDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var dictionaryNode: InlineArray = [
            StructurePathNode.newDictionaryNode(withParent: state.currentTopStructurePathNode)
        ]
        var nodeSpan = dictionaryNode.mutableSpan
        state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
            $0.baseAddress!
        }
        defer {
            withExtendedLifetime(nodeSpan) {
                state.currentTopStructurePathNode.unwindToParent()
            }
        }
        
        do throws(_JSONDeserializationError) {
            var deserializer: StructDeserializer
            do throws(JSONError) { deserializer = try StructDeserializer(parserState: self.state, midContainer: self.midContainer) } catch { throw .json(error) }
            let result = try closure(&deserializer) ^^ .deserializationError
            if !midContainer {
                try deserializer._finish() ^^ .deserializationError
            }
            self.state.copyRelevantState(from: deserializer.parserState)
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeDictionary<T: ~Copyable>(_ closure: (inout DictionaryDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        try self.deserializeStruct(closure)
    }
    
    
    @_lifetime(self: copy self)
    public mutating func deserializeArray<T: ~Copyable>(_ closure: (inout ArrayDeserializer) throws(DeserializationError) -> T) throws(DeserializationError) -> T {
        var arrayNode: InlineArray = [
            StructurePathNode.newArrayNode(withParent: state.currentTopStructurePathNode)
        ]
        var nodeSpan = arrayNode.mutableSpan
        state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
            $0.baseAddress!
        }
        defer {
            withExtendedLifetime(nodeSpan) {
                state.currentTopStructurePathNode.unwindToParent()
            }
        }
        
        do throws(_JSONDeserializationError) {
            var deserializer: ArrayDeserializer
            do throws(JSONError) { deserializer = try ArrayDeserializer(parserState: self.state, midContainer: self.midContainer) } catch { throw .json(error) }
            let result = try closure(&deserializer) ^^ .deserializationError
            // TODO: Test if not all elements parsed.
            try deserializer._finish() ^^ .deserializationError
            self.state.copyRelevantState(from: deserializer.innerParser.state)
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    // MARK: - Enum Deserialization

    /// Deserializes an enum case from `{"caseName":{...}}` format using a two-phase callback pattern.
    ///
    /// Phase 1: Parses the outer `{`, reads the case name key, and calls `caseDeserializer`.
    /// Phase 2: Parses the `:`, then calls `valueDeserializer` with a struct deserializer for the
    /// associated values (which may be empty `{}`).
    @_lifetime(self: copy self)
    public mutating func deserializeEnumCase<T: ~Copyable>(
        _ caseDeserializer: (inout FieldDeserializer) throws(DeserializationError) -> Void,
        associatedValues valueDeserializer: (inout StructDeserializer) throws(DeserializationError) -> T
    ) throws(DeserializationError) -> T {
        // Check depth limit before creating container
        guard state.depth < Self.maximumRecursionDepth else {
            throw JSONError.tooManyNestedArraysOrDictionaries(location: state.reader.sourceLocation).at(self.structurePath)
        }

        // Set up serialization path node for the enum wrapper dictionary
        var outerDictionaryNode: InlineArray = [
            StructurePathNode.newDictionaryNode(withParent: state.currentTopStructurePathNode)
        ]
        var outerNodeSpan = outerDictionaryNode.mutableSpan
        state.currentTopStructurePathNode = outerNodeSpan.withUnsafeMutableBufferPointer {
            $0.baseAddress!
        }
        defer {
            withExtendedLifetime(outerNodeSpan) {
                state.currentTopStructurePathNode.unwindToParent()
            }
        }

        state.depth += 1
        defer { state.depth -= 1 }

        do throws(_JSONDeserializationError) {
            // Parse opening brace
            let openBrace = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            guard openBrace == ._openbrace else {
                throw .json(JSONError.unexpectedCharacter(context: "expecting enum object", ascii: openBrace, location: state.reader.sourceLocation))
            }
            state.reader.moveReaderIndex(forwardBy: 1)

            // Parse the case name (key)
            let openQuote = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            guard openQuote == ._quote else {
                throw .json(JSONError.unexpectedCharacter(context: "expecting enum case name", ascii: openQuote, location: state.reader.sourceLocation))
            }
            state.reader.moveReaderIndex(forwardBy: 1)

            let caseName = try state.reader.parsedStringContentAndTrailingQuote()

            // Update serialization path with case name
            state.currentTopStructurePathNode.pointee.setDictionaryKey(caseName.buffer)

            // Phase 1: deserialize the case field
            var fieldDeserializer = FieldDeserializer(string: caseName)
            try caseDeserializer(&fieldDeserializer) ^^ .deserializationError

            // Parse colon
            let colon = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            guard colon == ._colon else {
                throw .json(JSONError.unexpectedCharacter(context: "after enum case name", ascii: colon, location: state.reader.sourceLocation))
            }
            state.reader.moveReaderIndex(forwardBy: 1)

            // Phase 2: deserialize associated values via struct deserializer
            var innerDeserializer: StructDeserializer
            do throws(JSONError) { innerDeserializer = try StructDeserializer(parserState: state, midContainer: false) } catch { throw .json(error) }
            let result = try valueDeserializer(&innerDeserializer) ^^ .deserializationError
            try innerDeserializer._finish() ^^ .deserializationError

            state.copyRelevantState(from: innerDeserializer.parserState)

            // Parse closing brace of outer object
            let next = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            let foundCloseBrace: Bool
            switch next {
            case ._comma:
                state.reader.moveReaderIndex(forwardBy: 1)
                foundCloseBrace = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError == ._closebrace
            case ._closebrace:
                foundCloseBrace = true
            default:
                foundCloseBrace = false
            }

            guard foundCloseBrace else {
                throw .json(JSONError.unexpectedCharacter(context: "after enum object", ascii: next, location: state.reader.sourceLocation))
            }
            state.reader.moveReaderIndex(forwardBy: 1)

            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func parseDictionaryBeginning() throws(JSONError) {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        try state.reader.expectBeginningOfObject(byte)
        state.reader.moveReaderIndex(forwardBy: 1) // Consume open brace.
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForDictKey(first: Bool) throws(JSONError) -> Bool {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        switch (first, byte) {
        case (_, ._closebrace):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume close brace.
            return false
        case (false, ._comma):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume comma.
            let nextChar = try state.reader.consumeWhitespaceAndPeek()
            if try state.reader.expectBeginningOfObjectKey(nextChar, orEndOfObjectAfterTrailingQuote: true) == false {
                state.reader.moveReaderIndex(forwardBy: 1) // Consume close brace.
                return false
            }
            fallthrough // to quote
        case (true, ._quote):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume quote.
            return true
        default:
            throw .unexpectedCharacter(context: "in object", ascii: byte, location: state.reader.sourceLocation)
        }
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForDictValue() throws(JSONError) {
        let colon = try state.reader.consumeWhitespaceAndPeek()
        try state.reader.expectObjectKeyValueColon(colon)
        state.reader.moveReaderIndex(forwardBy: 1) // consume colon
    }
    
    // TODO: See below on [Element] deserializer for relevant comments.
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserialize<Key: StructureKeyRepresentable, Value: JSONDeserializable>(_: [Key:Value].Type, capacityHint: Int = 0) throws(DeserializationError) -> [Key:Value] {
        do throws(_JSONDeserializationError) {
            try parseDictionaryBeginning() ^^ .jsonError
            
            guard try prepareForDictKey(first: true) ^^ .jsonError else {
                return [:]
            }
            
            var result = [Key:Value]()
            if capacityHint > 0 {
                result.reserveCapacity(capacityHint)
            }
            
            // TODO: Append to serializationpath.
            
            repeat {
                let parsed = try state.reader.parsedStringContentAndTrailingQuote()
                let key = switch parsed {
                case .span(let span):
                    try Key.serializationStringKeyVisitor.visitUTF8Bytes(span) ^^ .deserializationError
                case .string(let string, _):
                    try Key.serializationStringKeyVisitor.visitString(string) ^^ .deserializationError
                }
                try prepareForDictValue() ^^ .jsonError
                let value = try self.deserialize(Value.self) ^^ .deserializationError
                result[key] = value
            } while try prepareForDictKey(first: false) ^^ .jsonError
            
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.addingIfNecessary(structurePath: self.structurePath)
            }
        }
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func parseArrayBeginning() throws(JSONError) {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        try state.reader.expectBeginningOfArray(byte)
        state.reader.moveReaderIndex(forwardBy: 1) // Consume open bracket.
    }
    
    @usableFromInline
    @_lifetime(self: copy self)
    internal mutating func prepareForArrayElement(first: Bool, consumingCloseBracket: Bool = true) throws(JSONError) -> Bool {
        let byte = try state.reader.consumeWhitespaceAndPeek()
        switch (first, byte) {
        case (_, ._closebracket):
            if consumingCloseBracket {
                state.reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
            }
            return false
        case (false, ._comma):
            state.reader.moveReaderIndex(forwardBy: 1) // Consume comma
            if try state.reader.consumeWhitespaceAndPeek() == ._closebracket {
                if consumingCloseBracket {
                    state.reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
                }
                return false
            }
            return true
        case (true, _):
            return true
        default:
            throw .unexpectedCharacter(context: "in array", ascii: byte, location: state.reader.sourceLocation)
        }
    }
    
    @_lifetime(self: copy self)
    internal mutating func finishArray() {
        assert(state.reader.peek() == ._closebracket)
        state.reader.moveReaderIndex(forwardBy: 1) // Consume close bracket
        state.depth -= 1
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserialize<Element: JSONDeserializable>(_: [Element].Type, capacityHint: Int = 0) throws(DeserializationError) -> [Element] {
        do throws(_JSONDeserializationError) {
            try parseArrayBeginning() ^^ .jsonError
            
            guard try prepareForArrayElement(first: true) ^^ .jsonError else {
                return []
            }
            
            var result = [Element]()
            if capacityHint > 0 {
                result.reserveCapacity(capacityHint)
            }
            
            var arrayNode: InlineArray = [
                StructurePathNode.array(-1, parent: state.currentTopStructurePathNode)
            ]
            var nodeSpan = arrayNode.mutableSpan
            state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
                $0.baseAddress!
            }
            defer {
                withExtendedLifetime(nodeSpan) {
                    state.currentTopStructurePathNode.unwindToParent()
                }
            }
            
            repeat {
                state.currentTopStructurePathNode.pointee.incrementArrayIndex()
                
                let value = try self.deserialize(Element.self) ^^ .deserializationError
                result.append(value)
            } while try prepareForArrayElement(first: false) ^^ .jsonError
            
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserialize<Element: JSONDeserializableWithContext>(_: [Element].Type, context: inout Element.JSONDeserializationContext, capacityHint: Int = 0) throws(DeserializationError) -> [Element] {
        do throws(_JSONDeserializationError) {
            try parseArrayBeginning() ^^ .jsonError
            
            guard try prepareForArrayElement(first: true) ^^ .jsonError else {
                return []
            }
            
            var result = [Element]()
            if capacityHint > 0 {
                result.reserveCapacity(capacityHint)
            }
            
            var arrayNode: InlineArray = [
                StructurePathNode.array(-1, parent: state.currentTopStructurePathNode)
            ]
            var nodeSpan = arrayNode.mutableSpan
            state.currentTopStructurePathNode = nodeSpan.withUnsafeMutableBufferPointer {
                $0.baseAddress!
            }
            defer {
                withExtendedLifetime(nodeSpan) {
                    state.currentTopStructurePathNode.unwindToParent()
                }
            }
            
            repeat {
                state.currentTopStructurePathNode.pointee.incrementArrayIndex()
                
                let value = try Element.deserialize(from: &self, context: &context) ^^ .deserializationError
                result.append(value)
            } while try prepareForArrayElement(first: false) ^^ .jsonError
            
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func _finishDeserialize() throws(DeserializationError) {
        do throws(JSONError) {
            if let nonWhitespace = try state.reader.consumeWhitespaceAndPeek(allowingEOF: true) {
                throw JSONError.unexpectedCharacter(context: "after top-level values", ascii: nonWhitespace, location: state.reader.sourceLocation)
            }
        } catch {
            throw error.at(.init([]))
        }
    }
}

extension JSONParserDeserializer {
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_: Bool.Type) throws(DeserializationError) -> Bool {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                return try state.reader.readBool() ^^ .jsonError
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "boolean"))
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
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int.Type) throws(DeserializationError) -> Int {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int8.Type) throws(DeserializationError) -> Int8 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int16.Type) throws(DeserializationError) -> Int16 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int32.Type) throws(DeserializationError) -> Int32 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int64.Type) throws(DeserializationError) -> Int64 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Int128.Type) throws(DeserializationError) -> Int128 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt.Type) throws(DeserializationError) -> UInt {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt8.Type) throws(DeserializationError) -> UInt8 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt16.Type) throws(DeserializationError) -> UInt16 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt32.Type) throws(DeserializationError) -> UInt32 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt64.Type) throws(DeserializationError) -> UInt64 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }

    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: UInt128.Type) throws(DeserializationError) -> UInt128 {
        do {
            try state.reader.consumeWhitespaceAndPeek()
        } catch {
            throw error.at(self.structurePath)
        }
        return try state.deserialize(hint)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Float.Type) throws(DeserializationError) -> Float {
        do throws(_JSONDeserializationError) {
            _ = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            return try state.deserialize(hint) ^^ .deserializationError
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_ hint: Double.Type) throws(DeserializationError) -> Double {
        do throws(_JSONDeserializationError) {
            _ = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            return try state.deserialize(hint) ^^ .deserializationError
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize(_: String.Type) throws(DeserializationError) -> String {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume start quote.
                var key = ""
                do throws(JSONError) { _ = try state.reader.parseStringContentAndTrailingQuote(&key) } catch { throw .json(error) }
                return key
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "string"))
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
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserializeString<V: DeserializationStringVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume start quote.
                let parsed = try state.reader.parsedStringContentAndTrailingQuote()
                switch parsed {
                case .span(let span):
                    return try visitor.visitUTF8Bytes(span) ^^ .deserializationError
                case .string(let string, _):
                    return try visitor.visitString(string) ^^ .deserializationError
                }
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "string"))
            }
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.addingIfNecessary(structurePath: self.structurePath)
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeNumber() throws(DeserializationError) -> JSONPrimitive.Number {
        do throws(_JSONDeserializationError) {
            _ = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            let start = state.reader.readOffset
            let (_, _) = state.reader.skipNumber()
            let end = state.reader.readOffset
            guard end > start else {
                throw .deserialization(state.deserializationError(expectedTypeDescription: "number"))
            }
            let span = state.reader.bytes.extracting(unchecked: start..<end)
            let utf8Span = UTF8Span(unchecked: .init(_bytes: span), isKnownASCII: true)
            return .init(extendedPrecisionRepresentation: String(copying: utf8Span))
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.addingIfNecessary(structurePath: self.structurePath)
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeNil() throws(DeserializationError) -> Bool {
        do {
            let byte = try state.reader.consumeWhitespaceAndPeek()
            switch byte {
            case UInt8(ascii: "n"):
                return try state.reader.matchExpectedString("null")
            default:
                return false
            }
        } catch {
            throw error.at(self.structurePath)
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeOptional(_ closure: (inout Self) throws(DeserializationError) -> Void) throws(DeserializationError) {
        if try self.deserializeNil() {
            return
        }
        try closure(&self)
    }

    @_lifetime(self: copy self)
    public mutating func deserializeAny<V: JSONDeserializationVisitor & ~Copyable & ~Escapable>(_ visitor: borrowing V) throws(DeserializationError) -> V.DeserializedValue {
        // TODO: Add serialization path
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            let result: V.DeserializedValue
            switch byte {
            case ._quote:
                result = try self.deserializeString(visitor) ^^ .deserializationError
            case ._openbrace:
                result = try self.deserializeDictionary { dictDeserializer throws(DeserializationError) in
                    try visitor.visit(deserializer: &dictDeserializer)
                } ^^ .deserializationError
            case ._openbracket:
                result = try self.deserializeArray { seqDeserializer throws(DeserializationError) in
                    try visitor.visit(deserializer: &seqDeserializer)
                } ^^ .deserializationError
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                let bool = try state.reader.readBool() ^^ .jsonError
                result = try visitor.visit(bool) ^^ .deserializationError
            case UInt8(ascii: "n"):
                try state.reader.readNull() ^^ .jsonError
                result = try visitor.visitNone() ^^ .deserializationError
            case UInt8(ascii: "-"):
                result = try state.deserializeUnhintedNumber(visitor, isNegative: true) ^^ .deserializationError
            case _asciiNumbers:
                result = try state.deserializeUnhintedNumber(visitor, isNegative: false) ^^ .deserializationError
            case ._space, ._return, ._newline, ._tab:
                fatalError("Expected that all white space is consumed")
            default:
                throw .json(JSONError.unexpectedCharacter(ascii: byte, location: state.reader.sourceLocation))
            }
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeJSONPrimitive() throws(DeserializationError) -> JSONPrimitive {
        return try deserializeAny(JSONElementVisitor())
    }
    
#if !hasFeature(Embedded)
    @_disfavoredOverload
    @_lifetime(self: copy self)
    public mutating func deserialize<T: Decodable>(_ t: T.Type) throws(DeserializationError) -> T {
        // First deserialize into a JSONPrimitive
        let jsonValue = try self.deserializeJSONPrimitive()
        
        // Create an AdaptorDecoder with the JSONPrimitive
        let deserializer = AdaptorDecoder(
            value: jsonValue,
            decoderContext: JSONPrimitive.DecoderContext(
                userInfo: [:], // JSONParserDeserializer doesn't currently track userInfo
                options: self.state.options[]
            ),
            codingPath: self.structurePath.toCodingKeys()
        )
        
        do {
            return try T(from: deserializer)
        } catch {
            fatalError("TODO: Convert/wrap error")
        }
    }
#endif
}

extension JSONParserDeserializer {
    private struct JSONElementVisitor: JSONDeserializationVisitor {
        typealias DeserializedValue = JSONPrimitive

        func visit(deserializer: inout some JSONArrayDeserializer & ~Escapable) throws(DeserializationError) -> JSONPrimitive {
            var array = [JSONPrimitive]()
            try deserializer.deserializeEachElement { elementDeserializer throws(DeserializationError) in
                let element = try elementDeserializer.deserializeJSONPrimitive()
                array.append(element)
            }
            return .array(array)
        }
        
        func visit(deserializer: inout some JSONDictionaryDeserializer & ~Escapable) throws(DeserializationError) -> JSONPrimitive {
            var elements = [(key: String, value: JSONPrimitive)]()
            try deserializer.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) in
                elements.append((key: key, value: try valueDeserializer.deserializeJSONPrimitive()))
            }
            return .dictionary(elements)
        }
        
        var prefersArbitraryPrecisionNumbers: Bool { true }
        
        func visitArbitraryPrecisionNumber(_ span: UTF8Span) throws(DeserializationError) -> JSONPrimitive {
            .number(.init(extendedPrecisionRepresentation: String(copying: span)))
        }
        
        func visitArbitraryPrecisionNumber(_ string: String) throws(DeserializationError) -> JSONPrimitive {
            .number(.init(extendedPrecisionRepresentation: string))
        }
        
        func visitNone() throws(DeserializationError) -> JSONPrimitive {
            .null
        }
        
        func visit(_ bool: Bool) throws(DeserializationError) -> JSONPrimitive {
            .bool(bool)
        }
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            return .string(String(copying: buffer))
        }
        
        func visitString(_ string: String) throws(DeserializationError) -> DeserializedValue {
            .string(string)
        }
    }
}

// StructurePathNode

extension UnsafeMutablePointer<JSONParserDeserializer.StructurePathNode> {
    @usableFromInline
    mutating func unwindToParent() {
        switch self.pointee {
        case .root: fatalError("Can't unwind serialization path past root")
        case .array(_, parent: let ptr): self = ptr
        case .dictionary(_, parent: let ptr): self = ptr
        }
    }
}

extension JSONParserDeserializer {
    // Note: This is a distinct type from JSONParserSerializer.StructurePathNode, because we track dictionary strings as, eventually, RawSpans instead of Strings (ideally) or UTF8Spans. The interpretation of the bytes is also different.
    @usableFromInline
    enum StructurePathNode {
        case root
        case array(Int, parent: UnsafeMutablePointer<StructurePathNode>)
        // TODO: If/when we can make StructurePathNode: ~Escapable, I believe we can have `.dictionary` contain a `String` instead of a UTF8Span, which will avoid the cost of BOTH retain/release AND `.utf8Span`.
        case dictionary(UnsafeRawBufferPointer, parent: UnsafeMutablePointer<StructurePathNode>)
        // We could consider a "simpleDictionaryKey" case that tracks our knowledge of whether the string had escapes or not. However optimizing the CPU time of constructing the serialization path is not paramount right now.
        
        @usableFromInline
        @inline(__always)
        static func newDictionaryNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .dictionary(UnsafeRawBufferPointer(_empty: ()), parent: parent)
        }
        
        @usableFromInline
        @inline(__always)
        static func newArrayNode(withParent parent: UnsafeMutablePointer<StructurePathNode>) -> Self {
            .array(-1, parent: parent)
        }
        
        @inline(__always)
        mutating func setDictionaryKey(_ key: UnsafeRawBufferPointer) {
            guard case .dictionary(_, let parent) = self else {
                preconditionFailure("Wrong node type")
            }
            self = .dictionary(key, parent: parent)
        }
        
        @usableFromInline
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
                var components = parentPtr.pointee.pathComponents
                if buffer.baseAddress != nil {
                    components.append(.stringKey(Self.deserializedDictionaryKey(buffer)))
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

        static func deserializedDictionaryKey(_ buffer: UnsafeRawBufferPointer) -> String {
            guard buffer.contains(._backslash) else {
                return String(decoding: buffer, as: UTF8.self)
            }

            // The stored contents exclude the closing quote required by the string parser.
            var source = UniqueArray<UInt8>()
            source.append(copying: buffer)
            source.append(._quote)
            var reader = ParserState.DocumentReader(bytes: source.span.bytes)
            do {
                let parsed = try reader.parsedStringContentAndTrailingQuote()
                if reader.isEOF, case .string(let key, _) = parsed {
                    return key
                }
            } catch {
                // Optimized field matching can bypass validation. Preserve its raw diagnostic key on failure.
            }
            return String(decoding: buffer, as: UTF8.self)
        }
        
        var path: StructurePath {
            .init(self.pathComponents)
        }
    }
}

// CommonSerializable

extension JSONParserDeserializer: CommonDeserializer {
    /// Convenience: deserialize a JSONDeserializable & CommonDeserializable type using the JSONDeserializable implementation.
    @inline(__always)
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    public mutating func deserialize<T: JSONDeserializable & CommonDeserializable & ~Copyable>(_ type: T.Type) throws(DeserializationError) -> T {
        @_transparent func asJSON<TAsJSON: JSONDeserializable & ~Copyable>(_ type: TAsJSON.Type) throws(DeserializationError) -> TAsJSON {
            try deserialize(TAsJSON.self)
        }
        return try asJSON(type)
    }
    
    @_lifetime(self: copy self)
    public mutating func deserialize<T: CommonDeserializable>(_ t: T.Type) throws(DeserializationError) -> T where T: Copyable {
        try T.deserialize(from: &self)
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserialize<Key: StructureKeyRepresentable, Value: CommonDeserializable>(_: [Key:Value].Type, capacityHint: Int) throws(DeserializationError) -> [Key:Value] {
        do throws(_JSONDeserializationError) {
            try parseDictionaryBeginning() ^^ .jsonError
            
            guard try prepareForDictKey(first: true) ^^ .jsonError else {
                return [:]
            }
            
            var result = [Key:Value]()
            if capacityHint > 0 {
                result.reserveCapacity(capacityHint)
            }
            
            // TODO: Append to serializationpath.
            
            repeat {
                let parsed = try state.reader.parsedStringContentAndTrailingQuote()
                let key = switch parsed {
                case .span(let span):
                    try Key.serializationStringKeyVisitor.visitUTF8Bytes(span) ^^ .deserializationError
                case .string(let string, _):
                    try Key.serializationStringKeyVisitor.visitString(string) ^^ .deserializationError
                }
                try prepareForDictValue() ^^ .jsonError
                let value = try self.deserialize(Value.self) ^^ .deserializationError
                result[key] = value
            } while try prepareForDictKey(first: false) ^^ .jsonError
            
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error.addingIfNecessary(structurePath: self.structurePath)
            }
        }
    }
    
    @inlinable
    @_lifetime(self: copy self)
    public mutating func deserialize<Element: CommonDeserializable>(_: [Element].Type, capacityHint: Int) throws(DeserializationError) -> [Element] {
        do throws(_JSONDeserializationError) {
            try parseArrayBeginning() ^^ .jsonError
            
            guard try prepareForArrayElement(first: true) ^^ .jsonError else {
                return []
            }
            
            var result = [Element]()
            if capacityHint > 0 {
                result.reserveCapacity(capacityHint)
            }
            
            // TODO: Append to StructurePath
            
            repeat {
                let value = try self.deserialize(Element.self) ^^ .deserializationError
                result.append(value)
            } while try prepareForArrayElement(first: false) ^^ .jsonError
            
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }

    internal
    struct JSONBytesArrayIterator: DeserializationBytesIterator, ~Copyable, ~Escapable {
        var state: ParserState
        var first = true
        var foundCloseBracket = false

        @_lifetime(copy incomingState)
        init(state incomingState: ParserState) {
            state = incomingState
        }
        
        @_lifetime(self: copy self)
        mutating func finish() throws(JSONError) {
            do {
                // TODO: Meh? This check presumes that the client has already processed all the bytes. What is the right thing to do if they don't.
                while !foundCloseBracket {
                    _ = try self.next()
                }
                state.reader.moveReaderIndex(forwardBy: 1) // Consume close bracket.
            } catch {
                fatalError("TODO: Error types are confusing here")
            }
        }
        
        @_lifetime(self: copy self)
        mutating func next() throws(DeserializationError) -> UInt8? {
            do {
                guard !foundCloseBracket else { return nil }
                
                switch try state.reader.consumeWhitespaceAndPeek() {
                case ._closebracket:
                    foundCloseBracket = true
                    return nil
                case ._comma where first == false:
                    state.reader.moveReaderIndex(forwardBy: 1) // Consume comma.
                    if try state.reader.consumeWhitespaceAndPeek() == ._closebracket {
                        foundCloseBracket = true
                        return nil
                    }
                default:
                    break
                }
            } catch {
                throw error.at(state.structurePath)
            }
            defer {
                first = false
            }
            return try state.deserialize(UInt8.self)
        }
    }
    
    struct JSONParserStringByteIterator: JSONByteIterator, ~Copyable, ~Escapable {
        var state: ParserState
        var foundCloseQuote = false
        
        @_lifetime(copy state)
        init(state: ParserState) {
            self.state = state
        }
        
        mutating func nextByte() throws(JSONError) -> UInt8? {
            if foundCloseQuote { return nil }
            
            guard let nextChar = state.reader.read() else {
                throw .unexpectedEndOfFile
            }
            guard nextChar != ._quote else {
                foundCloseQuote = true
                return nil
            }
            
            return nextChar
        }
        
        mutating func finish() throws(JSONError) {
            if !foundCloseQuote {
                while state.reader.peek() != ._quote {
                    state.reader.moveReaderIndex(forwardBy: 1)
                }
                state.reader.moveReaderIndex(forwardBy: 1) // Skip end quote.
            }
        }
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeBytes<V: DeserializationBytesVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        // TODO: Add structurePath to visitor errors.
        do throws(_JSONDeserializationError) {
            // TODO: Respect data deserialization options?
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch byte {
            case ._quote:
                state.reader.moveReaderIndex(forwardBy: 1) // consume quote
                var b64Iterator = JSONBase64ByteIterator(iterator: JSONParserStringByteIterator(state: self.state))
                let result = try visitor.visitBytes(&b64Iterator) ^^ .deserializationError
                try b64Iterator.finish() ^^ .jsonError
                self.state.copyRelevantState(from: b64Iterator.iterator.state)
                return result
            case ._openbracket:
                state.reader.moveReaderIndex(forwardBy: 1) // consume open bracket
                var iterator = JSONBytesArrayIterator(state: state)
                let result = try visitor.visitBytes(&iterator) ^^ .deserializationError
                try iterator.finish() ^^ .jsonError
                self.state.copyRelevantState(from: iterator.state)
                return result
            default:
                throw .deserialization(state.deserializationError(expectedTypeDescription: "base64 string or integer array"))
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
    
    public var supportsDeserializeAny: Bool {
        true
    }
    
    @_lifetime(self: copy self)
    public mutating func deserializeAny<V: CommonDeserializationVisitor>(_ visitor: V) throws(DeserializationError) -> V.DeserializedValue {
        do throws(_JSONDeserializationError) {
            let byte = try state.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            let result: V.DeserializedValue
            switch byte {
            case ._quote:
                result = try self.deserializeString(visitor) ^^ .deserializationError
            case ._openbrace:
                result = try self.deserializeDictionary { dictDeserializer throws(DeserializationError) in
                    try visitor.visit(deserializer: &dictDeserializer)
                } ^^ .deserializationError
            case ._openbracket:
                result = try self.deserializeArray { seqDeserializer throws(DeserializationError) in
                    try visitor.visit(deserializer: &seqDeserializer)
                } ^^ .deserializationError
            case UInt8(ascii: "f"), UInt8(ascii: "t"):
                let bool = try state.reader.readBool() ^^ .jsonError
                result = try visitor.visit(bool) ^^ .deserializationError
            case UInt8(ascii: "n"):
                try state.reader.readNull() ^^ .jsonError
                result = try visitor.visitNone() ^^ .deserializationError
            case UInt8(ascii: "-"):
                result = try state.deserializeUnhintedNumberCommon(visitor, isNegative: true) ^^ .deserializationError
            case _asciiNumbers:
                result = try state.deserializeUnhintedNumberCommon(visitor, isNegative: false) ^^ .deserializationError
            case ._space, ._return, ._newline, ._tab:
                fatalError("Expected that all white space is consumed")
            default:
                throw .json(JSONError.unexpectedCharacter(ascii: byte, location: state.reader.sourceLocation))
            }
            return result
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }
    
    public mutating func deserializePrimitive() throws(DeserializationError) -> JSONPrimitive {
        try self.deserializeJSONPrimitive()
    }
}

extension JSONParserDeserializer.FieldDeserializer: CommonFieldDeserializer {
    
}

extension JSONParserDeserializer.ArrayDeserializer: CommonArrayDeserializer {
    public var capacityHint: Int? { nil }
}

extension JSONParserDeserializer.StructDeserializer: CommonStructDeserializer {
    @_lifetime(self: copy self)
    public mutating func deserializeExpectedOrderField(required: Bool, matchingClosure: (UTF8Span) -> Bool, andValue valueDeserializerClosure: (inout JSONParserDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
        try self.deserializeExpectedOrderField(required: required, matchingClosure: matchingClosure, optimizedSafeStringKey: nil, andValue: valueDeserializerClosure)
    }
    
    public var capacityHint: Int? { nil }
}

extension JSONParserDeserializer.DictionaryDeserializer: CommonDictionaryDeserializer {
    // TODO: No wrong. Needs to limit to strings!
    public typealias KeyDeserializer = JSONParserDeserializer
    
    @_lifetime(self: copy self)
    public mutating func deserializeEachKey(_ keyDeserializationClosure: (inout KeyDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializationClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) {
        
        do throws(_JSONDeserializationError) {
            
            // The dictionary could be empty.
            let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            if nextChar == ._closebrace {
                return
            }
            
            // A single deserializer value that will be reused for each individual sub-key and sub-value.
            var deserializer = JSONParserDeserializer(state: self.parserState)
            var foundCloseBrace = false
            while !foundCloseBrace {
                let preKeyOffset = self.parserState.reader.readOffset
                deserializer.state.copyRelevantState(from: self.parserState)
                try keyDeserializationClosure(&deserializer) ^^ .deserializationError
                if deserializer.state.reader.readOffset == preKeyOffset {
                    try deserializer.state.skipValue() ^^ .deserializationError
                }
                self.parserState.copyRelevantState(from: deserializer.state)
                
                let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                guard colon == ._colon else {
                    throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: colon, location: parserState.reader.sourceLocation))
                }
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
                
                let preValueOffset = self.parserState.reader.readOffset
                deserializer.state.copyRelevantState(from: self.parserState)
                try valueDeserializationClosure(&deserializer) ^^ .deserializationError
                if deserializer.state.reader.readOffset == preValueOffset {
                    try deserializer.state.skipValue() ^^ .deserializationError
                }
                self.parserState.copyRelevantState(from: deserializer.state)
                
                // TODO: What about EOF for assumed dictionary contents.
                let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                switch next {
                case ._comma:
                    parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
                    let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
                    if try parserState.reader.expectBeginningOfObjectKey(nextChar, orEndOfObjectAfterTrailingQuote: true) ^^ .jsonError == false {
                        foundCloseBrace = true
                    }
                case ._closebrace:
                    foundCloseBrace = true
                default:
                    throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
                }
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
    
    @_lifetime(self: copy self)
    public mutating func deserializeKey(_ keyDeserializationClosure: (inout KeyDeserializer) throws(DeserializationError) -> Void, andValue valueDeserializationClosure: (inout ValueDeserializer) throws(DeserializationError) -> Void) throws(DeserializationError) -> Bool {
        
        do throws(_JSONDeserializationError) {
            // The dictionary could be empty.
            let nextChar = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            if nextChar == ._closebrace {
                return false
            }
            
            // A single deserializer value that will be reused for each individual sub-key and sub-value.
            var deserializer = JSONParserDeserializer(state: self.parserState)
            
            let preKeyOffset = self.parserState.reader.readOffset
            deserializer.state.copyRelevantState(from: self.parserState)
            try keyDeserializationClosure(&deserializer) ^^ .deserializationError
            if deserializer.state.reader.readOffset == preKeyOffset {
                try deserializer.state.skipValue() ^^ .deserializationError
            }
            self.parserState.copyRelevantState(from: deserializer.state)
            
            let colon = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            guard colon == ._colon else {
                throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: colon, location: parserState.reader.sourceLocation))
            }
            parserState.reader.moveReaderIndex(forwardBy: 1) // consume colon
            
            let preValueOffset = self.parserState.reader.readOffset
            deserializer.state.copyRelevantState(from: self.parserState)
            try valueDeserializationClosure(&deserializer) ^^ .deserializationError
            if deserializer.state.reader.readOffset == preValueOffset {
                try deserializer.state.skipValue() ^^ .deserializationError
            }
            self.parserState.copyRelevantState(from: deserializer.state)
            
            // TODO: What about EOF for assumed dictionary contents.
            let next = try parserState.reader.consumeWhitespaceAndPeek() ^^ .jsonError
            switch next {
            case ._comma:
                parserState.reader.moveReaderIndex(forwardBy: 1) // consume comma (which *could* be a trailing comma)
            case ._closebrace:
                break
            default:
                throw .json(JSONError.unexpectedCharacter(context: "in object", ascii: next, location: parserState.reader.sourceLocation))
            }
            
            return true
        } catch {
            switch error {
            case .json(let error):
                throw error.at(self.structurePath)
            case .deserialization(let error):
                throw error
            }
        }
    }

}


