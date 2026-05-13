//
//  RPTheme.swift
//  RedPulse
//
//  Created on 2026/05/12.
//  Copyright © 2026 RedPulse. All rights reserved.
//
//  RedPulse 设计系统（Design System）。
//  统一定义品牌色彩、圆角、间距、阴影等设计 Token，
//  以及卡片、输入框、按钮、徽章等可复用 UI 组件和 ViewModifier。
//

import SwiftUI

// MARK: - RPColor

/// RedPulse 品牌色彩系统。
///
/// 包含品牌主色、背景色、边框色、文字色、语义色（成功/警告/危险/信息）
/// 以及各种徽章配色方案。所有颜色均使用 `Color(hex:)` 扩展初始化。
enum RPColor {
    static let brand           = Color(hex: 0xFF2442)
    static let brandLight      = Color(hex: 0xFF6B6B)
    static let brandTintBg     = Color(hex: 0xFFF1F2)
    static let brandSoftBg     = Color(hex: 0xFFF5F6)
    static let brandFocusRing  = Color(hex: 0xFF2442).opacity(0.12)

    static let background      = Color(hex: 0xFAFAFA)
    static let surface         = Color.white
    static let surfaceAlt      = Color(hex: 0xF9F9F9)

    static let border          = Color(hex: 0xEFEFEF)
    static let borderStrong    = Color(hex: 0xE5E7EB)
    static let borderDashed    = Color(hex: 0xD1D5DB)

    static let textPrimary     = Color(hex: 0x111111)
    static let textSecondary   = Color(hex: 0x6B7280)
    static let textTertiary    = Color(hex: 0x9CA3AF)
    static let textDisabled    = Color(hex: 0xC0C4CC)

    static let success         = Color(hex: 0x22C55E)
    static let info            = Color(hex: 0x3B82F6)
    static let warning         = Color(hex: 0xF59E0B)
    static let danger          = Color(hex: 0xEF4444)

    static let badgePinkBg     = Color(hex: 0xFFF0F6)
    static let badgePinkFg     = Color(hex: 0xC2185B)
    static let badgeBlueBg     = Color(hex: 0xEFF6FF)
    static let badgeBlueFg     = Color(hex: 0x1D4ED8)
    static let badgeAmberBg    = Color(hex: 0xFFFBEB)
    static let badgeAmberFg    = Color(hex: 0x92400E)
    static let badgeGreenBg    = Color(hex: 0xF0FDF4)
    static let badgeGreenFg    = Color(hex: 0x15803D)

    static let brandGradient   = LinearGradient(
        colors: [brand, brandLight],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

enum RPRadius {
    static let xs: CGFloat = 8
    static let sm: CGFloat = 10
    static let md: CGFloat = 12
    static let lg: CGFloat = 14
    static let xl: CGFloat = 16
    static let xxl: CGFloat = 20
    static let pill: CGFloat = 999
}

enum RPSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum RPShadow {
    static func card<V: View>(_ view: V) -> some View {
        view.shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 4)
    }
    static func lifted<V: View>(_ view: V) -> some View {
        view.shadow(color: Color.black.opacity(0.08), radius: 24, x: 0, y: 8)
    }
    static func modal<V: View>(_ view: V) -> some View {
        view.shadow(color: Color.black.opacity(0.18), radius: 40, x: 0, y: 20)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - View Modifiers

struct RPCardModifier: ViewModifier {
    var padding: CGFloat = RPSpacing.lg
    var radius: CGFloat = RPRadius.xl
    var lifted: Bool = false

    func body(content: Content) -> some View {
        let card = content
            .padding(padding)
            .background(RPColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(RPColor.border, lineWidth: 1)
            )
        if lifted {
            card.shadow(color: Color.black.opacity(0.08), radius: 24, x: 0, y: 6)
        } else {
            card.shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
        }
    }
}

struct RPInputFieldModifier: ViewModifier {
    var isFocused: Bool = false
    var radius: CGFloat = RPRadius.md

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RPColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(isFocused ? RPColor.brand : RPColor.borderStrong, lineWidth: 1)
            )
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(isFocused ? RPColor.brandFocusRing : Color.clear, lineWidth: 4)
            )
    }
}

struct RPBrandButtonStyle: ButtonStyle {
    var fullWidth: Bool = true
    var height: CGFloat = 50
    var radius: CGFloat = RPRadius.md
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background(
                Group {
                    if enabled {
                        RPColor.brandGradient
                    } else {
                        Color(hex: 0xE5E7EB).opacity(0.9)
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct RPSecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 44
    var radius: CGFloat = RPRadius.md

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(RPColor.brand)
            .padding(.horizontal, 16)
            .frame(height: height)
            .background(RPColor.brandTintBg)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension View {
    func rpCard(padding: CGFloat = RPSpacing.lg, radius: CGFloat = RPRadius.xl, lifted: Bool = false) -> some View {
        modifier(RPCardModifier(padding: padding, radius: radius, lifted: lifted))
    }

    func rpInput(isFocused: Bool = false, radius: CGFloat = RPRadius.md) -> some View {
        modifier(RPInputFieldModifier(isFocused: isFocused, radius: radius))
    }
}

// MARK: - Brand Logo Mark

struct RPLogoMark: View {
    var size: CGFloat = 48
    var cornerRadius: CGFloat = 14

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(RPColor.brandGradient)
            Text("R")
                .font(.system(size: size * 0.5, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: RPColor.brand.opacity(0.35), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Badge

enum RPBadgeKind {
    case pink, blue, amber, green, brand

    var bg: Color {
        switch self {
        case .pink: return RPColor.badgePinkBg
        case .blue: return RPColor.badgeBlueBg
        case .amber: return RPColor.badgeAmberBg
        case .green: return RPColor.badgeGreenBg
        case .brand: return RPColor.brandTintBg
        }
    }

    var fg: Color {
        switch self {
        case .pink: return RPColor.badgePinkFg
        case .blue: return RPColor.badgeBlueFg
        case .amber: return RPColor.badgeAmberFg
        case .green: return RPColor.badgeGreenFg
        case .brand: return RPColor.brand
        }
    }
}

struct RPBadge: View {
    let text: String
    var kind: RPBadgeKind = .brand

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(kind.fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(kind.bg)
            .clipShape(Capsule())
    }
}
