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


#if canImport(Darwin)
import Darwin
#elseif canImport(Bionic)
import Bionic
#elseif canImport(Glibc)
@preconcurrency import Glibc
#elseif canImport(Musl)
@preconcurrency import Musl
#elseif canImport(ucrt)
import ucrt
#elseif canImport(WASILibc)
@preconcurrency import WASILibc
#endif

import Serialization
import SerializationJSON

extension LanguageCode: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> LanguageCode {
        try deserializer.deserializeString(JSONVisitor())
    }
}

extension IntString: CommonDeserializable {
    struct CommonVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = IntString
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            buffer.span.withUnsafeBytes {
                var end: UnsafeMutablePointer<CChar>? = UnsafeMutablePointer(mutating: $0.baseAddress!.assumingMemoryBound(to: CChar.self) + $0.count)
                return .init(integer: T(strtol($0.baseAddress!, &end, 10)))
            }
        }
    }
    
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(CommonVisitor())
    }
}

extension IntString: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try integer.withDecimalDescriptionSpan { span throws(SerializationError) in
            try serializer.serializeString(UTF8Span(unchecked: span, isKnownASCII: true))
        }
    }
}

extension Twitter: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Twitter {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var statuses: [Status]?
            var search_metadata: SearchMetadata?
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .statuses: statuses = try valueDeserializer.deserialize([Status].self, sizeHint: 0)
                case .search_metadata: search_metadata = try valueDeserializer.deserialize(SearchMetadata.self)
                }
            }
            guard let statuses, let search_metadata else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Twitter(statuses: statuses, search_metadata: search_metadata)
        }
    }
}

extension Twitter: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.statuses, value: statuses)
            try structSerializer.serialize(field: Field.search_metadata, value: search_metadata)
        }
    }
}

extension Twitter.Field: SerializationField {
}

extension Status: CommonDeserializable {
    static func deserialize(from deserializer: inout some Serialization.CommonDeserializer & ~Escapable) throws(DeserializationError) -> Status {
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var metadata: Metadata?
            var created_at: String?
            var id: UInt64?
            var id_str: IntString<LongId>?
            var text: String?
            var source: String?
            var truncated: Bool?
            var in_reply_to_status_id: LongId?
            var in_reply_to_status_id_str: IntString<LongId>?
            var in_reply_to_user_id: ShortId?
            var in_reply_to_user_id_str: IntString<ShortId>?
            var in_reply_to_screen_name: String?
            var user: User?
            var retweeted_status: Status?
            var retweet_count: UInt32?
            var favorite_count: UInt32?
            var entities: StatusEntities?
            var favorited: Bool?
            var retweeted: Bool?
            var possibly_sensitive: Bool?
            var lang: LanguageCode?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .metadata:
                    metadata = try valueDeserializer.deserialize(Metadata.self)
                case .created_at:
                    created_at = try valueDeserializer.deserialize(String.self)
                case .id:
                    id = try valueDeserializer.deserialize(UInt64.self)
                case .id_str:
                    id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
                case .text:
                    text = try valueDeserializer.deserialize(String.self)
                case .source:
                    source = try valueDeserializer.deserialize(String.self)
                case .truncated:
                    truncated = try valueDeserializer.deserialize(Bool.self)
                case .in_reply_to_status_id:
                    in_reply_to_status_id = try valueDeserializer.deserialize(LongId?.self)
                case .in_reply_to_status_id_str:
                    in_reply_to_status_id_str = try valueDeserializer.deserialize(IntString<LongId>?.self)
                case .in_reply_to_user_id:
                    in_reply_to_user_id = try valueDeserializer.deserialize(ShortId?.self)
                case .in_reply_to_user_id_str:
                    in_reply_to_user_id_str = try valueDeserializer.deserialize(IntString<ShortId>?.self)
                case .in_reply_to_screen_name:
                    in_reply_to_screen_name = try valueDeserializer.deserialize(String?.self)
                case .user:
                    user = try valueDeserializer.deserialize(User?.self)
                case .retweeted_status:
                    retweeted_status = try valueDeserializer.deserialize(Status?.self)
                case .retweet_count:
                    retweet_count = try valueDeserializer.deserialize(UInt32.self)
                case .favorite_count:
                    favorite_count = try valueDeserializer.deserialize(UInt32.self)
                case .entities:
                    entities = try valueDeserializer.deserialize(StatusEntities.self)
                case .favorited:
                    favorited = try valueDeserializer.deserialize(Bool.self)
                case .retweeted:
                    retweeted = try valueDeserializer.deserialize(Bool.self)
                case .possibly_sensitive:
                    possibly_sensitive = try valueDeserializer.deserialize(Bool?.self)
                case .lang:
                    lang = try valueDeserializer.deserialize(LanguageCode.self)
                default:
                    //                        print("Unknown key: \(key)")
                    break
                }
            }
            guard let id, let id_str, let lang, let text, let source, let metadata, let user, let created_at, let retweet_count, let favorite_count, let entities, let truncated, let favorited, let retweeted else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Status(metadata: metadata, created_at: created_at, id: id, id_str: id_str, text: text, source: source, truncated: truncated, in_reply_to_status_id: in_reply_to_status_id, in_reply_to_status_id_str: in_reply_to_status_id_str, in_reply_to_user_id: in_reply_to_user_id, in_reply_to_user_id_str: in_reply_to_user_id_str, in_reply_to_screen_name: in_reply_to_screen_name, user: user, retweeted_status: retweeted_status, retweet_count: retweet_count, favorite_count: favorite_count, entities: entities, favorited: favorited, retweeted: retweeted, possibly_sensitive: possibly_sensitive, lang: lang)
        }
    }
}

