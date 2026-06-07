//
//  FinSpacing.swift
//  FinVault
//
//  Strict 8-pt rhythm — see Documentation/04-SwiftUI/design-language.md.
//  Screen H-margin = md (16). Inter-card = lg (24). Card inner padding = md (16).
//

import SwiftUI

enum FinSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
}

enum FinRadius {
    static let sm: CGFloat = 10  // chips, small controls
    static let md: CGFloat = 14  // buttons, fields
    static let lg: CGFloat = 20  // cards, sheets (.continuous)
}
