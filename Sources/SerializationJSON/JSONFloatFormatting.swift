//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2018-2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//
//
// The shortest text that reads back as a `Float16`, `Float` or `Double`, written straight into the serializer's
// output.
//
// This is a port of the standard library's `FloatingPointToString.swift` (`_Float16ToASCII`, `_Float32ToASCII`,
// `_Float64ToASCII` and `_finishFormatting`), the code behind `description`, so the digits are the same: the fewest
// that read back as the value, the closest of those to it, ties to even. That file explains the algorithm and cites
// its sources (Schubfach, Grisu, Andrysco, Jhala and Lerner). The differences:
//
// - Integral values have no ".0" ("12", "-0"), which the serializer used to remove from `description`.
// - It uses only public API, so it builds wherever Swift does: multi-byte stores are explicitly little-endian, and it
//   avoids standard library internals (`_InlineArray`, `UInt128._low`, `unsafeBitCast` of a `Bool`).
// - The text is built in the output itself, and moved to its start with two 16-byte copies.
// - A decimal point inside the digits is inserted with two 16-byte copies rather than a loop moving a byte at a time.
// - Exponents are converted with arithmetic rather than a table of digit pairs.
// - Values must be finite: the serializer handles NaNs and infinities itself, since JSON can't represent them.
//
// Bounds: the text is built in a workspace of `workspaceSize` bytes at the start of the span, first filled with "0"
// characters, then moved to the start. Digits are stored from offset 6, leaving room for a minus sign and "0.000"
// before them, and the first digit is at most at offset 22 (a `Double`'s 16-digit field is all zeros only for
// 5e-324, whose one digit is the extra digit after it). After the fill, nothing is stored past offset 38 (a fraction
// copied back after a decimal point) or loaded past offset 53 (the 32 bytes moved from the text's start). `write`
// checks that the span holds the workspace, and debug builds check every offset.

import Serialization

extension JSONWriter {
    /// Writes the shortest text that reads back as `value`.
    @inline(__always)
    mutating func serializeFloatingPoint(_ value: some JSONFloatFormattable) {
        data.appendInPlace(minimumCapacity: JSONFloatFormatting.workspaceSize) { buffer in
            value.writeJSONText(to: &buffer)
        }
    }
}

internal protocol JSONFloatFormattable: BinaryFloatingPoint {
    /// Writes the shortest text that reads back as `self` at the start of `buffer`, which must hold at least
    /// `JSONFloatFormatting.workspaceSize` bytes, and returns its length.
    func writeJSONText(to buffer: inout MutableRawSpan) -> Int
}

extension Double: JSONFloatFormattable {
    @inline(__always)
    func writeJSONText(to buffer: inout MutableRawSpan) -> Int {
        JSONFloatFormatting.write(self, to: &buffer)
    }
}

extension Float: JSONFloatFormattable {
    @inline(__always)
    func writeJSONText(to buffer: inout MutableRawSpan) -> Int {
        JSONFloatFormatting.write(self, to: &buffer)
    }
}

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
extension Float16: JSONFloatFormattable {
    @inline(__always)
    func writeJSONText(to buffer: inout MutableRawSpan) -> Int {
        JSONFloatFormatting.write(self, to: &buffer)
    }
}
#endif

internal enum JSONFloatFormatting {
    /// The bytes the formatter works in: the span it writes to must hold at least this many.
    static var workspaceSize: Int { 64 }

    // MARK: Double