extension Status.Field: SerializationField {
}

extension Status: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 21) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.metadata, value: metadata)
            try structSerializer.serialize(field: Field.created_at, value: created_at)
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.id_str, value: id_str)
            try structSerializer.serialize(field: Field.text, value: text)
            try structSerializer.serialize(field: Field.source, value: source)
            try structSerializer.serialize(field: Field.truncated, value: truncated)
            try structSerializer.serialize(field: Field.in_reply_to_status_id, value: in_reply_to_status_id)
            try structSerializer.serialize(field: Field.in_reply_to_status_id_str, value: in_reply_to_status_id_str)
            try structSerializer.serialize(field: Field.in_reply_to_user_id, value: in_reply_to_user_id)
            try structSerializer.serialize(field: Field.in_reply_to_user_id_str, value: in_reply_to_user_id_str)
            try structSerializer.serialize(field: Field.in_reply_to_screen_name, value: in_reply_to_screen_name)
            try structSerializer.serialize(field: Field.user, value: user)
            try structSerializer.serialize(field: Field.retweeted_status, value: retweeted_status)
            try structSerializer.serialize(field: Field.retweet_count, value: retweet_count)
            try structSerializer.serialize(field: Field.favorite_count, value: favorite_count)
            try structSerializer.serialize(field: Field.entities, value: entities)
            try structSerializer.serialize(field: Field.favorited, value: favorited)
            try structSerializer.serialize(field: Field.retweeted, value: retweeted)
            try structSerializer.serialize(field: Field.possibly_sensitive, value: possibly_sensitive)
            try structSerializer.serialize(field: Field.lang, value: lang)
        }
    }
}

extension Metadata: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var result_type: ResultType?
            var iso_language_code: LanguageCode?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .result_type: result_type = try valueDeserializer.deserialize(ResultType.self)
                case .iso_language_code: iso_language_code = try valueDeserializer.deserialize(LanguageCode.self)
                default: break
                }
            }
            guard let result_type, let iso_language_code else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Metadata(result_type: result_type, iso_language_code: iso_language_code)
        }
    }
}

extension Metadata.Field: SerializationField {
}

extension Metadata: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.result_type, value: result_type)
            try structSerializer.serialize(field: Field.iso_language_code, value: iso_language_code)
        }
    }
}

