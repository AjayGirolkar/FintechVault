//
//  FinComponents.swift
//  FinVault
//
//  Design-system primitives — see Documentation/04-SwiftUI/design-language.md.
//  Feature views consume THESE, not raw SwiftUI styling / raw colors / magic padding.
//

import SwiftUI
import Charts

// MARK: - Elevation

/// Single card elevation token. Subtle shadow in light; in dark the hairline border separates.
struct FinCardElevation: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.shadow(color: Color.black.opacity(scheme == .dark ? 0 : 0.06), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func finCardElevation() -> some View { modifier(FinCardElevation()) }

    /// Shared Swift Charts styling — clean sparkline look (axes hidden, transparent plot).
    func finChartStyle() -> some View {
        chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartPlotStyle { $0.background(Color.clear) }
    }

    /// Calm scroll reveal: content fades/scales in as it enters the viewport.
    /// No-op when Reduce Motion is on. Works on ScrollView children and List rows.
    @ViewBuilder func finScrollReveal(reduceMotion: Bool) -> some View {
        if reduceMotion {
            self
        } else {
            scrollTransition { content, phase in
                content
                    .opacity(phase.isIdentity ? 1 : 0.6)
                    .scaleEffect(phase.isIdentity ? 1 : 0.97)
            }
        }
    }
}

// MARK: - Buttons

struct FinPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FinTypography.headline())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinSpacing.md)
                .background(FinColors.accent, in: RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous))
        }
    }
}

struct FinSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(FinTypography.headline())
                .foregroundStyle(FinColors.inkPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, FinSpacing.md)
                .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous)
                        .strokeBorder(FinColors.separator, lineWidth: 1)
                )
        }
    }
}

struct FinSocialButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: FinSpacing.xs) {
                Image(systemName: systemImage)
                Text(title).font(FinTypography.body())
            }
            .foregroundStyle(FinColors.inkPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, FinSpacing.md)
            .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous)
                    .strokeBorder(FinColors.separator, lineWidth: 1)
            )
        }
    }
}

// MARK: - Card

struct FinCard<Content: View>: View {
    let padding: CGFloat
    let content: Content

    init(padding: CGFloat = FinSpacing.md, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: FinRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FinRadius.lg, style: .continuous)
                    .strokeBorder(FinColors.separator, lineWidth: 1)
            )
            .finCardElevation()
    }
}

// MARK: - Section header

struct FinSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(FinTypography.title2())
                .foregroundStyle(FinColors.inkPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(FinTypography.caption())
                    .foregroundStyle(FinColors.accent)
            }
        }
    }
}

// MARK: - Money

/// Renders a `Money` value with en_IN formatting, rounded+tabular digits, and muted
/// gain/loss color for `.delta`. Honors the app's `hideAmounts` masking via `masked:`.
struct FinAmountText: View {
    enum Style { case primary, hero, delta }

    let money: Money
    var style: Style = .primary
    var masked: Bool = false

    private static let inLocale = Locale(identifier: "en_IN")

    var body: some View {
        Text(display)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(style == .hero ? 0.6 : 1)
            .contentTransition(.numericText())
            .accessibilityLabel(accessibilityLabel)
    }

    /// VoiceOver reads the masked/sign intent in words — raw glyphs ("₹••••" / "−")
    /// announce as noise otherwise.
    private var accessibilityLabel: Text {
        if masked { return Text("Amount hidden") }
        let base = money.formatted(locale: Self.inLocale).replacingOccurrences(of: "-", with: "")
        if style == .delta { return Text(money.isNegative ? "Down \(base)" : "Up \(base)") }
        return Text(money.formatted(locale: Self.inLocale))
    }

    private var display: String {
        if masked { return "₹••••••" }
        let base = money.formatted(locale: Self.inLocale).replacingOccurrences(of: "-", with: "")
        if style == .delta { return (money.isNegative ? "−" : "+") + base }
        return money.formatted(locale: Self.inLocale)
    }

    private var font: Font {
        switch style {
        case .hero: return FinTypography.display()
        case .primary: return FinTypography.amount(17, weight: .semibold)
        case .delta: return FinTypography.amount(13, weight: .semibold)
        }
    }