    /// Writes the shortest text that reads back as `f` at the start of `buffer` and returns its length.
    @inline(__always)
    static func write(_ f: Double, to buffer: inout MutableRawSpan) -> Int {
        precondition(buffer.byteCount >= workspaceSize, "The float formatter's workspace doesn't fit")

        let significandBitCount = Double.significandBitCount + 1 // 53
        let exponentBias = 1022 + significandBitCount
        let bits = f.bitPattern
        let negative = bits >> 63 != 0
        let exponentBits = Int(truncatingIfNeeded: bits >> 52) & 0x7ff
        let fraction = bits & 0x000f_ffff_ffff_ffff
        let binaryExponent: Int
        let significand: UInt64

        // Step 1: Handle the special cases, decompose the input

        precondition(exponentBits != 0x7ff, "The float formatter needs a finite value")
        if exponentBits == 0 {
            if fraction == 0 {
                return writeZero(negative: negative, to: &buffer)
            }
            // Subnormal
            significand = fraction
            binaryExponent = 1 &- exponentBias
        } else {
            significand = fraction | (1 << 52)
            binaryExponent = exponentBits &- exponentBias
        }
        let isBoundary = fraction == 0
        fillWorkspace(&buffer)

        // Step 2: Compute the base 10 exponent to match the rounding interval

        let maybeLogThreeQuarters: Int64 = isBoundary ? -536607787 : 0
        let rawBase10Power = Int64(binaryExponent) &* 1292913986 &+ maybeLogThreeQuarters
        var base10Power = Int(truncatingIfNeeded: (rawBase10Power &+ 0xffffffff) &>> 32)

        // Step 3: Look up power-of-10 scale factor

        let (powerOfTen, powerOfTenExponent) = powerOf10Binary64(0 &- base10Power)

        // Step 4: Scale the interval (with rounding)

        // After scaling, we'll use a 54.74 fixed-point format
        let integerBits = significandBitCount + 1
        let fractionBits = 128 - integerBits
        let fractionMask = (UInt128(1) << fractionBits) - 1
        let oneHalf = UInt128(1) << (fractionBits - 1)

        let narrowInterval = Int(truncatingIfNeeded: fraction & 1)

        // Scale one binary ULP
        let align = integerBits &- (binaryExponent &+ powerOfTenExponent)
        var scaledBinaryUlp = powerOfTen &>> align
        scaledBinaryUlp &+= UInt128(truncatingIfNeeded: 3 &- 6 &* narrowInterval)

        // Scale the upper limit
        let low = UInt128(UInt64(truncatingIfNeeded: powerOfTen)) &* UInt128(significand)
        let high = UInt128(UInt64(truncatingIfNeeded: powerOfTen &>> 64)) &* UInt128(significand)
        let upperBound = (low &>> align) &+ (high &<< (64 &- align)) &+ (scaledBinaryUlp &>> 1)

        // Compute the width of the scaled rounding interval
        var intervalWidth = scaledBinaryUlp
        if isBoundary {
            // In the power-of-two case, the interval is 3/4 ULP.
            intervalWidth &-= intervalWidth &>> 2
        }

        // Step 5: Emit most of the decimal digits into the destination buffer

        var firstDigit = 6
        var nextDigit = firstDigit

        let base10Significand = UInt64(truncatingIfNeeded: upperBound &>> fractionBits)
        var delta = upperBound & fractionMask

        // Convert the digits we have so far and write them out...
        let digits = sixteenDecimalDigits(base10Significand)
        buffer.storeWorkspace(digits &+ 0x3030_3030_3030_3030_3030_3030_3030_3030, at: firstDigit)
        nextDigit &+= 16

        // Trim leading zero digits
        firstDigit &+= digits.trailingZeroBitCount &>> 3

        // Step 6: Compute one more decimal digit if necessary

        if intervalWidth > delta {
            // Step 6, Case A: We have a value that lies within the interval
            // We don't need any more digits, we only need to trim trailing zeros
            let trailingZeros = digits.leadingZeroBitCount &>> 3
            nextDigit &-= trailingZeros
            base10Power &+= trailingZeros
        } else {
            // Step 6, Case B: We need another digit
            let halfUlp = scaledBinaryUlp &* 5
            delta = delta &* 10 &- halfUlp
            intervalWidth = intervalWidth &* 10 &- halfUlp

            var digit = UInt8(truncatingIfNeeded: delta &>> fractionBits)
            delta &= fractionMask

            let epsilon = UInt128(64)
            let greater = bit(delta > oneHalf &+ epsilon)
            let greaterOrEqual = bit(delta > oneHalf &- epsilon)
            let outOfInterval = bit(delta > intervalWidth)
            digit &+= greater | (greaterOrEqual & digit) | outOfInterval

            buffer.storeWorkspace(digit &+ 0x30, at: nextDigit)
            nextDigit &+= 1
            base10Power &-= 1
        }

        // Step 7: Finish formatting
        let forceExponential = binaryExponent > 1 || (binaryExponent == 1 && !isBoundary)
        let text = finishFormatting(
            &buffer,
            negative: negative,
            firstDigit: firstDigit,
            nextDigit: nextDigit,
            forceExponential: forceExponential,
            base10Power: base10Power
        )
        return moveToStart(text, in: &buffer)
    }

    // MARK: Float

    /// Writes the shortest text that reads back as `f` at the start of `buffer` and returns its length.
    @inline(__always)
    static func write(_ f: Float, to buffer: inout MutableRawSpan) -> Int {
        precondition(buffer.byteCount >= workspaceSize, "The float formatter's workspace doesn't fit")

        let significandBitCount = Float.significandBitCount + 1 // 24
        let exponentBias = 126 + significandBitCount
        let bits = f.bitPattern
        let negative = bits >> 31 != 0
        let exponentBits = Int(truncatingIfNeeded: bits >> 23) & 0xff
        let fraction = bits & 0x007f_ffff
        let binaryExponent: Int
        let significand: UInt32

        // Step 1: Decompose the input, handle the special cases

        precondition(exponentBits != 0xff, "The float formatter needs a finite value")
        if exponentBits == 0 {
            if fraction == 0 {
                return writeZero(negative: negative, to: &buffer)
            }
            // Subnormal
            significand = fraction
            binaryExponent = 1 &- exponentBias
        } else {
            significand = fraction | (1 << 23)
            binaryExponent = exponentBits &- exponentBias
        }
        let isBoundary = fraction == 0
        fillWorkspace(&buffer)

        // Step 2: Compute the base 10 exponent to match the rounding interval

        // Following Schubfach, let RI = the width of the rounding interval
        // Compute base10Power such that
        //    10^base10Power > RI > 10^(base10Power - 1)
        // In the common case where RI = 2^e exactly, this implies that:
        //    base10Power = ceiling(e * log10(2))
        // For an exact power of 2, the rounding interval is 25% narrower, so
        //    base10Power = ceiling(e * log10(2) + log10(0.75))
        let maybeLogThreeQuarters: Int64 = isBoundary ? -536607787 : 0
        let rawBase10Power = Int64(binaryExponent) &* 1292913986 &+ maybeLogThreeQuarters
        var base10Power = Int(truncatingIfNeeded: (rawBase10Power &+ 0xffffffff) &>> 32)

        // Step 3: Look up power-of-10 scale factor
        //     powerOfTen * 2^powerOfTenExponent

        let powerOfTen = powersOf10Float32[33 &- base10Power]
        let powerOfTenExponent = binaryExponentFor10ToThe(0 &- base10Power)

        // Step 4: Scale the interval (with rounding)

        // The worst case (asymmetric) needs one more integer bit than the binary significand.
        let integerBits = significandBitCount + 1
        let fractionBits = 64 - integerBits
        let fractionMask = (UInt64(1) << fractionBits) - 1
        let oneHalf = UInt64(1) << (fractionBits - 1)

        // If the significand is even, widen the interval; if odd, narrow it.
        let narrowInterval = UInt64(fraction & 1)

        // Scale one binary ULP
        let align = integerBits &- (binaryExponent &+ powerOfTenExponent)
        var scaledBinaryUlp = powerOfTen &>> align
        scaledBinaryUlp &+= 3 &- 6 &* narrowInterval

        // Scaled upper bound of the rounding interval: (high << 32) + low is the 96-bit intermediate value.
        let mask32 = UInt64(UInt32.max)
        let low = (powerOfTen & mask32) &* UInt64(significand)
        let high = (powerOfTen &>> 32) &* UInt64(significand)
        let upperBound = (low &>> align) &+ (high &<< (32 &- align)) &+ (scaledBinaryUlp &>> 1)

        // Width of the scaled rounding interval
        var intervalWidth = scaledBinaryUlp
        if isBoundary {
            // In the power-of-two case, the interval is 3/4 ULP.
            intervalWidth &-= intervalWidth &>> 2
        }

        // Step 5: Emit most of the decimal digits into the destination buffer

        var firstDigit = 6
        var nextDigit = firstDigit

        let base10Significand = UInt32(truncatingIfNeeded: upperBound &>> fractionBits)
        var delta = upperBound & fractionMask

        let digits = eightDecimalDigits(base10Significand)
        buffer.storeWorkspace(digits &+ 0x3030_3030_3030_3030, at: firstDigit)
        nextDigit &+= 8

        // Trim leading zero digits (the most significant digits are the low bytes)
        firstDigit &+= digits.trailingZeroBitCount &>> 3

        // Step 6: Compute one more decimal digit if necessary

        if intervalWidth > delta {
            // Step 6, Case A: the digits so far are in the rounding interval; trim trailing zeros
            let trailingZeros = digits.leadingZeroBitCount &>> 3
            nextDigit &-= trailingZeros
            base10Power &+= trailingZeros
        } else {
            // Step 6, Case B: We need another digit
            // Measure `delta` and `intervalWidth` from the value rather than the upper bound, scaled by 10.
            let halfUlp = scaledBinaryUlp &* 5
            delta = delta &* 10 &- halfUlp
            intervalWidth = intervalWidth &* 10 &- halfUlp

            var digit = UInt8(truncatingIfNeeded: delta &>> fractionBits)
            delta &= fractionMask

            // `digit` is the closest digit below the value, `digit + 1` the closest above: pick the closer, ties to
            // even, and the upper one when the lower is outside the interval.
            let epsilon = UInt64(64)
            let greater = bit(delta > oneHalf &+ epsilon)
            let greaterOrEqual = bit(delta > oneHalf &- epsilon)
            let outOfInterval = bit(delta > intervalWidth)
            digit &+= greater | (greaterOrEqual & digit) | outOfInterval

            buffer.storeWorkspace(digit &+ 0x30, at: nextDigit)
            nextDigit &+= 1
            base10Power &-= 1
        }

        // Step 7: Finish formatting
        let forceExponential = binaryExponent > 1 || (binaryExponent == 1 && !isBoundary)
        let text = finishFormatting(
            &buffer,
            negative: negative,
            firstDigit: firstDigit,
            nextDigit: nextDigit,
            forceExponential: forceExponential,
            base10Power: base10Power
        )
        return moveToStart(text, in: &buffer)
    }