extension User: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var id: ShortId?
            var id_str: IntString<ShortId>?
            var name: String?
            var screen_name: String?
            var location: String?
            var description: String?
            var url: String?
            var entities: UserEntities?
            var protected: Bool?
            var followers_count: UInt32?
            var friends_count: UInt32?
            var listed_count: UInt32?
            var created_at: String?
            var favourites_count: UInt32?
            var utc_offset: Int32?
            var time_zone: String?
            var geo_enabled: Bool?
            var verified: Bool?
            var statuses_count: UInt32?
            var lang: LanguageCode?
            var contributors_enabled: Bool?
            var is_translator: Bool?
            var is_translation_enabled: Bool?
            var profile_background_color: Color?
            var profile_background_image_url: String?
            var profile_background_image_url_https: String?
            var profile_background_tile: Bool?
            var profile_image_url: String?
            var profile_image_url_https: String?
            var profile_banner_url: String?
            var profile_link_color: Color?
            var profile_sidebar_border_color: Color?
            var profile_sidebar_fill_color: Color?
            var profile_text_color: Color?
            var profile_use_background_image: Bool?
            var default_profile: Bool?
            var default_profile_image: Bool?
            var following: Bool?
            var follow_request_sent: Bool?
            var notifications: Bool?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .id: id = try valueDeserializer.deserialize(ShortId.self)
                case .id_str: id_str = try valueDeserializer.deserialize(IntString<ShortId>.self)
                case .name: name = try valueDeserializer.deserialize(String.self)
                case .screen_name: screen_name = try valueDeserializer.deserialize(String.self)
                case .location: location = try valueDeserializer.deserialize(String.self)
                case .description: description = try valueDeserializer.deserialize(String.self)
                case .url: url = try valueDeserializer.deserialize(String?.self)
                case .entities: entities = try valueDeserializer.deserialize(UserEntities.self)
                case .protected: protected = try valueDeserializer.deserialize(Bool.self)
                case .followers_count: followers_count = try valueDeserializer.deserialize(UInt32.self)
                case .friends_count: friends_count = try valueDeserializer.deserialize(UInt32.self)
                case .listed_count: listed_count = try valueDeserializer.deserialize(UInt32.self)
                case .created_at: created_at = try valueDeserializer.deserialize(String.self)
                case .favourites_count: favourites_count = try valueDeserializer.deserialize(UInt32.self)
                case .utc_offset: utc_offset = try valueDeserializer.deserialize(Int32?.self)
                case .time_zone: time_zone = try valueDeserializer.deserialize(String?.self)
                case .geo_enabled: geo_enabled = try valueDeserializer.deserialize(Bool.self)
                case .verified: verified = try valueDeserializer.deserialize(Bool.self)
                case .statuses_count: statuses_count = try valueDeserializer.deserialize(UInt32.self)
                case .lang: lang = try valueDeserializer.deserialize(LanguageCode.self)
                case .contributors_enabled: contributors_enabled = try valueDeserializer.deserialize(Bool.self)
                case .is_translator: is_translator = try valueDeserializer.deserialize(Bool.self)
                case .is_translation_enabled: is_translation_enabled = try valueDeserializer.deserialize(Bool.self)
                case .profile_background_color: profile_background_color = try valueDeserializer.deserialize(String.self)
                case .profile_background_image_url: profile_background_image_url = try valueDeserializer.deserialize(String.self)
                case .profile_background_image_url_https: profile_background_image_url_https = try valueDeserializer.deserialize(String.self)
                case .profile_background_tile: profile_background_tile = try valueDeserializer.deserialize(Bool.self)
                case .profile_image_url: profile_image_url = try valueDeserializer.deserialize(String?.self)
                case .profile_image_url_https: profile_image_url_https = try valueDeserializer.deserialize(String?.self)
                case .profile_banner_url: profile_banner_url = try valueDeserializer.deserialize(String?.self)
                case .profile_link_color: profile_link_color = try valueDeserializer.deserialize(String.self)
                case .profile_sidebar_border_color: profile_sidebar_border_color = try valueDeserializer.deserialize(String.self)
                case .profile_sidebar_fill_color: profile_sidebar_fill_color = try valueDeserializer.deserialize(String.self)
                case .profile_text_color: profile_text_color = try valueDeserializer.deserialize(String.self)
                case .profile_use_background_image: profile_use_background_image = try valueDeserializer.deserialize(Bool.self)
                case .default_profile: default_profile = try valueDeserializer.deserialize(Bool.self)
                case .default_profile_image: default_profile_image = try valueDeserializer.deserialize(Bool.self)
                case .following: following = try valueDeserializer.deserialize(Bool.self)
                case .follow_request_sent: follow_request_sent = try valueDeserializer.deserialize(Bool.self)
                case .notifications: notifications = try valueDeserializer.deserialize(Bool.self)
                default:
                    //                        print("Unknown key: \(key)")
                    break
                }
                
            }
            guard let created_at, let default_profile, let description, let favourites_count, let followers_count, let friends_count, let id, let id_str, let lang, let name, let profile_background_color, let profile_background_image_url, let profile_use_background_image, let screen_name, let statuses_count, let verified, let entities, let protected, let listed_count, let contributors_enabled, let profile_link_color, let profile_background_image_url_https, let default_profile_image, let follow_request_sent, let notifications, let following, let profile_text_color, let profile_sidebar_fill_color, let profile_sidebar_border_color, let profile_image_url_https, let profile_background_tile, let profile_image_url, let is_translation_enabled, let is_translator, let geo_enabled, let location else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return User(id: id, id_str: id_str, name: name, screen_name: screen_name, location: location, description: description, url: url, entities: entities, protected: protected, followers_count: followers_count, friends_count: friends_count, listed_count: listed_count, created_at: created_at, favourites_count: favourites_count, utc_offset: utc_offset, time_zone: time_zone, geo_enabled: geo_enabled, verified: verified, statuses_count: statuses_count, lang: lang, contributors_enabled: contributors_enabled, is_translator: is_translator, is_translation_enabled: is_translation_enabled, profile_background_color: profile_background_color, profile_background_image_url: profile_background_image_url, profile_background_image_url_https: profile_background_image_url_https, profile_background_tile: profile_background_tile, profile_image_url: profile_image_url, profile_image_url_https: profile_image_url_https, profile_banner_url: profile_banner_url, profile_link_color: profile_link_color, profile_sidebar_border_color: profile_sidebar_border_color, profile_sidebar_fill_color: profile_sidebar_fill_color, profile_text_color: profile_text_color, profile_use_background_image: profile_use_background_image, default_profile: default_profile, default_profile_image: default_profile_image, following: following, follow_request_sent: follow_request_sent, notifications: notifications)
        }
        
    }
}

