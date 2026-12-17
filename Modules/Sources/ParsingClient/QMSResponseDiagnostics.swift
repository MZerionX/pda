//
//  QMSResponseDiagnostics.swift
//  ParsingClient
//
//  Created by Ilia Lubianoi on 17.12.2026.
//

import Foundation

/// Human-readable description of an unexpected QMS payload, meant for logging when parsing fails.
public struct QMSResponseDiagnostics: CustomStringConvertible, Sendable {

    public let payloadLength: Int
    public let elementCount: Int?
    public let summary: String

    public var description: String {
        let elements = elementCount.map(String.init) ?? "n/a"
        return "length=\(payloadLength) chars, elements=\(elements), fields: \(summary)"
    }

    public static func make(from string: String, fieldLimit: Int = 24, previewLimit: Int = 400) -> QMSResponseDiagnostics {
        var elementCount: Int?
        var summary: String

        if let object = try? JSONSerialization.jsonObject(with: Data(string.utf8)) {
            if let array = object as? [Any] {
                elementCount = array.count
                summary = array.prefix(fieldLimit).enumerated().map { index, element in
                    "[\(index)] \(describe(element))"
                }.joined(separator: ", ")
                if array.count > fieldLimit {
                    summary += ", ... \(array.count - fieldLimit) more"
                }
            } else {
                summary = "not an array: \(type(of: object))"
            }
        } else {
            summary = "not JSON: \(String(string.prefix(previewLimit)).debugDescription)"
        }

        return QMSResponseDiagnostics(payloadLength: string.count, elementCount: elementCount, summary: summary)
    }

    private static func describe(_ value: Any) -> String {
        switch value {
        case let value as [Any]:
            return "Array(\(value.count))"
        case let value as [String: Any]:
            return "Object(\(value.count))"
        case let value as String:
            return "String(\(String(value.prefix(80)).debugDescription))"
        case let value as NSNumber:
            return "Number(\(value))"
        case is NSNull:
            return "null"
        default:
            return String(describing: type(of: value))
        }
    }
}