    // MARK: Float16

#if !((os(macOS) || targetEnvironment(macCatalyst)) && arch(x86_64)) // Float16 is unavailable on Intel Macs
    /// Writes the shortest text that reads back as `f` at the start of `buffer` and returns its length.
    ///
    /// Integral values are written in full, never in exponential form ("65504", not "6.55e+04"), so the general path
    /// only handles negative binary exponents, which scale by a positive power of ten exactly in integers.
    @inline(__always)
    static func write(_ f: Float16, to buffer: inout MutableRawSpan) -> Int {
        precondition(buffer.byteCount >= workspaceSize, "The float formatter's workspace doesn't fit")

        let significandBitCount = Float16.significandBitCount + 1 // 11
        let exponentBias = 14 + significandBitCount
        let bits = f.bitPattern
        let negative = bits >> 15 != 0
        let exponentBits = Int(truncatingIfNeeded: bits >> 10) & 0x1f
        let fraction = bits & 0x03ff
        let binaryExponent: Int
        let significand: UInt16

        // Step 1: Handle the special cases, decompose the input

        precondition(exponentBits != 0x1f, "The float formatter needs a finite value")
        if exponentBits == 0 {
            if fraction == 0 {
                return writeZero(negative: negative, to: &buffer)
            }
            // Subnormal
            significand = fraction
            binaryExponent = 1 &- exponentBias
        } else {
            let b = exponentBits &- exponentBias
            let s = fraction | (1 << 10)
            if b > 0 {
                // Integral values, as described above
                fillWorkspace(&buffer)
                let digits = eightDecimalDigits(UInt32(s) &<< b)
                var start = 1
                buffer.storeWorkspace(digits &+ 0x3030_3030_3030_3030, at: start)
                let end = start &+ 8

                // Trim leading zeros and insert `-` if appropriate
                start &+= digits.trailingZeroBitCount &>> 3
                if negative {
                    start &-= 1
                    buffer.storeWorkspace(UInt8(ascii: "-"), at: start)
                }
                return moveToStart(start..<end, in: &buffer)
            }
            significand = s
            binaryExponent = b
        }
        fillWorkspace(&buffer)

        // Step 2: Compute the base 10 exponent to match the rounding interval
        // log10(2) * 2^8 ~= 77     log10(3/4) * 2^8 ~= -32
        let maybeLogThreeQuarters = fraction == 0 ? -32 : 0
        let rawBase10Power = binaryExponent &* 77 &+ maybeLogThreeQuarters
        var base10Power = (rawBase10Power &+ 0xff) >> 8

        // Step 3: Look up power-of-10 scale factor
        let powerOfTen = UInt64(powersOf10Float16[0 &- base10Power])

        // Step 4: Scale the interval (with rounding)

        // If significand is odd, we need to narrow the interval
        let narrowInterval = UInt64(fraction & 1)

        // Scale 1 binary ULP
        var scaledBinaryUlp = powerOfTen &<< (32 &+ binaryExponent)
        scaledBinaryUlp &+= 2 &- 4 &* narrowInterval

        // We'll use 32.32 fixed point from here on...
        let fractionBits = 32
        let fractionMask = (UInt64(1) << fractionBits) - 1
        let oneHalf = UInt64(1) << (fractionBits - 1)

        // Scaled upper limit of the rounding interval
        let u0 = powerOfTen &* UInt64(significand)
        let u1 = u0 &<< (32 &+ binaryExponent)
        let upperBound = u1 &+ (scaledBinaryUlp &>> 1)
        var base10Significand = UInt32(truncatingIfNeeded: upperBound &>> fractionBits)
        let delta = upperBound & fractionMask

        // Scaled distance from the value above to the lower bound of the rounding interval.
        var intervalWidth = scaledBinaryUlp
        if fraction == 0 {
            intervalWidth &-= intervalWidth &>> 2
        }

        // Step 6: Compute one more decimal digit if necessary
        if intervalWidth < delta {
            // Measure from the value rather than the upper bound of the rounding interval.
            let halfUlp = scaledBinaryUlp &* 5
            var delta = delta &* 10 &- halfUlp
            intervalWidth = intervalWidth &* 10 &- halfUlp

            // Compute the additional digit
            var digit = UInt8(truncatingIfNeeded: delta &>> fractionBits)
            delta &= fractionMask

            // `digit` is below the value, `digit + 1` above it: pick the closer, ties to even, and the upper one
            // when the lower is outside the interval.
            let greater = bit(delta > oneHalf)
            let greaterOrEqual = bit(delta >= oneHalf)
            let outOfInterval = bit(delta > intervalWidth)
            digit &+= greater | (greaterOrEqual & digit) | outOfInterval

            base10Significand = base10Significand &* 10 &+ UInt32(digit)
            base10Power &-= 1
        }

        // Step 7: Convert the digits and write them out...
        var digits = eightDecimalDigits(base10Significand)
        let trailingZeros = digits.leadingZeroBitCount &>> 3
        digits &<<= trailingZeros &* 8
        base10Power &+= trailingZeros

        let startOffset = 6
        buffer.storeWorkspace(digits &+ 0x3030_3030_3030_3030, at: startOffset)
        let firstDigit = startOffset &+ digits.trailingZeroBitCount &>> 3
        let nextDigit = startOffset &+ 8

        // Step 8: Finish formatting
        let text = finishFormatting(
            &buffer,
            negative: negative,
            firstDigit: firstDigit,
            nextDigit: nextDigit,
            forceExponential: false,
            base10Power: base10Power
        )
        return moveToStart(text, in: &buffer)
    }
#endif

