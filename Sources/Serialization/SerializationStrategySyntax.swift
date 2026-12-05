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

/// A type-erased token that stands in for a serialization strategy expression at the
/// `@SerializeBy` / `@DeserializeBy` / `@SerializeBy` attribute site.
///
/// `SerializationStrategySyntax` exists **solely** to work around the lack of attachee
/// type information in attached macros and to provide static member syntax.
/// It mirrors the static members found on the strategy protocols but is
/// non-generic, avoiding the type-inference failures that occur when the
/// compiler tries to resolve generic parameters (like `T` in
/// `LosslessStringSerializationStrategy<T>`) at the attribute site — where no
/// connection to the field type exists.
///
/// ## Example
///
///     @SerializeBy(.losslessStringConversion)
///     let port: UInt16
///
///     @SerializeBy([.pass : .losslessStringConversion])
///     let scores: [String:Int]
///
/// The expression `.losslessStringConversion` resolves as
/// `SerializationStrategySyntax.losslessStringConversion` at the attribute site.
/// The macro then splices the text `.losslessStringConversion()` into the expansion,
/// where it resolves as `LosslessStringSerializationStrategy<UInt16>` against the
/// actual strategy protocol — with the type witness providing inference.
public struct SerializationStrategySyntax: Sendable, Hashable {
    /// This initializer is never actually called at runtime; the macro
    /// intercepts the attribute before evaluation. It exists only so that
    /// static members can return `Self`.
    public init() {}
}

/// Built-in serialization strategy tokens and extension point.
///
/// ## Extending with Custom Strategies
///
/// To add a new serialization strategy that works with `SerializationStrategySyntax`:
///
/// 1. Define a type conforming to `SerializationStrategy` (or `SerializationStrategy` /
///    `DeserializationStrategy`) with a `Value` associated type.
///
/// 2. Add a corresponding static member here on `SerializationStrategySyntax`
///    so the attribute site can resolve it via dot-syntax.
///
/// Each static member here must mirror a real strategy type in the
/// `SerializationStrategy` extensions.
///
/// ### Specially-Treated Strategies
///
/// ``pass`` and ``losslessStringConversion`` are treated specially by the
/// macro: their strategy types are non-generic (or the macro can infer the
/// generic parameter directly from the property type), so the macro splices
/// them *without* parentheses — e.g. `.losslessStringConversion` in the
/// attribute becomes `LosslessStringSerializationStrategy<FieldType>` in the
/// expansion.
///
/// ### Custom Strategies with a Generic `Value` Type
///
/// Every other custom strategy extension whose concrete strategy type
/// includes a generic `Value` parameter **must** use a `static func` (not a
/// `static var`) that accepts and returns `SerializationStrategySyntax`,
/// because property declarations cannot be internally generic. At the
/// expansion site the macro emits the call with parentheses, allowing the
/// real generic strategy type to bind `Value` through type inference.
///
/// ```swift
/// // In SerializationStrategySyntax:
/// public static func clamping<T: Comparable>(
///     _ range: ClosedRange<T>
/// ) -> SerializationStrategySyntax { .init() }
///
/// // The corresponding real strategy:
/// public struct ClampingSerializationStrategy<Value: Comparable>: CommonSerializationStrategy { … }
///
/// // And the matching extension on CommonSerializationStrategy:
/// extension CommonSerializationStrategy {
///     public static func clamping<T: Comparable>(
///         _ range: ClosedRange<T>
///     ) -> ClampingSerializationStrategy<T> where Self == ClampingSerializationStrategy<T> {
///         .init(range)
///     }
/// }
/// ```
extension SerializationStrategySyntax {
    /// Use the value's own serializable or deserializable conformance (identity/passthrough). Synonym for `.passthrough`.
    // TODO: static var `_` would be preferable, a la serde-with package, but it causes AST generation errors in Swift Syntax.
    public static var pass: SerializationStrategySyntax { .init() }
    
    /// Serialize/deserialize a value as a string using `LosslessStringConvertible`.
    public static var losslessStringConversion: SerializationStrategySyntax { .init() }
}

/// Apply an inner strategy element-wise to an array.
extension SerializationStrategySyntax: ExpressibleByArrayLiteral {
    public typealias ArrayLiteralElement = SerializationStrategySyntax
    
    public init(arrayLiteral elements: SerializationStrategySyntax...) {}
}

extension SerializationStrategySyntax: ExpressibleByDictionaryLiteral {
    public typealias Key = SerializationStrategySyntax
    public typealias Value = SerializationStrategySyntax
    
    public init(dictionaryLiteral elements: (SerializationStrategySyntax, SerializationStrategySyntax)...) {}
}
