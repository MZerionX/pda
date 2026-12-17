//
//  QMSClient.swift
//  ForPDA
//
//  Created by Ilia Lubianoi on 28.11.2025.
//

import APIClient
import Dependencies
import DependenciesMacros
import Foundation
import Models
import PDAPI
import ParsingClient

/// Sends a QMS command and retries when the answer does not match the expected shape.
///
/// The first frame that arrives after a request is not always the response to it: a
/// bootstrap or sync frame can land in between, and then the payload is short and
/// unrelated (for example `[68769,3]` instead of a dialog list). Repeating the request
/// is cheap and skips such a frame.
private func loadQMSResponse<T>(
    request: String,
    attempts: Int = 3,
    send: () async throws -> String,
    parse: (String) async throws -> T
) async throws -> T {
    var attempt = 1
    while true {
        let response = try await send()
        do {
            return try await parse(response)
        } catch {
            let failure = QMSLoadFailure(
                request: attempts > 1 ? "\(request) (attempt \(attempt)/\(attempts))" : request,
                payload: .make(from: response),
                reason: String(describing: error)
            )
            print("[QMS] \(failure.errorDescription ?? "")")
            if attempt >= attempts { throw failure }
            attempt += 1
            try? await Task.sleep(for: .milliseconds(300))
        }
    }
}

/// Thrown when a QMS response does not match the expected shape.
/// Carries everything needed to tell a foreign frame from a server-side answer.
public struct QMSLoadFailure: Error, LocalizedError, Sendable {

    public let request: String
    public let payload: QMSResponseDiagnostics
    public let reason: String

    public var errorDescription: String? {
        "request: \(request); reason: \(reason); payload: \(payload.description)"
    }
}

@DependencyClient
public struct QMSClient: Sendable {
    public var loadChatList: @Sendable () async throws -> QMSList
    public var loadUser: @Sendable (_ id: Int) async throws -> QMSUser
    public var loadChat: @Sendable (_ id: Int, _ lastMessageId: Int, _ offset: Int) async throws -> QMSChat
    public var createChat: @Sendable (_ opponentId: Int, _ title: String, _ message: String) async throws -> String
    public var deleteAllChats: @Sendable (_ userId: Int) async throws -> String
    public var deleteChat: @Sendable (_ chatId: Int) async throws -> String
    public var sendMessage: @Sendable (_ chatId: Int, _ message: String, _ attachments: [Int]) async throws -> Void
    public var pushEvent: @Sendable (_ opponentId: Int, _ dialogId: Int, _ statusCode: Int) async throws -> Void
    public var deleteMessage: @Sendable (_ chatId: Int, _ messageId: Int, _ forAll: Bool) async throws -> String
    public var blacklist: @Sendable () async throws -> String
    public var addToBlacklist: @Sendable (_ id: Int, _ add: Bool) async throws -> String
}

extension QMSClient: DependencyKey {
    
    private static var api: API {
        return APIClient.api
    }
    
    // MARK: - Live Value
    
    public static var liveValue: QMSClient {
        @Dependency(\.parsingClient) var parser
        
        return QMSClient(
            loadChatList: {
                try await loadQMSResponse(
                    request: "list",
                    send: { try await api.send(QMSCommand.list) },
                    parse: { try await parser.parseQmsList($0) }
                )
            },
            
            loadUser: { id in
                try await loadQMSResponse(
                    request: "info(id: \(id))",
                    send: { try await api.send(QMSCommand.info(id: id)) },
                    parse: { try await parser.parseQmsUser($0) }
                )
            },
            
            loadChat: { id, lastMessageId, offset in
                try await loadQMSResponse(
                    request: "Dialog.view(id: \(id), messageId: \(lastMessageId), offset: \(offset))",
                    send: {
                        try await api.send(QMSCommand.Dialog.view(id: id, messageId: lastMessageId, offset: offset))
                    },
                    parse: { try await parser.parseQmsChat($0) }
                )
            },
            
            createChat: { opponentId, title, message in
                let response = try await api.send(QMSCommand.Dialog.create(title: title, message: message, opponentId: opponentId))
                return response
            },
            
            deleteAllChats: { userId in
                let response = try await api.send(QMSCommand.delete(dialogId: 0, messageId: userId, forAll: false))
                return response
            },
            
            deleteChat: { chatId in
                let response = try await api.send(QMSCommand.delete(dialogId: chatId, messageId: 0, forAll: false))
                return response
            },
            
            sendMessage: { chatId, message, attachments in
                let _ = try await api.send(
                    QMSCommand.Message.send(message: message, dialogId: chatId, attaches: attachments)
                )
            },
            
            pushEvent: { opponentId, dialogId, statusCode in
                let _ = try await api.send(
                    QMSCommand.pushEvent(opponentId: opponentId, dialogId: dialogId, statusCode: statusCode)
                )
            },
            
            deleteMessage: { chatId, messageId, forAll in
                let response = try await api.send(QMSCommand.delete(dialogId: chatId, messageId: messageId, forAll: forAll))
                return response
            },
            
            blacklist: {
                let response = try await api.send(QMSCommand.blacklist)
                return response
            },
            
            addToBlacklist: { id, add in
                let response = try await api.send(QMSCommand.toBlackList(opponentId: id, add: add))
                return response
            }
        )
    }
    
    // MARK: - Preview Value
    
    public static var previewValue: QMSClient {
        let mock = QMSClientMock()
        
        return QMSClient(
            loadChatList: {
                try await Task.sleep(for: .seconds(2))
                return .mock
            },
            loadUser: { _ in
                try await Task.sleep(for: .seconds(2))
                return .mock
            },
            loadChat: { id, lastMessageId, offset in
                try await Task.sleep(for: .seconds(2))
                return await mock.loadQMSChat()
            },
            createChat: { _, _, _ in
                return ""
            },
            deleteAllChats: { _ in
                return ""
            },
            deleteChat: { _ in
                return ""
            },
            sendMessage: { chatId, message, attachments in
                return try await mock.sendQMSMessage(chatId: chatId, message: message, attachments: attachments)
            },
            pushEvent: { _, _, _ in },
            deleteMessage: { _, _, _ in
                return ""
            },
            blacklist: {
                return ""
            },
            addToBlacklist: { _, _ in
                return ""
            }
        )
    }
    
    // MARK: - Error On Send
    
    public static var errorOnSend: QMSClient {
        let mock = QMSClientMock(retries: 1)
        
        return QMSClient(
            loadChatList: unimplemented(),
            loadUser: unimplemented(),
            loadChat: { id, lastMessageId, offset in
                return await mock.loadQMSChat()
            },
            createChat: unimplemented(),
            deleteAllChats: unimplemented(),
            deleteChat: unimplemented(),
            sendMessage: { chatId, message, attachments in
                return try await mock.sendQMSMessage(chatId: chatId, message: message, attachments: attachments)
            },
            pushEvent: { _, _, _ in },
            deleteMessage: unimplemented(),
            blacklist: unimplemented(),
            addToBlacklist: unimplemented()
        )
    }
}

extension DependencyValues {
    public var qmsClient: QMSClient {
        get { self[QMSClient.self] }
        set { self[QMSClient.self] = newValue }
    }
}