    // MARK: Common helpers

    /// Converts the digits between `firstDigit` and `nextDigit` into the final text, inserting a decimal point, a
    /// minus sign and an exponent as needed, and returns where the text is.
    ///
    /// This relies on at least 6 bytes before `firstDigit` and every byte not yet written being "0".
    @inline(__always)
    private static func finishFormatting(
        _ buffer: inout MutableRawSpan,
        negative: Bool,
        firstDigit: Int,
        nextDigit: Int,
        forceExponential: Bool,
        base10Power: Int
    ) -> Range<Int> {
        var firstDigit = firstDigit
        var nextDigit = nextDigit

        let digitCount = nextDigit &- firstDigit
        var p = base10Power &+ digitCount &- 1
        if p < -4 || forceExponential {
            // Exponential form: "-1.23456789e+123"
            // Rewrite "123456789" => "1.23456789" by moving the first digit to the left one byte and overwriting a
            // period. We don't do this for single-digit significands: "1e+78", "5e-324"
            if digitCount > 1 {
                let t = buffer.loadWorkspaceByte(at: firstDigit)
                buffer.storeWorkspace(UInt8(ascii: "."), at: firstDigit)
                firstDigit &-= 1
                buffer.storeWorkspace(t, at: firstDigit)
            }
            // Append the exponent
            buffer.storeWorkspace(UInt8(ascii: "e"), at: nextDigit)
            nextDigit &+= 1
            let powerSign: UInt8
            if p < 0 {
                powerSign = UInt8(ascii: "-")
                p = 0 &- p
            } else {
                powerSign = UInt8(ascii: "+")
            }
            buffer.storeWorkspace(powerSign, at: nextDigit)
            nextDigit &+= 1
            if p > 99 {
                assert(p <= 999, "Exponent too large for Double")
                buffer.storeWorkspace(0x30 &+ UInt8(truncatingIfNeeded: p / 100), at: nextDigit)
                nextDigit &+= 1
                p = p % 100
            }
            // For historical reasons, exponents are always at least 2 digits
            let tens = p / 10
            let ones = p &- tens &* 10
            let pair = UInt16(truncatingIfNeeded: 0x30 &+ tens) | (UInt16(truncatingIfNeeded: 0x30 &+ ones) &<< 8)
            buffer.storeWorkspace(pair, at: nextDigit)
            nextDigit &+= 2
        } else if p < 0 {
            // "-0.000123456789"
            // The bytes before the digits are already "0", so back up the start to include them...
            firstDigit &+= p &- 1
            // ... and then overwrite a decimal point to get "0." at the beginning
            buffer.storeWorkspace(UInt8(ascii: "."), at: firstDigit &+ 1)
        } else if p &+ 1 < digitCount {
            // "123456.789"
            // Move the first p + 1 digits back one position and put a decimal point after them. Both parts have at
            // most 16 digits, so two 16-byte copies do it whatever their lengths: the integer part moves back with
            // the 16 bytes from its start, then the fraction, saved first, goes back where it was.
            let integerPart = buffer.loadWorkspace(at: firstDigit)
            let fractionPart = buffer.loadWorkspace(at: firstDigit &+ p &+ 1)
            firstDigit &-= 1
            buffer.storeWorkspace(integerPart, at: firstDigit)
            buffer.storeWorkspace(UInt8(ascii: "."), at: firstDigit &+ p &+ 1)
            buffer.storeWorkspace(fractionPart, at: firstDigit &+ p &+ 2)
        } else {
            // "12345678900"
            // The trailing zeros are already in the buffer. JSON doesn't need the ".0" `description` adds.
            nextDigit = firstDigit &+ p &+ 1
        }
        if negative {
            firstDigit &-= 1
            buffer.storeWorkspace(UInt8(ascii: "-"), at: firstDigit)
        }
        return firstDigit..<nextDigit
    }

