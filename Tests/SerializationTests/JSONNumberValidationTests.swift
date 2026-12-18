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
import Serialization
import SerializationJSON

@Suite("JSON number validation")
struct JSONNumberValidationTests {
    private struct NumberProbe: JSONDeserializable {
        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> NumberProbe {
            _ = try deserializer.deserializeNumber()
            return NumberProbe()
        }
    }

    /// Reads only the "name" field, so any other field goes through the skip path.
    private struct SkippingOuter: JSONDeserializable, Equatable {
        var name: String

        static func deserialize(from deserializer: consuming some JSONDeserializerProtocol & ~Copyable & ~Escapable) throws(DeserializationError) -> SkippingOuter {
            try deserializer.deserializeStruct { s throws(DeserializationError) in
                var name: String?
                try s.deserializeEachKeyAndValue { key, valueDeserializer throws(DeserializationError) -> Void in
                    switch key {
                    case "name": name = try valueDeserializer.deserialize(String.self)
                    default: break
                    }
                }
                return SkippingOuter(name: name ?? "")
            }
        }
    }

    private func expectDeserializationFails<T: JSONDeserializable>(
        _ type: T.Type, _ json: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let bytes = Array(json.utf8)
        #expect(throws: DeserializationError.self, sourceLocation: sourceLocation) {
            _ = try JSONDeserializer().deserialize(type, from: bytes.span.bytes)
        }
    }

    private func expectIntegerDeserializationFails<T: FixedWidthInteger & JSONDeserializable>(
        _ type: T.Type, _ json: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let bytes = Array(json.utf8)
        #expect(throws: DeserializationError.self, sourceLocation: sourceLocation) {
            _ = try JSONDeserializer().deserialize(type, from: bytes.span.bytes)
        }
        let arrayBytes = Array("[\(json)]".utf8)
        #expect(throws: DeserializationError.self, sourceLocation: sourceLocation) {
            _ = try JSONDeserializer().deserialize([T].self, from: arrayBytes.span.bytes)
        }
        let objectBytes = Array("{\"value\":\(json)}".utf8)
        #expect(throws: DeserializationError.self, sourceLocation: sourceLocation) {
            _ = try JSONDeserializer().deserialize([String: T].self, from: objectBytes.span.bytes)
        }
    }

    private func expectPrimitiveDeserializationFails(_ json: String, sourceLocation: SourceLocation = #_sourceLocation) {
        expectDeserializationFails(JSONPrimitive.self, json, sourceLocation: sourceLocation)
        expectDeserializationFails(NumberProbe.self, json, sourceLocation: sourceLocation)
        expectDeserializationFails([JSONPrimitive].self, "[\(json)]", sourceLocation: sourceLocation)
        expectDeserializationFails([String: JSONPrimitive].self, "{\"value\":\(json)}", sourceLocation: sourceLocation)
        expectDeserializationFails(SkippingOuter.self, "{\"name\":\"x\",\"extra\":\(json)}", sourceLocation: sourceLocation)
    }

    private func serialize(_ value: JSONPrimitive) throws -> String {
        let bytes: [UInt8] = try JSONSerializer().serialize(value) { span in
            span.withUnsafeBytes { Array($0) }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    // MARK: - Non-number bytes read as an integer (issue #35)

    /// A value beginning with `.`, `e` or `E` is not a number. Reading one as an integer must throw
    /// instead of retrying as a floating point number and trapping in `skipNumber()`.
    @Test(arguments: [".5", ".", "e5", "E", "+.5", "+.", "+e2", "+E", "+"])
    func nonNumberStartsFailAsIntegers(json: String) {
        expectIntegerDeserializationFails(Int.self, json)
        expectIntegerDeserializationFails(Int8.self, json)
        expectIntegerDeserializationFails(UInt8.self, json)
        expectIntegerDeserializationFails(Int128.self, json)
        expectIntegerDeserializationFails(UInt128.self, json)
        expectDeserializationFails(Float.self, json)
        expectDeserializationFails(Double.self, json)
    }

    @Test func nonNumberArrayAndObjectElementsFailAsIntegers() {
        for json in [".5", ".", "e5", "E"] {
            let arrayBytes = Array("[\(json)]".utf8)
            #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize([Int].self, from: arrayBytes.span.bytes)
            }
            let nestedBytes = Array("[\(json), 1]".utf8)
            #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize([Int].self, from: nestedBytes.span.bytes)
            }
            let objectBytes = Array("{\"value\":\(json)}".utf8)
            #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize([String: Int].self, from: objectBytes.span.bytes)
            }
        }
    }

    @Test(arguments: ["-.5", "-e5", "-E5", "-."])
    func negativeNonNumberStartsFailAsIntegers(json: String) {
        expectIntegerDeserializationFails(Int.self, json)
        expectIntegerDeserializationFails(UInt8.self, json)
        expectIntegerDeserializationFails(Int128.self, json)
        expectIntegerDeserializationFails(UInt128.self, json)
        expectDeserializationFails(Float.self, json)
        expectDeserializationFails(Double.self, json)
    }

    // MARK: - Leading plus (issue #40)

    /// RFC 8259 does not allow a leading `+` on a number.
    @Test(arguments: ["+1", "+0", "+1.5", "+1e2", "++1", "+-1"])
    func leadingPlusFailsForNumericTypes(json: String) {
        expectIntegerDeserializationFails(Int.self, json)
        expectIntegerDeserializationFails(UInt8.self, json)
        expectIntegerDeserializationFails(Int64.self, json)
        expectIntegerDeserializationFails(UInt64.self, json)
        expectPrimitiveDeserializationFails(json)
        expectDeserializationFails(Float.self, json)
        expectDeserializationFails(Double.self, json)
    }

    // MARK: - Malformed numbers in JSONPrimitive (issue #38)

    @Test(arguments: [
        "--1", "01", "1.", "1e", "-", "1-0", "1.2.3",
        "013", "3.", "0e", "0e+", "0e+-1", "1e+", "1e-", "1e++2", "1e--2",
        "1e2e3", "1e2.3", "1.e2", "1..2", "1+2", "1.2e", "1.2e+",
        "-01", "00", "-00", "--", "-+1", "-.5", "-e5", ".5", "e5", "E", "1e.2",
        "0x1", "-31ABCq42", "1x",
    ])
    func malformedNumbersFailForPrimitivesAndSkipping(json: String) {
        expectPrimitiveDeserializationFails(json)
    }

    @Test(arguments: ["1.2.3", "1e2e3", "1e+", "0x1"])
    func malformedNumbersFailForFloatingPoint(json: String) {
        expectDeserializationFails(Float.self, json)
        expectDeserializationFails(Double.self, json)
        expectDeserializationFails([Float].self, "[\(json)]")
        expectDeserializationFails([Double].self, "[\(json)]")
        expectDeserializationFails([String: Double].self, "{\"value\":\(json)}")
    }

    @Test func issue38ReproducerArrayIsRejected() {
        let bytes = Array("[--1,01,1.,1e,-,1-0,1.2.3]".utf8)
        #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize(JSONPrimitive.self, from: bytes.span.bytes)
        }
        #expect(throws: DeserializationError.self) {
            _ = try JSONDeserializer().deserialize([JSONPrimitive].self, from: bytes.span.bytes)
        }
    }

    @Test func malformedNumbersFailForDeserializeNumber() {
        for json in ["--1", "01", "1.", "1e", "-", "1-0", "1.2.3"] {
            expectDeserializationFails(NumberProbe.self, json)
        }
        #expect(throws: Never.self) {
            _ = try JSONDeserializer().deserialize(NumberProbe.self, from: Array("-1.5e3".utf8).span.bytes)
        }
    }

    @Test func validationErrorLocationsPointIntoTheInput() throws {
        func byteOffset(_ json: String) -> Int? {
            let bytes = Array(json.utf8)
            let error = #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize([JSONPrimitive].self, from: bytes.span.bytes)
            }
            return error?.sourceLocation?.byteOffset
        }
        // The second '.' of 1.2.3, the second '-' of --1, the leading zero of 01,
        // and the first offending character of 1e.2 and 1-0.
        #expect(byteOffset("[\n1.2.3]") == 5)
        #expect(byteOffset("[--1]") == 2)
        #expect(byteOffset("[01]") == 1)
        #expect(byteOffset("[1e.2]") == 3)
        #expect(byteOffset("[1-0]") == 2)
    }

    @Test func floatingPointValidationErrorLocationsAreAbsolute() throws {
        func byteOffset(_ json: String) -> Int? {
            let bytes = Array(json.utf8)
            let error = #expect(throws: DeserializationError.self) {
                _ = try JSONDeserializer().deserialize([Double].self, from: bytes.span.bytes)
            }
            return error?.sourceLocation?.byteOffset
        }
        // Errors reported through the floating-point path (prevalidateJSONNumber/validateNumber) are absolute too.
        #expect(byteOffset("[1.2.3]") == 4)
        #expect(byteOffset("[0e+]") == 3)
        #expect(byteOffset("[1e2e3]") == 4)
        #expect(byteOffset("[1-0]") == 2)
        #expect(byteOffset("[--1]") == 2)
        #expect(byteOffset("[01]") == 1)
        #expect(byteOffset("[1e]") == 2)
    }

    // MARK: - Valid numbers keep working

    @Test(arguments: [
        "0", "-0", "1", "-1", "10", "-10", "1234567890", "9007199254740993",
        "0.5", "-0.5", "1.25", "-1.25", "0.0", "-0.0",
        "1e10", "1E10", "1e+10", "1e-10", "1E+10", "1E-10", "1e0", "1e-0", "1e+0",
        "-1.5e-3", "1.5E+3", "0e0", "0e-0", "0E+0", "0e-10",
        "123.456e-100", "-123.456e-100",
        "123456789012345678901234567890", "-123456789012345678901234567890",
        "1.23456789012345678901234567890", "0.000000000000000000000000000001",
        "1e999", "12345678910111213141516171819202122232425262728293031",
    ])
    func validNumbersRoundTripThroughJSONPrimitive(json: String) throws {
        let bytes = Array(json.utf8)
        let value = try JSONDeserializer().deserialize(JSONPrimitive.self, from: bytes.span.bytes)
        guard case .number(let number) = value else {
            Issue.record("Expected \(json) to deserialize as a number")
            return
        }
        #expect(number.extendedPrecisionRepresentation == json)
        #expect(try serialize(value) == json)
        #expect(try JSONDeserializer().deserialize(JSONPrimitive.self, from: Array(json.utf8).span.bytes) == value)
        _ = try JSONDeserializer().deserialize(NumberProbe.self, from: bytes.span.bytes)

        let arrayBytes = Array("[\(json)]".utf8)
        #expect(try JSONDeserializer().deserialize([JSONPrimitive].self, from: arrayBytes.span.bytes) == [value])
        let objectBytes = Array("{\"value\":\(json)}".utf8)
        #expect(try JSONDeserializer().deserialize([String: JSONPrimitive].self, from: objectBytes.span.bytes) == ["value": value])
        let skippedBytes = Array("{\"name\":\"x\",\"extra\":\(json)}".utf8)
        #expect(try JSONDeserializer().deserialize(SkippingOuter.self, from: skippedBytes.span.bytes) == SkippingOuter(name: "x"))
    }

    @Test func validNumbersStillDeserializeAsIntegers() throws {
        func read<T: JSONDeserializable>(_ type: T.Type, _ json: String) throws -> T {
            try JSONDeserializer().deserialize(type, from: Array(json.utf8).span.bytes)
        }
        #expect(try read(Int.self, "0") == 0)
        #expect(try read(Int.self, "-0") == 0)
        #expect(try read(Int.self, "1") == 1)
        #expect(try read(Int.self, "-1") == -1)
        #expect(try read(Int.self, "1234567890") == 1234567890)
        #expect(try read(Int.self, "9223372036854775807") == Int.max)
        #expect(try read(Int.self, "-9223372036854775808") == Int.min)
        #expect(try read(Int.self, "1e2") == 100)
        #expect(try read(Int.self, "1.0") == 1)
        #expect(try read(Int8.self, "1200e-1") == 120)
        #expect(try read(UInt8.self, "255") == 255)
        #expect(try read(UInt8.self, "-0") == 0)
        #expect(try read([Int].self, "[-1,0,1,2]") == [-1, 0, 1, 2])
        #expect(try read([String: Int].self, "{\"value\":42}") == ["value": 42])
        #expect(try read(Double.self, "1") == 1)
        #expect(try read(Double.self, "1.5e-3") == 0.0015)
        #expect(try read(Float.self, "-2.01e-3") == -0.00201)
        #expect(try read(JSONPrimitive.self, "-0") == .number(.init(extendedPrecisionRepresentation: "-0")))
        #expect(try read(SkippingOuter.self, "{\"name\":\"x\",\"extra\":1.5e-3}") == SkippingOuter(name: "x"))
        #expect(try read(SkippingOuter.self, "{\"name\":\"x\",\"extra\":-0}") == SkippingOuter(name: "x"))
        #expect(try read(SkippingOuter.self, "{\"name\":\"x\",\"extra\":1e999}") == SkippingOuter(name: "x"))
    }

    @Test func validNumberSubscriptsStillWork() throws {
        let integer = JSONPrimitive.Number(extendedPrecisionRepresentation: "42")
        #expect(try integer[Int.self] == 42)
        let negative = JSONPrimitive.Number(extendedPrecisionRepresentation: "-42")
        #expect(try negative[Int64.self] == -42)
        let double = JSONPrimitive.Number(extendedPrecisionRepresentation: "-1.5e3")
        #expect(try double[Double.self] == -1500)
    }
}