extension User.Field: SerializationField {
}

extension User: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 40) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.id_str, value: id_str)
            try structSerializer.serialize(field: Field.name, value: name)
            try structSerializer.serialize(field: Field.screen_name, value: screen_name)
            try structSerializer.serialize(field: Field.location, value: location)
            try structSerializer.serialize(field: Field.description, value: description)
            try structSerializer.serialize(field: Field.url, value: url)
            try structSerializer.serialize(field: Field.entities, value: entities)
            try structSerializer.serialize(field: Field.protected, value: protected)
            try structSerializer.serialize(field: Field.followers_count, value: followers_count)
            try structSerializer.serialize(field: Field.friends_count, value: friends_count)
            try structSerializer.serialize(field: Field.listed_count, value: listed_count)
            try structSerializer.serialize(field: Field.created_at, value: created_at)
            try structSerializer.serialize(field: Field.favourites_count, value: favourites_count)
            try structSerializer.serialize(field: Field.utc_offset, value: utc_offset)
            try structSerializer.serialize(field: Field.time_zone, value: time_zone)
            try structSerializer.serialize(field: Field.geo_enabled, value: geo_enabled)
            try structSerializer.serialize(field: Field.verified, value: verified)
            try structSerializer.serialize(field: Field.statuses_count, value: statuses_count)
            try structSerializer.serialize(field: Field.lang, value: lang)
            try structSerializer.serialize(field: Field.contributors_enabled, value: contributors_enabled)
            try structSerializer.serialize(field: Field.is_translator, value: is_translator)
            try structSerializer.serialize(field: Field.is_translation_enabled, value: is_translation_enabled)
            try structSerializer.serialize(field: Field.profile_background_color, value: profile_background_color)
            try structSerializer.serialize(field: Field.profile_background_image_url, value: profile_background_image_url)
            try structSerializer.serialize(field: Field.profile_background_image_url_https, value: profile_background_image_url_https)
            try structSerializer.serialize(field: Field.profile_background_tile, value: profile_background_tile)
            try structSerializer.serialize(field: Field.profile_image_url, value: profile_image_url)
            try structSerializer.serialize(field: Field.profile_image_url_https, value: profile_image_url_https)
            try structSerializer.serialize(field: Field.profile_banner_url, value: profile_banner_url)
            try structSerializer.serialize(field: Field.profile_link_color, value: profile_link_color)
            try structSerializer.serialize(field: Field.profile_sidebar_border_color, value: profile_sidebar_border_color)
            try structSerializer.serialize(field: Field.profile_sidebar_fill_color, value: profile_sidebar_fill_color)
            try structSerializer.serialize(field: Field.profile_text_color, value: profile_text_color)
            try structSerializer.serialize(field: Field.profile_use_background_image, value: profile_use_background_image)
            try structSerializer.serialize(field: Field.default_profile, value: default_profile)
            try structSerializer.serialize(field: Field.default_profile_image, value: default_profile_image)
            try structSerializer.serialize(field: Field.following, value: following)
            try structSerializer.serialize(field: Field.follow_request_sent, value: follow_request_sent)
            try structSerializer.serialize(field: Field.notifications, value: notifications)
        }
    }
}

