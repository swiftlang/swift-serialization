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

// Base64 deserialization core. This follows `Base64._deserialize` in FoundationEssentials' Data+Base64.swift as
// of swift-foundation `main` ("Faster base64 deserialization", #2301): the same structure (full groups, then a
// last group that may carry padding), the same table values and `badCharacter` check for short inputs, and
// the same branchless, auto-vectorized `deserializeCharacter` loops for long ones. It has no dependencies on
// the rest of Serialization, and its entry point takes a `Span` and a `MutableSpan`, so a Span-based
// implementation in Foundation can replace `_deserialize` without touching its callers.
//
// Differences from Foundation's `_deserialize(from:into:length:options:)`:
//  - It rejects some input that Foundation is lenient about:
//      * a length that is not a multiple of 4, or more than two trailing `=`
//        (Foundation ignores surplus trailing padding, e.g. it deserializes `AAAA====` as `AAAA`),
//      * input made only of padding (Foundation produces a single zero byte),
//      * padding followed by a data character within the last group, e.g. `QQ=Q`.
//  - It has no `ignoreUnknownCharacters`, `base64URLAlphabet` or `omitPaddingCharacter` options.
//  - Errors identify the offending character rather than the first character of its group.

internal enum Base64 {
    enum DecodingError: Error, Equatable {
        case invalidLength
        case invalidCharacter(UInt8)
        case unexpectedPaddingCharacter
    }

    static let serializePaddingCharacter: UInt8 = 61 // =

    /// Any table lookup at or above this value means the input byte is not in the alphabet.
    static let badCharacter: UInt32 = 0x01FF_FFFF

    /// Below this many full groups, the scalar table loop is faster than setting up the vectorized loops.
    static let minimumVectorGroups = 16

    /// The most groups the vectorized path deserializes between checks for invalid characters.
    static let maxDeserializationBlockGroups = 1024

