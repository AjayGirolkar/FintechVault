//
//  FinComponents.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

struct FinPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FinTypography.body())
                .foregroundColor(FinColors.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinSpacing.md)
                .background(FinColors.textPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

struct FinSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FinTypography.body())
                .foregroundColor(FinColors.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinSpacing.md)
                .background(FinColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

struct FinSocialButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: FinSpacing.sm) {
                Image(systemName: systemImage)
                Text(title)
                    .font(FinTypography.body())
            }
            .foregroundColor(FinColors.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, FinSpacing.md)
            .background(FinColors.card)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(FinColors.textSecondary.opacity(0.3), lineWidth: 1)
            )
        }
    }
}

struct FinCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(FinSpacing.md)
            .background(FinColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 8)
    }
}

struct FinSectionHeader: View {
    let title: String
    let actionTitle: String?
    let action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(FinTypography.sectionTitle())
                .foregroundColor(FinColors.textPrimary)

            Spacer()

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(FinTypography.caption())
                    .foregroundColor(FinColors.accent)
            }
        }
    }
}

struct FinTextField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        TextField(title, text: $text)
            .font(FinTypography.body())
            .padding(FinSpacing.md)
            .background(FinColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct FinSkeleton: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(FinColors.card)
            .overlay(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.0),
                        Color.white.opacity(0.3),
                        Color.white.opacity(0.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .blendMode(.plusLighter)
            )
            .frame(height: 120)
            .redacted(reason: .placeholder)
    }
}
