//
//  GenericView.swift
//  SharedUI
//
//  Created by Ilia Lubianoi on 20.09.2025.
//

import SwiftUI
import SFSafeSymbols

public struct GenericView: View {
    
    // MARK: - Properties
    
    @State private var impactLight = false
    
    @Environment(\.tintColor) private var tintColor
    
    private let systemSymbol: SFSymbol
    private let title: LocalizedStringResource
    private let description: LocalizedStringResource?
    private let actionTitle: LocalizedStringResource?
    private let details: String?
    private let action: (() -> Void)?
    
    // MARK: - Init
    
    public init(
        systemSymbol: SFSymbol,
        title: LocalizedStringResource,
        description: LocalizedStringResource? = nil,
        actionTitle: LocalizedStringResource? = nil,
        details: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.systemSymbol = systemSymbol
        self.title = title
        self.description = description
        self.actionTitle = actionTitle
        self.details = details
        self.action = action
    }
    
    // MARK: - Body
    
    public var body: some View {
        VStack(spacing: 0) {
            Image(systemSymbol: systemSymbol)
                .font(.title)
                .foregroundStyle(tintColor)
                .padding(.bottom, 8)
            
            Text(title)
                .font(.title3)
                .bold()
                .foregroundStyle(Color(.Labels.primary))
                .padding(.bottom, 6)
            
            if let description {
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(Color(.Labels.teritary))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 24)
            }
            
            if let actionTitle {
                Button {
                    impactLight.toggle()
                    action?()
                } label: {
                    Text(actionTitle)
                        .font(.body)
                        .foregroundStyle(tintColor)
                        .padding(.vertical, 4)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.borderedProminent)
                ._sensoryFeedback(.impactLight, trigger: impactLight)
                .tint(tintColor.opacity(0.12))
            }

            if let details {
                Text(details)
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color(.Labels.teritary))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 24)
                    .padding(.horizontal, 16)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Statics
    
    public static func GenericError(details: String? = nil, action: @escaping () -> Void) -> some View {
        GenericView(
            systemSymbol: .exclamationmarkTriangleFill,
            title: LocalizedStringResource("Whoops!", bundle: .module),
            description: LocalizedStringResource("Something went wrong...", bundle: .module),
            actionTitle: LocalizedStringResource("Try again", bundle: .module),
            details: details
        ) {
            action()
        }
    }
}
// MARK: - Previews

#Preview {
    GenericView(
        systemSymbol: .exclamationmarkTriangleFill,
        title: "Couldn't load",
        description: "Try again later",
        actionTitle: "Try again"
    )
    .environment(\.tintColor, Color(.Theme.primary))
}