    /// Four 256-entry tables laid out back to back: entry `n * 256 + byte` holds the contribution
    /// of `byte` appearing at position `n` of a four-character group, positioned so that OR-ing the
    /// four lookups leaves the three output bytes in the low 24 bits (byte 0 in the lowest).
    /// These are the same values as Foundation's `deserialization0` through `deserialization3`.
    ///
    /// This is a literal of constants, rather than computed, so that it is statically initialized
    /// data: no lazy initialization check on access and no allocation at startup.
    static let deserializationTable: InlineArray<1024, UInt32> = [
        // Position 0 (Foundation's `deserialization0`)
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x000000F8, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x000000FC,
        0x000000D0, 0x000000D4, 0x000000D8, 0x000000DC, 0x000000E0, 0x000000E4, 0x000000E8, 0x000000EC,
        0x000000F0, 0x000000F4, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00000000, 0x00000004, 0x00000008, 0x0000000C, 0x00000010, 0x00000014, 0x00000018,
        0x0000001C, 0x00000020, 0x00000024, 0x00000028, 0x0000002C, 0x00000030, 0x00000034, 0x00000038,
        0x0000003C, 0x00000040, 0x00000044, 0x00000048, 0x0000004C, 0x00000050, 0x00000054, 0x00000058,
        0x0000005C, 0x00000060, 0x00000064, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00000068, 0x0000006C, 0x00000070, 0x00000074, 0x00000078, 0x0000007C, 0x00000080,
        0x00000084, 0x00000088, 0x0000008C, 0x00000090, 0x00000094, 0x00000098, 0x0000009C, 0x000000A0,
        0x000000A4, 0x000000A8, 0x000000AC, 0x000000B0, 0x000000B4, 0x000000B8, 0x000000BC, 0x000000C0,
        0x000000C4, 0x000000C8, 0x000000CC, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        // Position 1 (Foundation's `deserialization1`)
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x0000E003, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x0000F003,
        0x00004003, 0x00005003, 0x00006003, 0x00007003, 0x00008003, 0x00009003, 0x0000A003, 0x0000B003,
        0x0000C003, 0x0000D003, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00000000, 0x00001000, 0x00002000, 0x00003000, 0x00004000, 0x00005000, 0x00006000,
        0x00007000, 0x00008000, 0x00009000, 0x0000A000, 0x0000B000, 0x0000C000, 0x0000D000, 0x0000E000,
        0x0000F000, 0x00000001, 0x00001001, 0x00002001, 0x00003001, 0x00004001, 0x00005001, 0x00006001,
        0x00007001, 0x00008001, 0x00009001, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x0000A001, 0x0000B001, 0x0000C001, 0x0000D001, 0x0000E001, 0x0000F001, 0x00000002,
        0x00001002, 0x00002002, 0x00003002, 0x00004002, 0x00005002, 0x00006002, 0x00007002, 0x00008002,
        0x00009002, 0x0000A002, 0x0000B002, 0x0000C002, 0x0000D002, 0x0000E002, 0x0000F002, 0x00000003,
        0x00001003, 0x00002003, 0x00003003, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        // Position 2 (Foundation's `deserialization2`)
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x00800F00, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x00C00F00,
        0x00000D00, 0x00400D00, 0x00800D00, 0x00C00D00, 0x00000E00, 0x00400E00, 0x00800E00, 0x00C00E00,
        0x00000F00, 0x00400F00, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00000000, 0x00400000, 0x00800000, 0x00C00000, 0x00000100, 0x00400100, 0x00800100,
        0x00C00100, 0x00000200, 0x00400200, 0x00800200, 0x00C00200, 0x00000300, 0x00400300, 0x00800300,
        0x00C00300, 0x00000400, 0x00400400, 0x00800400, 0x00C00400, 0x00000500, 0x00400500, 0x00800500,
        0x00C00500, 0x00000600, 0x00400600, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00800600, 0x00C00600, 0x00000700, 0x00400700, 0x00800700, 0x00C00700, 0x00000800,
        0x00400800, 0x00800800, 0x00C00800, 0x00000900, 0x00400900, 0x00800900, 0x00C00900, 0x00000A00,
        0x00400A00, 0x00800A00, 0x00C00A00, 0x00000B00, 0x00400B00, 0x00800B00, 0x00C00B00, 0x00000C00,
        0x00400C00, 0x00800C00, 0x00C00C00, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        // Position 3 (Foundation's `deserialization3`)
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x003E0000, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x003F0000,
        0x00340000, 0x00350000, 0x00360000, 0x00370000, 0x00380000, 0x00390000, 0x003A0000, 0x003B0000,
        0x003C0000, 0x003D0000, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x00000000, 0x00010000, 0x00020000, 0x00030000, 0x00040000, 0x00050000, 0x00060000,
        0x00070000, 0x00080000, 0x00090000, 0x000A0000, 0x000B0000, 0x000C0000, 0x000D0000, 0x000E0000,
        0x000F0000, 0x00100000, 0x00110000, 0x00120000, 0x00130000, 0x00140000, 0x00150000, 0x00160000,
        0x00170000, 0x00180000, 0x00190000, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x001A0000, 0x001B0000, 0x001C0000, 0x001D0000, 0x001E0000, 0x001F0000, 0x00200000,
        0x00210000, 0x00220000, 0x00230000, 0x00240000, 0x00250000, 0x00260000, 0x00270000, 0x00280000,
        0x00290000, 0x002A0000, 0x002B0000, 0x002C0000, 0x002D0000, 0x002E0000, 0x002F0000, 0x00300000,
        0x00310000, 0x00320000, 0x00330000, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
        0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF, 0x01FFFFFF,
    ]

    /// The number of bytes `serialized` deserializes to, or `nil` if its length is invalid.
    /// Only the length and trailing padding are inspected; characters are not validated.
    static func deserializedLength(of serialized: Span<UInt8>) -> Int? {
        let count = serialized.count
        guard count % 4 == 0 else { return nil }
        guard count > 0 else { return 0 }
        var padding = 0
        if serialized[count &- 1] == serializePaddingCharacter {
            padding = 1
            if serialized[count &- 2] == serializePaddingCharacter { padding = 2 }
        }
        return count / 4 * 3 &- padding
    }

