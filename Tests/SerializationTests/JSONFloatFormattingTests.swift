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

import Testing

#if canImport(FoundationEssentials)
import FoundationEssentials
#elseif FOUNDATION_FRAMEWORK
import Foundation
#endif

import Serialization
import SerializationJSON

/// The serializer formats floats itself; these compare its text with the standard library's `description`, which it
/// used before (less a trailing ".0").
@Suite("JSON float formatting")
struct JSONFloatFormattingTests {
    /// The text the serializer wrote before formatting floats itself: `description` without a trailing ".0".
    static func expectedText(_ value: some CustomStringConvertible) -> Substring {
        let description = value.description
        return description.hasSuffix(".0") ? description.dropLast(2) : description[...]
    }

    /// Serializes `values` as a JSON array, through both the JSON and the `Common` paths, and checks every element's
    /// text against `description`.
    func check<T>(_ values: [T], sourceLocation: SourceLocation = #_sourceLocation) throws
    where T: BinaryFloatingPoint & CustomStringConvertible & JSONSerializable & CommonSerializable {
        func serializeJSON(_ value: some JSONSerializable) throws -> Data {
            try JSONSerializer().serialize(value)
        }
        func serializeCommon(_ value: some CommonSerializable) throws -> Data {
            try JSONSerializer().serialize(value)
        }
        let json = try serializeJSON(values)
        let common = try serializeCommon(values)
        #expect(json == common, sourceLocation: sourceLocation)

        var expected = "["
        expected.reserveCapacity(values.count &* 25)
        for (index, value) in values.enumerated() {
            if index > 0 {
                expected += ","
            }
            expected += Self.expectedText(value)
        }
        expected += "]"
        if json == Data(expected.utf8) {
            return
        }

        // Name the values that differ.
        let text = String(decoding: json, as: UTF8.self)
        let elements = text.dropFirst().dropLast().split(separator: ",", omittingEmptySubsequences: false)
        #expect(elements.count == values.count, sourceLocation: sourceLocation)
        var mismatches = 0
        for (value, element) in zip(values, elements) where element != Self.expectedText(value) {
            mismatches += 1
            if mismatches <= 10 {
                Issue.record(
                    "\(T.self) \(Self.expectedText(value)) (sign \(value.sign), exponent \(value.exponentBitPattern), significand \(value.significandBitPattern)) was written as \(element)",
                    sourceLocation: sourceLocation
                )
            }
        }
        #expect(mismatches == 0, "\(mismatches) of \(values.count) values differ", sourceLocation: sourceLocation)
    }

    /// Values at the edges of each branch of the formatter: zeros, subnormals, powers of 2 and 10 (and their
    /// neighbours), the switches to exponential form, integers, short decimals, the extremes.
    static func edgeCases<T: BinaryFloatingPoint>(_: T.Type) -> [T] {
        var values: [T] = [
            0, 1, 2, 3, 9, 10, 11, 99, 100, 101, 1000, 12345, 0.5, 0.25, 0.1, 0.2, 0.3, 1.5, 2.5, 9.5, 99.5, 0.001,
            0.0001, 0.00012, 0.00001, 0.000012, 123.456, 1.0 / 3.0, 2.0 / 3.0, 3.14159265358979, 2.718281828459045,
            T.leastNonzeroMagnitude, T.leastNormalMagnitude, T.greatestFiniteMagnitude, T.ulpOfOne, T.pi,
            T.leastNormalMagnitude.nextDown, T.leastNonzeroMagnitude.nextUp, T.greatestFiniteMagnitude.nextDown,
        ]
        for exponent in Int(T.leastNonzeroMagnitude.exponent)...Int(T.greatestFiniteMagnitude.exponent) {
            let power = T(sign: .plus, exponent: T.Exponent(exponent), significand: 1)
            values += [power, power.nextUp, power.nextDown, power * 3, power * 5, power * 7]
        }
        var power: T = 1
        while power.isFinite {
            values += [power, power.nextUp, power.nextDown, power * 1.5, power * 0.999]
            power *= 10
        }
        power = 1
        while power != 0 {
            values += [power, power.nextUp, power.nextDown, power * 1.5, power * 0.999]
            power /= 10
        }
        for integer in 0..<1000 {
            values.append(T(integer))
        }
        return values.filter(\.isFinite)
    }

    // The larger sets are split into chunks that run in parallel.

    /// The number of chunks each random set is split into, and the values in each.
    static let chunks = 0..<8
    static let valuesPerChunk = 6_250

    @Test(arguments: [FloatingPointSign.plus, .minus])
    func doubleEdgeCases(sign: FloatingPointSign) throws {
        // Integral values up to 2^53 and 2^54 aren't written in exponential form; larger ones are.
        let integralLimits: [Double] = [9007199254740992, 9007199254740994, 18014398509481984, 18014398509481982, 1e15, 1e16, 1e17]
        let values = Self.edgeCases(Double.self) + integralLimits
        try check(sign == .plus ? values : values.map { -$0 })
    }

    @Test(arguments: chunks)
    func doubleRandomBitPatterns(chunk: Int) throws {
        var generator = SplitMix64(seed: 0x5EED_F10A_7000_0100 &+ UInt64(chunk))
        var values: [Double] = []
        while values.count < Self.valuesPerChunk {
            let value = Double(bitPattern: generator.next())
            if value.isFinite { values.append(value) }
        }
        try check(values)
    }

    /// Short decimals, which is what JSON documents mostly hold (canada.json's coordinates have 6 to 15 digits).
    @Test(arguments: chunks)
    func doubleRandomDecimals(chunk: Int) throws {
        var generator = SplitMix64(seed: 0x5EED_F10A_7000_0200 &+ UInt64(chunk))
        // 10^0 through 10^20, all exact.
        let powersOfTen = (0...20).reduce(into: [Double]()) { powers, _ in powers.append((powers.last ?? 0.1) * 10) }
        let values = (0..<Self.valuesPerChunk).map { _ in
            let digits = Int64.random(in: -999_999_999_999_999...999_999_999_999_999, using: &generator)
            return Double(digits) / powersOfTen.randomElement(using: &generator)!
        }
        try check(values)
    }

    @Test(arguments: [FloatingPointSign.plus, .minus])
    func floatEdgeCases(sign: FloatingPointSign) throws {
        let values = Self.edgeCases(Float.self)
        try check(sign == .plus ? values : values.map { -$0 })
    }

    @Test(arguments: chunks)
    func floatRandomBitPatterns(chunk: Int) throws {
        var generator = SplitMix64(seed: 0x5EED_F10A_7000_0300 &+ UInt64(chunk))
        var values: [Float] = []
        while values.count < Self.valuesPerChunk {
            let value = Float(bitPattern: UInt32(truncatingIfNeeded: generator.next()))
            if value.isFinite { values.append(value) }
        }
        try check(values)
    }

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Every finite `Float16`, a quarter of the bit patterns per test case.
    @Test(arguments: 0..<4)
    func everyFloat16(quarter: Int) throws {
        let start = UInt16(quarter) << 14
        let values = (start...(start | 0x3fff)).map { Float16(bitPattern: $0) }.filter(\.isFinite)
        try check(values)
    }
#endif

    /// Floats as dictionary values and nested in arrays: each starts where the last element ended, not at the start
    /// of the output's spare capacity.
    @Test func floatsInsideDocuments() throws {
        let document: [String: [Double]] = ["a": [1, -0.0, 1e-7, 123456.789, 5e-324], "b": [1.7976931348623157e308]]
        let text = String(decoding: try JSONSerializer().serialize(document), as: UTF8.self)
        let expected = [
            #""a":[1,-0,1e-07,123456.789,5e-324]"#,
            #""b":[1.7976931348623157e+308]"#,
        ]
        for part in expected {
            #expect(text.contains(part), "\(text)")
        }
    }

    /// Every power of 10 a `Double` or `Float` reaches, and its neighbours, as the parser reads them: each one scales
    /// by a different entry, or pair of entries, of the formatter's tables.
    @Test func everyPowerOfTen() throws {
        var doubles: [Double] = []
        for exponent in -323...308 {
            let power = try #require(Double("1e\(exponent)"))
            doubles += [power, power.nextUp, power.nextDown, try #require(Double("7e\(exponent)"))]
        }
        try check(doubles.filter(\.isFinite))
        var floats: [Float] = []
        for exponent in -45...38 {
            let power = try #require(Float("1e\(exponent)"))
            floats += [power, power.nextUp, power.nextDown, try #require(Float("7e\(exponent)"))]
        }
        try check(floats.filter { $0.isFinite && $0 != 0 })
    }

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Infinities and NaN never reach the formatter: the strategy writes them, or throws.
    @Test func nonConformingFloat16() throws {
        let strategy = JSONSerializer.Options.NonConformingFloatSerializationStrategy.convertToString(
            positiveInfinity: "INF", negativeInfinity: "-INF", nan: "NaN"
        )
        let converting = JSONSerializer(options: .init(nonConformingFloatSerializationStrategy: strategy))
        let values: [Float16] = [.infinity, -.infinity, .nan, 1.5]
        let text = String(decoding: try converting.serialize(values), as: UTF8.self)
        #expect(text == #"["INF","-INF","NaN",1.5]"#)

        for value: Float16 in [.infinity, -.infinity, .nan] {
            #expect(throws: SerializationError.self) {
                _ = try JSONSerializer().serialize(value)
            }
        }
    }
#endif

    /// A small, seeded random number generator, so failures reproduce.
    struct SplitMix64: RandomNumberGenerator {
        var state: UInt64

        init(seed: UInt64) {
            state = seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