extension UserEntities: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: UserUrl?
            var description: UserEntitiesDescription?

            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .url: urls = try valueDeserializer.deserialize(UserUrl?.self)
                case .description: description = try valueDeserializer.deserialize(UserEntitiesDescription.self)
                }
            }
            guard let description else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return UserEntities(url: urls, description: description)
        }
    }

}

extension UserEntities.Field: SerializationField {
}

extension UserEntities: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.url, value: url)
            try structSerializer.serialize(field: Field.description, value: description)
        }
    }
}

extension UserUrl: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: [Url]?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .urls: urls = try valueDeserializer.deserialize([Url].self)
                default:
                    break
                }
            }
            guard let urls else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return UserUrl(urls: urls)
        }
    }
}

extension UserUrl.Field: SerializationField {
}

extension UserUrl: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.urls, value: urls)
        }
    }
}

extension Url: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var url: String?
            var expanded_url: String?
            var display_url: String?
            var indices: Indices?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .url: url = try valueDeserializer.deserialize(String.self)
                case .expanded_url: expanded_url = try valueDeserializer.deserialize(String.self)
                case .display_url: display_url = try valueDeserializer.deserialize(String.self)
                case .indices: indices = try valueDeserializer.deserialize(Indices.self)
                default:
                    break
                }
            }
            guard let url, let expanded_url, let display_url, let indices else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Url(url: url, expanded_url: expanded_url, display_url: display_url, indices: indices)
        }
    }
}

extension Url.Field: SerializationField {
}

extension Url: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 4) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.url, value: url)
            try structSerializer.serialize(field: Field.expanded_url, value: expanded_url)
            try structSerializer.serialize(field: Field.display_url, value: display_url)
            try structSerializer.serialize(field: Field.indices, value: indices)
        }
    }
}

extension UserEntitiesDescription: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var urls: [Url]?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .urls: urls = try valueDeserializer.deserialize([Url].self)
                default:
                    break
                }
            }
            guard let urls else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return UserEntitiesDescription(urls: urls)
        }
    }
}