    /// Deserializes `inBuffer`, which must be a whole number of four-character groups with optional
    /// padding in the last group, into the start of `outBuffer` and returns the number of bytes written.
    ///
    /// `outBuffer` must have room for `inBuffer.count / 4 * 3` bytes.
    static func _deserialize(
        from inBuffer: Span<UInt8>,
        into outBuffer: inout MutableSpan<UInt8>
    ) throws(DecodingError) -> Int {
        let count = inBuffer.count
        guard count > 0 else { return 0 }
        guard count % 4 == 0 else { throw .invalidLength }
        precondition(outBuffer.count >= count / 4 * 3, "Expected the out buffer to be at least as long as the deserialized length")

        // The loops below are written against buffer pointers, as in Foundation, because LLVM auto-vectorizes them.
        return try inBuffer.withUnsafeBufferPointer { (input) throws(DecodingError) -> Int in
            try outBuffer.withUnsafeMutableBufferPointer { (output) throws(DecodingError) -> Int in
                try deserializeGroups(input, into: output)
            }
        }
    }

    private static func deserializeGroups(
        _ input: UnsafeBufferPointer<UInt8>,
        into output: UnsafeMutableBufferPointer<UInt8>
    ) throws(DecodingError) -> Int {
        let fullGroups = input.count / 4 - 1
        return try deserializationTable.span.withUnsafeBufferPointer { (table) throws(DecodingError) -> Int in
            var outIndex = 0
            if fullGroups >= minimumVectorGroups {
                try vectorizedDeserialize(fullGroups, from: input, into: output)
                outIndex = fullGroups * 3
            } else if fullGroups > 0 {
                try scalarDeserialize(fullGroups, from: input, into: output, outIndex: &outIndex, table)
            }

            // The last group may end in one or two padding characters.
            let inIndex = fullGroups * 4
            let a0 = input[inIndex]
            let a1 = input[inIndex &+ 1]
            let a2 = input[inIndex &+ 2]
            let a3 = input[inIndex &+ 3]
            let hasPadding2 = a2 == serializePaddingCharacter
            let hasPadding3 = a3 == serializePaddingCharacter
            if hasPadding2 && !hasPadding3 {
                throw .unexpectedPaddingCharacter
            }
            // A missing character deserializes as 'A' (zero), which contributes no bits to the output bytes we keep.
            let b2 = hasPadding2 ? 65 : a2
            let b3 = hasPadding3 ? 65 : a3
            let x = table[Int(a0)] | table[256 &+ Int(a1)] | table[512 &+ Int(b2)] | table[768 &+ Int(b3)]
            if x >= badCharacter {
                throw invalidCharacterError(in: input[inIndex ..< inIndex &+ 4])
            }
            output[outIndex] = UInt8(truncatingIfNeeded: x)
            outIndex &+= 1
            if !hasPadding2 {
                output[outIndex] = UInt8(truncatingIfNeeded: x &>> 8)
                outIndex &+= 1
            }
            if !hasPadding3 {
                output[outIndex] = UInt8(truncatingIfNeeded: x &>> 16)
                outIndex &+= 1
            }
            return outIndex
        }
    }

    private static func scalarDeserialize(
        _ groups: Int,
        from input: UnsafeBufferPointer<UInt8>,
        into output: UnsafeMutableBufferPointer<UInt8>,
        outIndex: inout Int,
        _ table: UnsafeBufferPointer<UInt32>
    ) throws(DecodingError) {
        precondition(outIndex + groups * 3 + 1 <= output.count)
        // `1 <= output.count` per the precondition above, so baseAddress is always non-nil.
        let destination = UnsafeMutableRawPointer(output.baseAddress.unsafelyUnwrapped)
        for group in 0 ..< groups {
            let inIndex = group &* 4
            let x = table[Int(input[inIndex])] | table[256 &+ Int(input[inIndex &+ 1])]
                | table[512 &+ Int(input[inIndex &+ 2])] | table[768 &+ Int(input[inIndex &+ 3])]
            if x >= badCharacter {
                throw invalidCharacterError(in: input[inIndex ..< inIndex &+ 4])
            }
            // Stores all 4 bytes of `x` but only advances past 3. One store is faster than three single-byte stores.
            // The 4th byte is overwritten by the next group, or by the last group.
            destination.storeBytes(of: x.littleEndian, toByteOffset: outIndex, as: UInt32.self)
            outIndex &+= 3
        }
    }

