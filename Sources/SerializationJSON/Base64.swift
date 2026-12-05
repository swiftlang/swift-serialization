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

protocol JSONByteIterator: ~Copyable, ~Escapable {
    mutating func nextByte() throws(JSONError) -> UInt8?
    mutating func finish() throws(JSONError)
}

/**
 Padding character used when the number of bytes to serialize is not divisible by 3
 */
private let base64Padding : UInt8 = 61 // =

// This table maps byte values 0-127, input bytes >127 are always invalid.
// Map the ASCII characters "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" -> 0...63
// Map '=' (ASCII 61) to 0x40.
// All other values map to 0x7f. This allows '=' and invalid bytes to be checked together by testing bit 6 (0x40).
private let base64Deserialize: StaticString = """
\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\
\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\
\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\u{3e}\u{7f}\u{7f}\u{7f}\u{3f}\
\u{34}\u{35}\u{36}\u{37}\u{38}\u{39}\u{3a}\u{3b}\u{3c}\u{3d}\u{7f}\u{7f}\u{7f}\u{40}\u{7f}\u{7f}\
\u{7f}\u{00}\u{01}\u{02}\u{03}\u{04}\u{05}\u{06}\u{07}\u{08}\u{09}\u{0a}\u{0b}\u{0c}\u{0d}\u{0e}\
\u{0f}\u{10}\u{11}\u{12}\u{13}\u{14}\u{15}\u{16}\u{17}\u{18}\u{19}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}\
\u{7f}\u{1a}\u{1b}\u{1c}\u{1d}\u{1e}\u{1f}\u{20}\u{21}\u{22}\u{23}\u{24}\u{25}\u{26}\u{27}\u{28}\
\u{29}\u{2a}\u{2b}\u{2c}\u{2d}\u{2e}\u{2f}\u{30}\u{31}\u{32}\u{33}\u{7f}\u{7f}\u{7f}\u{7f}\u{7f}
"""

internal
struct JSONBase64ByteIterator<B64ByteIterator: JSONByteIterator & ~Copyable & ~Escapable>: DeserializationBytesIterator, ~Copyable, ~Escapable {
    var iterator: B64ByteIterator

    var currentByte: UInt8 = 0
    var validCharacterCount = 0
    var paddingCount = 0
    var index = 0
    var foundCloseQuote = false

    @_lifetime(copy iterator)
    init(iterator: consuming B64ByteIterator) {
        self.iterator = iterator
    }

    @_lifetime(self: copy self)
    mutating func finish() throws(JSONError) {
        // TODO: This check presumes that the client has already processed all the bytes. What is the right thing to do if they don't?
        guard (validCharacterCount + paddingCount) % 4 == 0 else {
            // Invalid character count of valid input characters.
            fatalError("Incorrect number of input bytes")
        }
        try iterator.finish()
    }

    @_lifetime(self: copy self)
    mutating func processByte(_ base64Char: UInt8) throws(DeserializationError) -> UInt8? {
        var value: UInt8 = 0

        if base64Char >= base64Deserialize.utf8CodeUnitCount {
            fatalError("Invalid base64 character: \(base64Char)")
        } else {
            value = base64Deserialize.utf8Start[Int(base64Char)]
            if value & 0x40 == 0x40 {       // Input byte is either '=' or an invalid value.
                if value == 0x7f {
                    fatalError("Invalid base64 character: \(base64Char)")
                } else if value == 0x40 {   // '=' padding at end of input.
                    paddingCount += 1
                    return nil
                }
            }
        }

        validCharacterCount += 1

        // Padding found in the middle of the sequence is invalid.
        if paddingCount > 0 {
            fatalError("Invalid bas64. Padding not at end of input.")
        }

        switch index {
        case 0:
            currentByte = (value << 2)
            index = 1
            return nil
        case 1:
            let byteToReturn = currentByte | (value >> 4)
            currentByte = (value << 4)
            index = 2
            return byteToReturn
        case 2:
            let byteToReturn = currentByte | (value >> 2)
            currentByte = (value << 6)
            index = 3
            return byteToReturn
        case 3:
            let byteToReturn = currentByte | value
            index = 0
            return byteToReturn
        default:
            fatalError("Invalid state")
        }
    }

    @usableFromInline
    mutating func next() throws(DeserializationError) -> UInt8? {
        do {
            while true {
                guard let nextChar = try iterator.nextByte() else {
                    return nil
                }
                if let outputByte = try self.processByte(nextChar) {
                    return outputByte
                }
            }
        } catch {
            fatalError("TODO: I don't know how to implement this conversion.")
        }
    }
}