extension UserEntitiesDescription.Field: SerializationField {
}

extension UserEntitiesDescription: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 1) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.urls, value: urls)
        }
    }
}

extension StatusEntities: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var hashtags: [Hashtag]?
            var symbols: [String]?
            var urls: [Url]?
            var user_mentions: [UserMention]?
            var media: [Media]?
            
            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .hashtags: hashtags = try valueDeserializer.deserialize([Hashtag].self)
                case .symbols: symbols = try valueDeserializer.deserialize([String].self)
                case .urls: urls = try valueDeserializer.deserialize([Url].self)
                case .user_mentions: user_mentions = try valueDeserializer.deserialize([UserMention].self)
                case .media: media = try valueDeserializer.deserialize([Media]?.self)
                default:
                    break
                }
            }
            guard let hashtags, let symbols, let urls, let user_mentions else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return StatusEntities(hashtags: hashtags, symbols: symbols, urls: urls, user_mentions: user_mentions, media: media)
        }
    }
}

extension StatusEntities.Field: SerializationField {
}

extension StatusEntities: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 5) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.hashtags, value: hashtags)
            try structSerializer.serialize(field: Field.symbols, value: symbols)
            try structSerializer.serialize(field: Field.urls, value: urls)
            try structSerializer.serialize(field: Field.user_mentions, value: user_mentions)
            try structSerializer.serialize(field: Field.media, value: media)
        }
    }
}

extension Hashtag: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var text: String?
            var indices: Indices?

            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .text: text = try valueDeserializer.deserialize(String.self)
                case .indices: indices = try valueDeserializer.deserialize(Indices.self)
                default: break
                }
            }
            guard let text, let indices else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Hashtag(text: text, indices: indices)
        }
    }
}

extension Hashtag.Field: SerializationField {
}

extension Hashtag: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 2) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.text, value: text)
            try structSerializer.serialize(field: Field.indices, value: indices)
        }
    }
}

extension UserMention: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var screen_name: String?
            var name: String?
            var id: ShortId?
            var id_str: IntString<ShortId>?
            var indices: Indices?

            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .screen_name: screen_name = try valueDeserializer.deserialize(String.self)
                case .name: name = try valueDeserializer.deserialize(String.self)
                case .id: id = try valueDeserializer.deserialize(ShortId.self)
                case .id_str: id_str = try valueDeserializer.deserialize(IntString<ShortId>.self)
                case .indices: indices = try valueDeserializer.deserialize(Indices.self)
                default: break
                }
            }
            guard let screen_name, let name, let id, let id_str, let indices else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return UserMention(screen_name: screen_name, name: name, id: id, id_str: id_str, indices: indices)
        }
    }
}

extension UserMention.Field: SerializationField {
}

extension UserMention: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 5) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.screen_name, value: screen_name)
            try structSerializer.serialize(field: Field.name, value: name)
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.id_str, value: id_str)
            try structSerializer.serialize(field: Field.indices, value: indices)
        }
    }
}

extension Media: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var id: LongId?
            var id_str: IntString<LongId>?
            var indices: Indices?
            var media_url: String?
            var media_url_https: String?
            var url: String?
            var display_url: String?
            var expanded_url: String?
            var type: String?
            var sizes: Sizes?
            var source_status_id: LongId?
            var source_status_id_str: IntString<LongId>?

            var field: Field = .unknown
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field {
                case .id: id = try valueDeserializer.deserialize(LongId.self)
                case .id_str: id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
                case .indices: indices = try valueDeserializer.deserialize(Indices.self)
                case .media_url: media_url = try valueDeserializer.deserialize(String.self)
                case .media_url_https: media_url_https = try valueDeserializer.deserialize(String.self)
                case .url: url = try valueDeserializer.deserialize(String.self)
                case .display_url: display_url = try valueDeserializer.deserialize(String.self)
                case .expanded_url: expanded_url = try valueDeserializer.deserialize(String.self)
                case .type: type = try valueDeserializer.deserialize(String.self)
                case .sizes: sizes = try valueDeserializer.deserialize(Sizes.self)
                case .source_status_id: source_status_id = try valueDeserializer.deserialize(LongId?.self)
                case .source_status_id_str: source_status_id_str = try valueDeserializer.deserialize(IntString<LongId>?.self)
                default: break
                }
            }
            guard let id, let id_str, let indices, let media_url, let media_url_https, let url, let display_url, let expanded_url, let type, let sizes else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Media(id: id, id_str: id_str, indices: indices, media_url: media_url, media_url_https: media_url_https, url: url, display_url: display_url, expanded_url: expanded_url, type: type, sizes: sizes, source_status_id: source_status_id, source_status_id_str: source_status_id_str)
        }
    }
}

