//
//  FinTypography.swift
//  ReferenceiOSProject
//
//  Created by Ajay Girolkar on 02/10/26.
//

import SwiftUI

enum FinTypography {
    static func title() -> Font {
        .system(size: 28, weight: .semibold, design: .rounded)
    }

    static func sectionTitle() -> Font {
        .system(size: 18, weight: .semibold, design: .rounded)
    }

    static func body() -> Font {
        .system(size: 15, weight: .regular)
    }

    static func caption() -> Font {
        .system(size: 12, weight: .medium)
    }
}