    /// Fills the workspace with "0" characters, which the formatting relies on.
    @inline(__always)
    private static func fillWorkspace(_ buffer: inout MutableRawSpan) {
        let zeros: UInt128 = 0x3030_3030_3030_3030_3030_3030_3030_3030
        buffer.storeWorkspace(zeros, at: 0)
        buffer.storeWorkspace(zeros, at: 16)
        buffer.storeWorkspace(zeros, at: 32)
        buffer.storeWorkspace(zeros, at: 48)
    }

    /// Moves `text`, at most 32 bytes, to the start of the workspace and returns its length.
    @inline(__always)
    private static func moveToStart(_ text: Range<Int>, in buffer: inout MutableRawSpan) -> Int {
        assert(text.count <= 32 && text.lowerBound <= 32)
        let first = buffer.loadWorkspace(at: text.lowerBound)
        let second = buffer.loadWorkspace(at: text.lowerBound &+ 16)
        buffer.storeWorkspace(first, at: 0)
        buffer.storeWorkspace(second, at: 16)
        return text.upperBound &- text.lowerBound
    }

    @inline(__always)
    private static func writeZero(negative: Bool, to buffer: inout MutableRawSpan) -> Int {
        if negative {
            buffer.storeWorkspace(UInt16(0x302d), at: 0) // "-0"
            return 2
        } else {
            buffer.storeWorkspace(UInt8(ascii: "0"), at: 0)
            return 1
        }
    }

    /// 1 for `true`, 0 for `false`: combining conditions arithmetically is faster than branching on them.
    @inline(__always)
    private static func bit(_ condition: Bool) -> UInt8 {
        condition ? 1 : 0
    }

    /// Converts an integer less than 10^8 into exactly 8 decimal digits in a UInt64, the most significant in the low
    /// byte: adding 0x3030303030303030 and storing it little-endian gives the ASCII text.
    ///
    /// This implementation is based on work by Paul Khuong:
    /// https://pvk.ca/Blog/2017/12/22/appnexus-common-framework-its-out-also-how-to-print-integers-faster/
    @inline(__always)
    private static func eightDecimalDigits(_ n: UInt32) -> UInt64 {
        // Break into two numbers of 4 decimal digits each
        let div8 = n / 10000
        let mod8 = n &- div8 &* 10000
        let fours = UInt64(div8) | (UInt64(mod8) &<< 32)

        // Break into 4 numbers of 2 decimal digits each
        let mask100: UInt64 = 0x0000_007f_0000_007f
        let div4 = ((fours &* 10486) &>> 20) & mask100
        let mod4 = fours &- 100 &* div4
        let pairs = div4 | (mod4 &<< 16)

        // Break into 8 numbers of a single decimal digit each
        let mask10: UInt64 = 0x000f_000f_000f_000f
        let div2 = ((pairs &* 103) &>> 10) & mask10
        let mod2 = pairs &- 10 &* div2
        return div2 | (mod2 &<< 8)
    }

    /// Converts an integer less than 10^16 into exactly 16 decimal digits, the most significant in the low byte.
    @inline(__always)
    private static func sixteenDecimalDigits(_ n: UInt64) -> UInt128 {
        let high8 = n / 100_000_000
        let low8 = n &- high8 &* 100_000_000
        let first = eightDecimalDigits(UInt32(truncatingIfNeeded: high8))
        let second = eightDecimalDigits(UInt32(truncatingIfNeeded: low8))
        return UInt128(first) | (UInt128(second) &<< 64)
    }

    // MARK: Powers of 10

    /// 10^p as a 128-bit significand, rounded down, with the binary point at the left, and its binary exponent.
    @inline(__always)
    private static func powerOf10Binary64(_ p: Int) -> (significand: UInt128, exponent: Int) {
        if p >= 0 && p <= 55 {
            let upper64 = powersOf10Exact128[p &* 2 &+ 1]
            let lower64 = powersOf10Exact128[p &* 2]
            return ((UInt128(upper64) &<< 64) | UInt128(lower64), binaryExponentFor10ToThe(p))
        }

        let index = p &+ 400
        let mainPower = index / 28
        let baseHigh = powersOf10Binary64[mainPower &* 2 &+ 1]
        let baseLow = powersOf10Binary64[mainPower &* 2]
        let extraPower = index &- mainPower &* 28
        let baseExponent = binaryExponentFor10ToThe(p &- extraPower)

        if extraPower == 0 {
            return ((UInt128(baseHigh) &<< 64) | UInt128(baseLow), baseExponent)
        } else {
            let extra = powersOf10Exact128[extraPower &* 2 &+ 1]
            let high = UInt128(baseHigh) &* UInt128(extra)
            let low = UInt128(baseLow) &* UInt128(extra) &+ UInt128(UInt64.max &>> 1)
            return (high &+ (low &>> 64), baseExponent &+ binaryExponentFor10ToThe(extraPower))
        }
    }

    @inline(__always)
    private static func binaryExponentFor10ToThe(_ p: Int) -> Int {
        Int(((Int64(p) &* 55732705) &>> 24) &+ 1)
    }
}

extension MutableRawSpan {
    /// Stores `value` little-endian at `offset` in the float formatter's workspace.
    @inline(__always)
    fileprivate mutating func storeWorkspace<T: FixedWidthInteger & BitwiseCopyable>(_ value: T, at offset: Int) {
        assert(offset >= 0 && offset &+ MemoryLayout<T>.size <= JSONFloatFormatting.workspaceSize)
        // Safe: the formatter writes only inside its workspace (see "Bounds" at the top of the file), and checked
        // that the span holds the workspace before writing.
        unsafe storeBytes(of: value.littleEndian, toUncheckedByteOffset: offset, as: T.self)
    }