extension Media.Field: SerializationField {
}

extension Media: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 11) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.id, value: id)
            try structSerializer.serialize(field: Field.id_str, value: id_str)
            try structSerializer.serialize(field: Field.indices, value: indices)
            try structSerializer.serialize(field: Field.media_url, value: media_url)
            try structSerializer.serialize(field: Field.media_url_https, value: media_url_https)
            try structSerializer.serialize(field: Field.url, value: url)
            try structSerializer.serialize(field: Field.display_url, value: display_url)
            try structSerializer.serialize(field: Field.expanded_url, value: expanded_url)
            try structSerializer.serialize(field: Field.type, value: type)
//            try structSerializer.serialize(field: Field.sizes, value: sizes)
            try structSerializer.serialize(field: Field.source_status_id, value: source_status_id)
            try structSerializer.serialize(field: Field.source_status_id_str, value: source_status_id_str)
        }
    }
}

extension SearchMetadata: CommonDeserializable {
    static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var completed_in: Float?
            var max_id: LongId?
            var max_id_str: IntString<LongId>?
            var next_results: String?
            var query: String?
            var refresh_url: String?
            var count: UInt8?
            var since_id: LongId?
            var since_id_str: IntString<LongId>?
            
            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .completed_in: completed_in = try valueDeserializer.deserialize(Float.self)
                case .max_id: max_id = try valueDeserializer.deserialize(LongId.self)
                case .max_id_str: max_id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
                case .next_results: next_results = try valueDeserializer.deserialize(String.self)
                case .query: query = try valueDeserializer.deserialize(String.self)
                case .refresh_url: refresh_url = try valueDeserializer.deserialize(String.self)
                case .count: count = try valueDeserializer.deserialize(UInt8.self)
                case .since_id: since_id = try valueDeserializer.deserialize(LongId.self)
                case .since_id_str: since_id_str = try valueDeserializer.deserialize(IntString<LongId>.self)
                }
            }
            guard let completed_in, let max_id, let max_id_str, let next_results, let query, let refresh_url, let count, let since_id, let since_id_str else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return SearchMetadata(completed_in: completed_in, max_id: max_id, max_id_str: max_id_str, next_results: next_results, query: query, refresh_url: refresh_url, count: count, since_id: since_id, since_id_str: since_id_str)
        }
    }
}

extension SearchMetadata.Field: SerializationField {
}

extension SearchMetadata: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeStructFields(count: 9) { structSerializer throws(SerializationError) in
            try structSerializer.serialize(field: Field.completed_in, value: completed_in)
            try structSerializer.serialize(field: Field.max_id, value: max_id)
            try structSerializer.serialize(field: Field.max_id_str, value: max_id_str)
            try structSerializer.serialize(field: Field.next_results, value: next_results)
            try structSerializer.serialize(field: Field.query, value: query)
            try structSerializer.serialize(field: Field.refresh_url, value: refresh_url)
            try structSerializer.serialize(field: Field.count, value: count)
            try structSerializer.serialize(field: Field.since_id, value: since_id)
            try structSerializer.serialize(field: Field.since_id_str, value: since_id_str)
        }
    }
}

