//
//  FinColors.swift
//  FinVault
//
//  Semantic color tokens — see Documentation/04-SwiftUI/design-language.md.
//  Backed by asset-catalog color sets (Light + Dark) so appearance is designer-controlled.
//  One accent. Muted gain/loss used ONLY on numbers, deltas, and status dots — never as fills.
//

import SwiftUI

enum FinColors {
    // MARK: Ink (foreground / text)
    static let inkPrimary = Color("FinInkPrimary")
    static let inkSecondary = Color("FinInkSecondary")
    static let inkTertiary = Color("FinInkTertiary")

    // MARK: Surfaces
    static let surface = Color("FinSurface")              // screen background (grouped)
    static let surfaceElevated = Color("FinSurfaceElevated") // cards, sheets, raised content
    static let separator = Color.primary.opacity(0.10)    // hairlines, dividers, card borders

    // MARK: Accent (single brand color)
    static let accent = Color("FinAccent")
    static let accentSoft = Color("FinAccent").opacity(0.12)

    // MARK: Semantic (muted — numbers / deltas / status only)
    static let gain = Color("FinGain")
    static let loss = Color("FinLoss")
    static let warning = Color("FinWarning")

    // MARK: Legacy aliases (older call sites compile during migration)
    static let background = surface
    static let card = surfaceElevated
    static let textPrimary = inkPrimary
    static let textSecondary = inkSecondary
    static let success = gain
    static let danger = loss
}

extension Color {
    /// Muted gain/loss tint for a signed value. Use on amount text only, never as a fill.
    static func finSemantic(negative: Bool) -> Color { negative ? FinColors.loss : FinColors.gain }
}
