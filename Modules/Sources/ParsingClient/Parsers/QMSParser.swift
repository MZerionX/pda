//
//  QMSParser.swift
//  ForPDA
//
//  Created by Ilia Lubianoi on 17.11.2024.
//

import Foundation
import Models

public struct QMSChatParser {

    /// A `Dialog.view` response always carries at least 16 top-level fields.
    private static let minimumChatFieldCount = 16
    /// A message entry always carries 5 fields: id, sender, date, text, attachments.
    private static let minimumMessageFieldCount = 5

    public static func parse(from string: String) throws -> QMSChat {
        guard let data = string.data(using: .utf8) else {
            throw ParsingError.failedToCreateDataFromString
        }

        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw ParsingError.failedToSerializeData(error)
        }

        guard let array = object as? [Any] else {
            throw ParsingError.failedToCastDataToAny
        }

        // Guards against a payload that is not a dialog response at all, e.g. a bootstrap
        // or login frame that arrived after the connection was re-established.
        guard array.count >= minimumChatFieldCount else {
            throw ParsingError.failedToCastFields
        }
        guard let rawMessages = array[15] as? [[Any]] else {
            throw ParsingError.failedToCastFields
        }

        return QMSChat(
            id: try int(array, 2),
            creationDate: Date(timeIntervalSince1970: try timeInterval(array, 3)),
            lastMessageDate: Date(timeIntervalSince1970: try timeInterval(array, 4)),
            name: try Self.string(array, 5),
            partnerId: try int(array, 6),
            partnerName: try Self.string(array, 7),
            flag: try int(array, 8),
            avatarUrl: URL(string: try Self.string(array, 9)),
            unknownId1: try int(array, 10),
            totalCount: try int(array, 11),
            unknownId2: try int(array, 12),
            lastMessageId: try int(array, 13),
            unreadCount: try int(array, 14),
            messages: try parseMessages(rawMessages)
        )
    }

    private static func parseMessages(_ array: [[Any]]) throws -> [QMSMessage] {
        return try array.map { message in
            guard message.count >= minimumMessageFieldCount else {
                throw ParsingError.failedToCastFields
            }
            guard let rawAttachments = message[4] as? [[Any]] else {
                throw ParsingError.failedToCastFields
            }
            return QMSMessage(
                id: try int(message, 0),
                senderId: try int(message, 1),
                date: Date(timeIntervalSince1970: try timeInterval(message, 2)),
                text: try string(message, 3),
                attachments: try AttachmentParser.parseAttachment(rawAttachments)
            )
        }
    }

    // MARK: - Field Helpers

    private static func int(_ array: [Any], _ index: Int) throws -> Int {
        if let value = array[index] as? Int { return value }
        if let value = array[index] as? NSNumber { return value.intValue }
        if let value = array[index] as? String, let int = Int(value) { return int }
        throw ParsingError.failedToCastFields
    }

    private static func timeInterval(_ array: [Any], _ index: Int) throws -> TimeInterval {
        if let value = array[index] as? TimeInterval { return value }
        if let value = array[index] as? NSNumber { return value.doubleValue }
        if let value = array[index] as? String, let double = Double(value) { return double }
        throw ParsingError.failedToCastFields
    }

    private static func string(_ array: [Any], _ index: Int) throws -> String {
        if let value = array[index] as? String { return value }
        if let value = array[index] as? NSNumber { return value.stringValue }
        throw ParsingError.failedToCastFields
    }
}