    /// Loads 16 bytes, little-endian, from `offset` in the float formatter's workspace.
    @inline(__always)
    fileprivate func loadWorkspace(at offset: Int) -> UInt128 {
        assert(offset >= 0 && offset &+ 16 <= JSONFloatFormatting.workspaceSize)
        // Safe: the formatter reads only inside its workspace, which it filled first (see "Bounds" at the top of the
        // file), and checked that the span holds the workspace.
        return UInt128(littleEndian: unsafe unsafeLoadUnaligned(fromUncheckedByteOffset: offset, as: UInt128.self))
    }

    /// Loads the byte at `offset` in the float formatter's workspace.
    @inline(__always)
    fileprivate func loadWorkspaceByte(at offset: Int) -> UInt8 {
        assert(offset >= 0 && offset < JSONFloatFormatting.workspaceSize)
        // Safe: the formatter reads only inside its workspace, which it filled first (see "Bounds" at the top of the
        // file), and checked that the span holds the workspace.
        return unsafe unsafeLoad(fromUncheckedByteOffset: offset, as: UInt8.self)
    }
}

// MARK: - Tables

// Each of the constant values here have an implicit binary point at the extreme left and when not exact, are rounded
// _down_ from the exact values. For example, the first row of the powersOf10Binary64 table below says that:
//
//   0x0.95fe7e07c91efafa3931b850df08e738 x 2^-1328
//
// is the result of rounding down the exact binary value of 10^-400 to 128 significant bits. The binary exponent is
// not stored; `binaryExponentFor10ToThe(p)` computes it.

/// 10^0 through 10^7, for `Float16`.
private let powersOf10Float16: InlineArray<8, UInt32> = [
    1, 10, 100, 1000, 10000, 100000, 1000000, 10000000,
]

/// 10^-33 through 10^50, for `Float`.
private let powersOf10Float32: InlineArray<84, UInt64> = [
    0xa6274bbdd0fadd61, // x 2^-109 ~= 10^-33
    0xcfb11ead453994ba, // x 2^-106 ~= 10^-32
    0x81ceb32c4b43fcf4, // x 2^-102 ~= 10^-31
    0xa2425ff75e14fc31, // x 2^-99 ~= 10^-30
    0xcad2f7f5359a3b3e, // x 2^-96 ~= 10^-29
    0xfd87b5f28300ca0d, // x 2^-93 ~= 10^-28
    0x9e74d1b791e07e48, // x 2^-89 ~= 10^-27
    0xc612062576589dda, // x 2^-86 ~= 10^-26
    0xf79687aed3eec551, // x 2^-83 ~= 10^-25
    0x9abe14cd44753b52, // x 2^-79 ~= 10^-24
    0xc16d9a0095928a27, // x 2^-76 ~= 10^-23
    0xf1c90080baf72cb1, // x 2^-73 ~= 10^-22
    0x971da05074da7bee, // x 2^-69 ~= 10^-21
    0xbce5086492111aea, // x 2^-66 ~= 10^-20
    0xec1e4a7db69561a5, // x 2^-63 ~= 10^-19
    0x9392ee8e921d5d07, // x 2^-59 ~= 10^-18
    0xb877aa3236a4b449, // x 2^-56 ~= 10^-17
    0xe69594bec44de15b, // x 2^-53 ~= 10^-16
    0x901d7cf73ab0acd9, // x 2^-49 ~= 10^-15
    0xb424dc35095cd80f, // x 2^-46 ~= 10^-14
    0xe12e13424bb40e13, // x 2^-43 ~= 10^-13
    0x8cbccc096f5088cb, // x 2^-39 ~= 10^-12
    0xafebff0bcb24aafe, // x 2^-36 ~= 10^-11
    0xdbe6fecebdedd5be, // x 2^-33 ~= 10^-10
    0x89705f4136b4a597, // x 2^-29 ~= 10^-9
    0xabcc77118461cefc, // x 2^-26 ~= 10^-8
    0xd6bf94d5e57a42bc, // x 2^-23 ~= 10^-7
    0x8637bd05af6c69b5, // x 2^-19 ~= 10^-6
    0xa7c5ac471b478423, // x 2^-16 ~= 10^-5
    0xd1b71758e219652b, // x 2^-13 ~= 10^-4
    0x83126e978d4fdf3b, // x 2^-9 ~= 10^-3
    0xa3d70a3d70a3d70a, // x 2^-6 ~= 10^-2
    0xcccccccccccccccc, // x 2^-3 ~= 10^-1
    0x8000000000000000, // x 2^1 == 10^0 exactly
    0xa000000000000000, // x 2^4 == 10^1 exactly
    0xc800000000000000, // x 2^7 == 10^2 exactly
    0xfa00000000000000, // x 2^10 == 10^3 exactly
    0x9c40000000000000, // x 2^14 == 10^4 exactly
    0xc350000000000000, // x 2^17 == 10^5 exactly
    0xf424000000000000, // x 2^20 == 10^6 exactly
    0x9896800000000000, // x 2^24 == 10^7 exactly
    0xbebc200000000000, // x 2^27 == 10^8 exactly
    0xee6b280000000000, // x 2^30 == 10^9 exactly
    0x9502f90000000000, // x 2^34 == 10^10 exactly
    0xba43b74000000000, // x 2^37 == 10^11 exactly
    0xe8d4a51000000000, // x 2^40 == 10^12 exactly
    0x9184e72a00000000, // x 2^44 == 10^13 exactly
    0xb5e620f480000000, // x 2^47 == 10^14 exactly
    0xe35fa931a0000000, // x 2^50 == 10^15 exactly
    0x8e1bc9bf04000000, // x 2^54 == 10^16 exactly
    0xb1a2bc2ec5000000, // x 2^57 == 10^17 exactly
    0xde0b6b3a76400000, // x 2^60 == 10^18 exactly
    0x8ac7230489e80000, // x 2^64 == 10^19 exactly
    0xad78ebc5ac620000, // x 2^67 == 10^20 exactly
    0xd8d726b7177a8000, // x 2^70 == 10^21 exactly
    0x878678326eac9000, // x 2^74 == 10^22 exactly
    0xa968163f0a57b400, // x 2^77 == 10^23 exactly
    0xd3c21bcecceda100, // x 2^80 == 10^24 exactly
    0x84595161401484a0, // x 2^84 == 10^25 exactly
    0xa56fa5b99019a5c8, // x 2^87 == 10^26 exactly
    0xcecb8f27f4200f3a, // x 2^90 == 10^27 exactly
    0x813f3978f8940984, // x 2^94 ~= 10^28
    0xa18f07d736b90be5, // x 2^97 ~= 10^29
    0xc9f2c9cd04674ede, // x 2^100 ~= 10^30
    0xfc6f7c4045812296, // x 2^103 ~= 10^31
    0x9dc5ada82b70b59d, // x 2^107 ~= 10^32
    0xc5371912364ce305, // x 2^110 ~= 10^33
    0xf684df56c3e01bc6, // x 2^113 ~= 10^34
    0x9a130b963a6c115c, // x 2^117 ~= 10^35
    0xc097ce7bc90715b3, // x 2^120 ~= 10^36
    0xf0bdc21abb48db20, // x 2^123 ~= 10^37
    0x96769950b50d88f4, // x 2^127 ~= 10^38
    0xbc143fa4e250eb31, // x 2^130 ~= 10^39
    0xeb194f8e1ae525fd, // x 2^133 ~= 10^40
    0x92efd1b8d0cf37be, // x 2^137 ~= 10^41
    0xb7abc627050305ad, // x 2^140 ~= 10^42
    0xe596b7b0c643c719, // x 2^143 ~= 10^43
    0x8f7e32ce7bea5c6f, // x 2^147 ~= 10^44
    0xb35dbf821ae4f38b, // x 2^150 ~= 10^45
    0xe0352f62a19e306e, // x 2^153 ~= 10^46
    0x8c213d9da502de45, // x 2^157 ~= 10^47
    0xaf298d050e4395d6, // x 2^160 ~= 10^48
    0xdaf3f04651d47b4c, // x 2^163 ~= 10^49
    0x88d8762bf324cd0f, // x 2^167 ~= 10^50
]