    private var color: Color {
        style == .delta ? Color.finSemantic(negative: money.isNegative) : FinColors.inkPrimary
    }
}

/// Muted gain/loss pill with arrow + percent. Replaces ad-hoc inline delta pills.
struct FinDeltaPill: View {
    let delta: Money
    let percent: Double
    var masked: Bool = false

    var body: some View {
        let isNeg = delta.isNegative
        let tint = Color.finSemantic(negative: isNeg)
        let amount = masked ? "₹••••••"
            : delta.formatted(locale: Locale(identifier: "en_IN")).replacingOccurrences(of: "-", with: "")
        let pct = String(format: "%.1f%%", abs(percent))

        HStack(spacing: FinSpacing.xxs) {
            Image(systemName: isNeg ? "arrow.down.right" : "arrow.up.right")
                .font(.system(size: 10, weight: .bold))
            Text("\(amount) · \(pct)")
                .font(FinTypography.amount(12, weight: .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(tint)
        .padding(.horizontal, FinSpacing.sm)
        .padding(.vertical, FinSpacing.xxs)
        .background(tint.opacity(0.12), in: Capsule())
        // Collapse arrow-icon + "·" separator into one spoken phrase.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(isNeg ? "Down \(amount), \(pct)" : "Up \(amount), \(pct)"))
    }
}

// MARK: - Empty state

struct FinEmptyState: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: FinSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(FinColors.inkTertiary)
            VStack(spacing: FinSpacing.xs) {
                Text(title)
                    .font(FinTypography.title2())
                    .foregroundStyle(FinColors.inkPrimary)
                Text(message)
                    .font(FinTypography.subheadline())
                    .foregroundStyle(FinColors.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(FinTypography.headline())
                    .foregroundStyle(FinColors.accent)
                    .padding(.top, FinSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(FinSpacing.xl)
    }
}

// MARK: - Inputs / loading

struct FinTextField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        TextField(title, text: $text)
            .font(FinTypography.body())
            .padding(FinSpacing.md)
            .background(FinColors.surfaceElevated, in: RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FinRadius.md, style: .continuous)
                    .strokeBorder(FinColors.separator, lineWidth: 1)
            )
    }
}

struct FinSkeleton: View {
    var height: CGFloat = 120

    var body: some View {
        RoundedRectangle(cornerRadius: FinRadius.lg, style: .continuous)
            .fill(FinColors.surfaceElevated)
            .frame(height: height)
            .redacted(reason: .placeholder)
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Components – Light") {
    FinComponentsPreview().preferredColorScheme(.light)
}

#Preview("Components – Dark") {
    FinComponentsPreview().preferredColorScheme(.dark)
}

private struct FinComponentsPreview: View {
    @State private var text = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FinSpacing.lg) {
                FinSectionHeader(title: "Amounts", actionTitle: "See all", action: {})
                FinCard {
                    VStack(alignment: .leading, spacing: FinSpacing.sm) {
                        FinAmountText(money: Money(amount: 655_000), style: .hero)
                        HStack(spacing: FinSpacing.sm) {
                            FinDeltaPill(delta: Money(amount: 12_400), percent: 1.9)
                            FinDeltaPill(delta: Money(amount: -3_200), percent: -0.5)
                        }
                    }
                }

                FinSectionHeader(title: "Buttons")
                VStack(spacing: FinSpacing.sm) {
                    FinPrimaryButton(title: "Send money", action: {})
                    FinSecondaryButton(title: "Cancel", action: {})
                    FinSocialButton(title: "Continue with Apple", systemImage: "applelogo", action: {})
                }

                FinTextField(title: "Enter amount", text: $text)

                FinEmptyState(
                    icon: "tray",
                    title: "No transactions yet",
                    message: "When you send or receive money, it shows up here.",
                    actionTitle: "Make a transfer",
                    action: {}
                )

                FinSkeleton()
            }
            .padding(FinSpacing.md)
        }
        .background(FinColors.surface)
    }
}
#endif