    /// Deserializes the first `groups` groups of `input`. `groups` must be at least `minimumVectorGroups`.
    @inline(never)
    private static func vectorizedDeserialize(
        _ groups: Int,
        from input: UnsafeBufferPointer<UInt8>,
        into output: UnsafeMutableBufferPointer<UInt8>
    ) throws(DecodingError) {
        assert(groups >= minimumVectorGroups)

        // `groups & ~0b11111` == `groups - (groups % 32)`; turns off the lowest 5 bits.
        let bigGroups = groups & ~0b11111
        var group = 0
        while group < bigGroups {
            let blockGroups = min(maxDeserializationBlockGroups, bigGroups &- group)
            let orResult = loopDeserializeGroups(input: input, from: group, groups: blockGroups, output: output)
            if orResult & 0x80 != 0 {
                throw firstInvalidCharacterError(input: input, groups: group ..< group &+ blockGroups)
            }
            group &+= blockGroups
        }

        // The remaining groups are deserialized 16 at a time. The last block can overlap groups that were already
        // deserialized, which writes the same bytes again. That keeps the loop vectorized, since LLVM doesn't
        // vectorize loops with fewer than 16 iterations here.
        while group < groups {
            let orResult = loopDeserializeGroups(input: input, from: min(group, groups &- 16), groups: 16, output: output)
            if orResult & 0x80 != 0 {
                throw firstInvalidCharacterError(input: input, groups: min(group, groups &- 16) ..< groups)
            }
            group &+= 16
        }
    }

    /// Deserializes each 4 characters of `groups` groups into 3 bytes, starting at group `from`.
    /// Returns all values OR-ed together, so the high bit is set when any character is outside the alphabet.
    @inline(__always)
    private static func loopDeserializeGroups(
        input: UnsafeBufferPointer<UInt8>,
        from: Int,
        groups: Int,
        output: UnsafeMutableBufferPointer<UInt8>
    ) -> UInt8 {
        var orResult: UInt8 = 0
        // This loop is auto-vectorized by LLVM.
        for group in 0 ..< groups {
            let index = (from &+ group) &* 4
            let out = (from &+ group) &* 3
            let v0 = deserializeCharacter(input[index])
            let v1 = deserializeCharacter(input[index &+ 1])
            let v2 = deserializeCharacter(input[index &+ 2])
            let v3 = deserializeCharacter(input[index &+ 3])
            orResult |= v0 | v1 | v2 | v3
            output[out] = (v0 &<< 2) | (v1 &>> 4)
            output[out &+ 1] = (v1 &<< 4) | (v2 &>> 2)
            output[out &+ 2] = (v2 &<< 6) | v3
        }
        return orResult
    }

    /// The value of a base64 character, or 0xFF if the character isn't part of the alphabet.
    /// This is compiled as branchless code, which LLVM needs in order to vectorize the loop that calls it.
    @inline(__always)
    private static func deserializeCharacter(_ character: UInt8) -> UInt8 {
        let isDigit = character &- UInt8(ascii: "0") < 10
        let isUpper = character &- UInt8(ascii: "A") < 26
        let isLower = character &- UInt8(ascii: "a") < 26
        if isDigit { return character &+ (52 &- UInt8(ascii: "0")) }
        if character == UInt8(ascii: "+") { return 62 }
        if character == UInt8(ascii: "/") { return 63 }
        if isUpper { return character &- UInt8(ascii: "A") }
        if isLower { return character &- (UInt8(ascii: "a") &- 26) }
        return 0xFF
    }

    // MARK: Error reporting (slow paths)

    @inline(never)
    private static func invalidCharacterError(in group: Slice<UnsafeBufferPointer<UInt8>>) -> DecodingError {
        for character in group where deserializationTable[Int(character)] >= badCharacter {
            return character == serializePaddingCharacter ? .unexpectedPaddingCharacter : .invalidCharacter(character)
        }
        return .invalidCharacter(group[group.startIndex])
    }

    @inline(never)
    private static func firstInvalidCharacterError(input: UnsafeBufferPointer<UInt8>, groups: Range<Int>) -> DecodingError {
        let range = (groups.lowerBound &* 4) ..< (groups.upperBound &* 4)
        let character = input[range].first { deserializeCharacter($0) & 0x80 != 0 } ?? input[range.lowerBound]
        return character == serializePaddingCharacter ? .unexpectedPaddingCharacter : .invalidCharacter(character)
    }
}