/// 10^0 through 10^55, every power of 10 exact in 128 bits, for `Double`: used whole for those powers, and the first
/// 28 (their high halves) to refine `powersOf10Binary64` for the others.
private let powersOf10Exact128: InlineArray<112, UInt64> = [
    // Low order ... high order
    0x0000000000000000, 0x8000000000000000, // x 2^1 == 10^0 exactly
    0x0000000000000000, 0xa000000000000000, // x 2^4 == 10^1 exactly
    0x0000000000000000, 0xc800000000000000, // x 2^7 == 10^2 exactly
    0x0000000000000000, 0xfa00000000000000, // x 2^10 == 10^3 exactly
    0x0000000000000000, 0x9c40000000000000, // x 2^14 == 10^4 exactly
    0x0000000000000000, 0xc350000000000000, // x 2^17 == 10^5 exactly
    0x0000000000000000, 0xf424000000000000, // x 2^20 == 10^6 exactly
    0x0000000000000000, 0x9896800000000000, // x 2^24 == 10^7 exactly
    0x0000000000000000, 0xbebc200000000000, // x 2^27 == 10^8 exactly
    0x0000000000000000, 0xee6b280000000000, // x 2^30 == 10^9 exactly
    0x0000000000000000, 0x9502f90000000000, // x 2^34 == 10^10 exactly
    0x0000000000000000, 0xba43b74000000000, // x 2^37 == 10^11 exactly
    0x0000000000000000, 0xe8d4a51000000000, // x 2^40 == 10^12 exactly
    0x0000000000000000, 0x9184e72a00000000, // x 2^44 == 10^13 exactly
    0x0000000000000000, 0xb5e620f480000000, // x 2^47 == 10^14 exactly
    0x0000000000000000, 0xe35fa931a0000000, // x 2^50 == 10^15 exactly
    0x0000000000000000, 0x8e1bc9bf04000000, // x 2^54 == 10^16 exactly
    0x0000000000000000, 0xb1a2bc2ec5000000, // x 2^57 == 10^17 exactly
    0x0000000000000000, 0xde0b6b3a76400000, // x 2^60 == 10^18 exactly
    0x0000000000000000, 0x8ac7230489e80000, // x 2^64 == 10^19 exactly
    0x0000000000000000, 0xad78ebc5ac620000, // x 2^67 == 10^20 exactly
    0x0000000000000000, 0xd8d726b7177a8000, // x 2^70 == 10^21 exactly
    0x0000000000000000, 0x878678326eac9000, // x 2^74 == 10^22 exactly
    0x0000000000000000, 0xa968163f0a57b400, // x 2^77 == 10^23 exactly
    0x0000000000000000, 0xd3c21bcecceda100, // x 2^80 == 10^24 exactly
    0x0000000000000000, 0x84595161401484a0, // x 2^84 == 10^25 exactly
    0x0000000000000000, 0xa56fa5b99019a5c8, // x 2^87 == 10^26 exactly
    0x0000000000000000, 0xcecb8f27f4200f3a, // x 2^90 == 10^27 exactly
    0x4000000000000000, 0x813f3978f8940984, // x 2^94 == 10^28 exactly
    0x5000000000000000, 0xa18f07d736b90be5, // x 2^97 == 10^29 exactly
    0xa400000000000000, 0xc9f2c9cd04674ede, // x 2^100 == 10^30 exactly
    0x4d00000000000000, 0xfc6f7c4045812296, // x 2^103 == 10^31 exactly
    0xf020000000000000, 0x9dc5ada82b70b59d, // x 2^107 == 10^32 exactly
    0x6c28000000000000, 0xc5371912364ce305, // x 2^110 == 10^33 exactly
    0xc732000000000000, 0xf684df56c3e01bc6, // x 2^113 == 10^34 exactly
    0x3c7f400000000000, 0x9a130b963a6c115c, // x 2^117 == 10^35 exactly
    0x4b9f100000000000, 0xc097ce7bc90715b3, // x 2^120 == 10^36 exactly
    0x1e86d40000000000, 0xf0bdc21abb48db20, // x 2^123 == 10^37 exactly
    0x1314448000000000, 0x96769950b50d88f4, // x 2^127 == 10^38 exactly
    0x17d955a000000000, 0xbc143fa4e250eb31, // x 2^130 == 10^39 exactly
    0x5dcfab0800000000, 0xeb194f8e1ae525fd, // x 2^133 == 10^40 exactly
    0x5aa1cae500000000, 0x92efd1b8d0cf37be, // x 2^137 == 10^41 exactly
    0xf14a3d9e40000000, 0xb7abc627050305ad, // x 2^140 == 10^42 exactly
    0x6d9ccd05d0000000, 0xe596b7b0c643c719, // x 2^143 == 10^43 exactly
    0xe4820023a2000000, 0x8f7e32ce7bea5c6f, // x 2^147 == 10^44 exactly
    0xdda2802c8a800000, 0xb35dbf821ae4f38b, // x 2^150 == 10^45 exactly
    0xd50b2037ad200000, 0xe0352f62a19e306e, // x 2^153 == 10^46 exactly
    0x4526f422cc340000, 0x8c213d9da502de45, // x 2^157 == 10^47 exactly
    0x9670b12b7f410000, 0xaf298d050e4395d6, // x 2^160 == 10^48 exactly
    0x3c0cdd765f114000, 0xdaf3f04651d47b4c, // x 2^163 == 10^49 exactly
    0xa5880a69fb6ac800, 0x88d8762bf324cd0f, // x 2^167 == 10^50 exactly
    0x8eea0d047a457a00, 0xab0e93b6efee0053, // x 2^170 == 10^51 exactly
    0x72a4904598d6d880, 0xd5d238a4abe98068, // x 2^173 == 10^52 exactly
    0x47a6da2b7f864750, 0x85a36366eb71f041, // x 2^177 == 10^53 exactly
    0x999090b65f67d924, 0xa70c3c40a64e6c51, // x 2^180 == 10^54 exactly
    0xfff4b4e3f741cf6d, 0xd0cf4b50cfe20765, // x 2^183 == 10^55 exactly
]

