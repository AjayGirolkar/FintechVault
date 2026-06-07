//
//  FinTypography.swift
//  FinVault
//
//  SF Pro type scale — see Documentation/04-SwiftUI/design-language.md.
//  `.rounded` design is reserved for monetary figures only (use `amount(_:weight:)`).
//  Max 2 weights per screen. Apply `.monospacedDigit()` at call sites that render numbers.
//

import SwiftUI

enum FinTypography {
    static func display() -> Font { .system(size: 44, weight: .bold, design: .rounded) }
    static func largeTitle() -> Font { .system(size: 34, weight: .bold) }
    static func title() -> Font { .system(size: 28, weight: .semibold) }
    static func title2() -> Font { .system(size: 22, weight: .semibold) }
    static func headline() -> Font { .system(size: 17, weight: .semibold) }
    static func body() -> Font { .system(size: 17, weight: .regular) }
    static func subheadline() -> Font { .system(size: 15, weight: .regular) }
    static func footnote() -> Font { .system(size: 13, weight: .regular) }
    static func caption() -> Font { .system(size: 12, weight: .medium) }

    /// Monetary figures only — rounded design. Pair with `.monospacedDigit()`.
    static func amount(_ size: CGFloat = 17, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    // Legacy alias (older call sites)
    static func sectionTitle() -> Font { .system(size: 18, weight: .semibold) }
}
