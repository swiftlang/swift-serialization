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

import SwiftSyntax
import SwiftSyntaxMacros
import SwiftDiagnostics

struct CommonSerializationExpansion: SerializationExpansion {
    let type: SerializationExpansionType
    let accessLevel: SerializationDeclarationAccessLevel

    let serializableProtocolName = "CommonSerializable"
    let deserializableProtocolName = "CommonDeserializable"
    let combinedProtocolName = "CommonSerializable, CommonDeserializable"

    let fieldTypeName = "CommonFields"
    let serializableFieldProtocolName = "StaticStringSerializationField"
    let deserializableFieldProtocolName = "StaticStringDeserializationField"
    let combinedFieldProtocolName = "StaticStringSerializationField, StaticStringDeserializationField"

    let deserializerType = "some CommonDeserializer & ~Escapable"
    let structDeserializerType = "some CommonStructDeserializer & ~Escapable"

    let serializerType = "some CommonSerializer & ~Copyable & ~Escapable"

    func withType(_ type: SerializationExpansionType) -> Self { .init(type: type, accessLevel: accessLevel) }
}