extension ResultType: CommonDeserializable {
    struct CommonVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = ResultType
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            switch DeserializationFieldUTF8SpanRawByteEquivalanceComparator(buffer) {
            case "recent": return .recent
            default: throw DeserializationError.unknownKey(buffer)
            }
        }
    }
    
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(CommonVisitor())
    }
}

extension ResultType: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serialize("recent")
    }
}

extension Indices: CommonSerializable {
    public func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeArray(elementCount: 2) { arraySerializer throws(SerializationError) in
            try arraySerializer.serialize(_0)
            try arraySerializer.serialize(_1)
        }
    }
}

extension Indices: CommonDeserializable {
    public static func deserialize(from deserializer: inout some CommonDeserializer & ~Escapable) throws(DeserializationError) -> Self {
        let arr = try deserializer.deserialize([UInt8].self)
        return .init(_0: arr[0], _1: arr[1])
    }
}

extension Sizes: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        return try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var medium: Size?
            var small: Size?
            var thumb: Size?
            var large: Size?

            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .medium: medium = try valueDeserializer.deserialize(Size.self)
                case .small: small = try valueDeserializer.deserialize(Size.self)
                case .thumb: thumb = try valueDeserializer.deserialize(Size.self)
                case .large: large = try valueDeserializer.deserialize(Size.self)
                }
            }
            guard let medium, let small, let thumb, let large else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Sizes(medium: medium, small: small, thumb: thumb, large: large)
        }
    }
}

extension Sizes: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeDictionary(elementCount: 4) { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(key: "medium") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(medium) }
            try dictSerializer.serialize(key: "small") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(small) }
            try dictSerializer.serialize(key: "thumb") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(thumb) }
            try dictSerializer.serialize(key: "large") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(large) }
        }
    }
}

extension Size: CommonDeserializable {
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeStruct { structDeserializer throws(DeserializationError) in
            var h: UInt64?
            var w: UInt64?
            var resize: Resize?

            var field: Field?
            try structDeserializer.deserializeEachField { keyDeserializer throws(DeserializationError) in
                field = try keyDeserializer.deserialize(Field.self)
            } andValue: { valueDeserializer throws(DeserializationError) in
                switch field! {
                case .h: h = try valueDeserializer.deserialize(UInt64.self)
                case .w: w = try valueDeserializer.deserialize(UInt64.self)
                case .resize: resize = try valueDeserializer.deserialize(Resize.self)
                }
            }
            guard let h, let w, let resize else {
                throw DeserializationError.dataCorrupted(debugDescription: "Missing required fields")
            }
            return Size(h: h, w: w, resize: resize)
        }
    }
}

extension Size: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        try serializer.serializeDictionary(elementCount: 3) { dictSerializer throws(SerializationError) in
            try dictSerializer.serialize(key: "h") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(h) }
            try dictSerializer.serialize(key: "w") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(w) }
            try dictSerializer.serialize(key: "resize") { valueSerializer throws(SerializationError) in try valueSerializer.serialize(resize) }
        }
    }
}

extension Resize: CommonDeserializable {
    struct CommonVisitor: DeserializationStringVisitor {
        typealias DeserializedValue = Resize
        
        func visitUTF8Bytes(_ buffer: UTF8Span) throws(DeserializationError) -> DeserializedValue {
            switch DeserializationFieldUTF8SpanRawByteEquivalanceComparator(buffer) {
            case "fit": .fit
            case "crop": .crop
            default: throw DeserializationError.unknownKey(buffer)
            }
        }
    }
    static func deserialize<D: CommonDeserializer & ~Escapable>(from deserializer: inout D) throws(DeserializationError) -> Self {
        try deserializer.deserializeString(CommonVisitor())
    }
}

extension Resize: CommonSerializable {
    func serialize(to serializer: inout some CommonSerializer & ~Copyable & ~Escapable) throws(SerializationError) {
        switch self {
        case .fit: try serializer.serialize("fit")
        case .crop: try serializer.serialize("crop")
        }
    }
}