/// Every 28th power of 10 across the range of `Double`, 10^-400 through 10^384. Multiplied by a 64-bit exact power
/// of 10 from `powersOf10Exact128`, they give a 128-bit lower bound for any power of 10 in that range, with a table
/// an eighth the size of the full one published algorithms use.
private let powersOf10Binary64: InlineArray<58, UInt64> = [
    // low-order half, high-order half
    0x3931b850df08e738, 0x95fe7e07c91efafa, // x 2^-1328 ~= 10^-400
    0xba954f8e758fecb3, 0x9774919ef68662a3, // x 2^-1235 ~= 10^-372
    0x9028bed2939a635c, 0x98ee4a22ecf3188b, // x 2^-1142 ~= 10^-344
    0x47b233c92125366e, 0x9a6bb0aa55653b2d, // x 2^-1049 ~= 10^-316
    0x4ee367f9430aec32, 0x9becce62836ac577, // x 2^-956 ~= 10^-288
    0x6f773fc3603db4a9, 0x9d71ac8fada6c9b5, // x 2^-863 ~= 10^-260
    0xc47bc5014a1a6daf, 0x9efa548d26e5a6e1, // x 2^-770 ~= 10^-232
    0x80e8a40eccd228a4, 0xa086cfcd97bf97f3, // x 2^-677 ~= 10^-204
    0xb8ada00e5a506a7c, 0xa21727db38cb002f, // x 2^-584 ~= 10^-176
    0xc13e60d0d2e0ebba, 0xa3ab66580d5fdaf5, // x 2^-491 ~= 10^-148
    0xc2974eb4ee658828, 0xa54394fe1eedb8fe, // x 2^-398 ~= 10^-120
    0xcb4ccd500f6bb952, 0xa6dfbd9fb8e5b88e, // x 2^-305 ~= 10^-92
    0x3f2398d747b36224, 0xa87fea27a539e9a5, // x 2^-212 ~= 10^-64
    0xdde50bd1d5d0b9e9, 0xaa242499697392d2, // x 2^-119 ~= 10^-36
    0xfdc20d2b36ba7c3d, 0xabcc77118461cefc, // x 2^-26 ~= 10^-8
    0x0000000000000000, 0xad78ebc5ac620000, // x 2^67 == 10^20 exactly
    0x9670b12b7f410000, 0xaf298d050e4395d6, // x 2^160 == 10^48 exactly
    0x3b25a55f43294bcb, 0xb0de65388cc8ada8, // x 2^253 ~= 10^76
    0x58edec91ec2cb657, 0xb2977ee300c50fe7, // x 2^346 ~= 10^104
    0x29babe4598c311fb, 0xb454e4a179dd1877, // x 2^439 ~= 10^132
    0x577b986b314d6009, 0xb616a12b7fe617aa, // x 2^532 ~= 10^160
    0x0c11ed6d538aeb2f, 0xb7dcbf5354e9bece, // x 2^625 ~= 10^188
    0x6d953e2bd7173692, 0xb9a74a0637ce2ee1, // x 2^718 ~= 10^216
    0x9d6d1ad41abe37f1, 0xbb764c4ca7a4440f, // x 2^811 ~= 10^244
    0x4b2d8644d8a74e18, 0xbd49d14aa79dbc82, // x 2^904 ~= 10^272
    0xe0470a63e6bd56c3, 0xbf21e44003acdd2c, // x 2^997 ~= 10^300
    0x505f522e53053ff2, 0xc0fe908895cf3b44, // x 2^1090 ~= 10^328
    0xcca845ab2beafa9a, 0xc2dfe19c8c055535, // x 2^1183 ~= 10^356
    0x1027fff56784f444, 0xc4c5e310aef8aa17, // x 2^1276 ~= 10^384
]
