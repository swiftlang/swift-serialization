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

/// Experimental Serialization macro API.
///
/// The macro spellings in this file are provisional and may evolve with the
/// macro-based serialization design. The per-property marker macros below are
/// especially likely to change as the feature set is refined.
@attached(extension, conformances: JSONSerializable, names: named(Fields), named(JSONFields), named(serialize))
public macro JSONSerializable() = #externalMacro(module: "SerializationMacros", type: "JSONSerializableMacro")

/// Experimental macro that synthesizes `JSONDeserializable` conformance.
@attached(extension, conformances: JSONDeserializable, names: named(Fields), named(JSONFields), named(deserialize))
@attached(member, names: named(deserialize))
public macro JSONDeserializable() = #externalMacro(module: "SerializationMacros", type: "JSONDeserializableMacro")

@attached(peer)
public macro DeserializeBy<S: JSONDeserializationStrategy>(_ strategy: S) = #externalMacro(module: "SerializationMacros", type: "DeserializeByMacro")
@attached(peer)
public macro SerializeBy<S: JSONSerializationStrategy>(_ strategy: S) = #externalMacro(module: "SerializationMacros", type: "SerializeByMacro")
