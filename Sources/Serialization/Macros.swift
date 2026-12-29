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

/// Experimental macro that synthesizes `CommonSerializable` conformance.
@attached(extension, conformances: CommonSerializable, names: named(Fields), named(CommonFields), named(serialize))
public macro CommonSerializable() = #externalMacro(module: "SerializationMacros", type: "CommonSerializableMacro")

/// Experimental macro that synthesizes `CommonDeserializable` conformance.
@attached(extension, conformances: CommonDeserializable, names: named(Fields), named(CommonFields), named(deserialize))
@attached(member, names: named(deserialize))
public macro CommonDeserializable() = #externalMacro(module: "SerializationMacros", type: "CommonDeserializableMacro")

/// Experimental per-property marker macro for overriding the serialized key.
@attached(peer)
public macro SerializedName(_ name: String) = #externalMacro(module: "SerializationMacros", type: "SerializedNameMacro")

/// Experimental per-property marker macro for supplying a default deserialization value.
@attached(peer)
public macro DeserializationDefault<T>(_ value: T) = #externalMacro(module: "SerializationMacros", type: "DeserializationDefaultMacro")

/// Experimental per-property marker macro for accepting alternate deserialization keys.
@attached(peer)
public macro DeserializationAlias(_ names: String...) = #externalMacro(module: "SerializationMacros", type: "DeserializationAliasMacro")

/// Experimental per-property marker macro for enabling the property to have a non-default serializable representation.
///
/// Overrides the deserialization strategy for a property whose `@SerializeBy` strategy should not be used
/// in both directions. This should rarely be needed.
@attached(peer)
public macro DeserializeBy<S: CommonDeserializationStrategy>(_ strategy: S) = #externalMacro(module: "SerializationMacros", type: "DeserializeByMacro")

/// Experimental per-property marker macro for enabling the property to have a non-default serializable representation.
///
/// On a type that is both serializable and deserializable, the strategy is used in both directions
/// unless `@DeserializeBy` supplies a different one for deserialization.
@attached(peer)
public macro SerializeBy<S: CommonSerializationStrategy>(_ strategy: S) = #externalMacro(module: "SerializationMacros", type: "SerializeByMacro")

@attached(peer)
public macro DeserializeBy(_ strategy: SerializationStrategySyntax) = #externalMacro(module: "SerializationMacros", type: "DeserializeByMacro")
@attached(peer)
public macro SerializeBy(_ strategy: SerializationStrategySyntax) = #externalMacro(module: "SerializationMacros", type: "SerializeByMacro")
