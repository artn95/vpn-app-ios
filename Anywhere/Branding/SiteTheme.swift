//
//  SiteTheme.swift
//
//  Colors and building blocks taken from the CrackVPN subscription page:
//  near-black background, dark cards with a thin border and large corner
//  radius, small uppercase letter-spaced section titles, bright green
//  buttons with dark text and blue outlined secondary buttons.
//

import SwiftUI

enum SiteTheme {
    static let background = Color(red: 0.043, green: 0.047, blue: 0.055)       // #0B0C0E
    static let card = Color(red: 0.086, green: 0.090, blue: 0.102)             // #16171A
    static let cardRaised = Color(red: 0.125, green: 0.129, blue: 0.141)       // #202124
    static let border = Color.white.opacity(0.08)
    static let green = Color(red: 0.133, green: 0.773, blue: 0.369)            // #22C55E
    static let greenSoft = Color(red: 0.133, green: 0.773, blue: 0.369).opacity(0.14)
    static let blue = Color(red: 0.231, green: 0.510, blue: 0.965)             // #3B82F6
    static let blueSoft = Color(red: 0.231, green: 0.510, blue: 0.965).opacity(0.14)
    static let telegram = Color(red: 0.16, green: 0.63, blue: 0.91)           // #29A0E8
    static let textSecondary = Color.white.opacity(0.55)
    static let cornerRadius: CGFloat = 24
}

extension View {
    /// A card of the subscription page.
    func siteCard(padding: CGFloat = 0) -> some View {
        self
            .padding(padding)
            .background(SiteTheme.card, in: .rect(cornerRadius: SiteTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: SiteTheme.cornerRadius).stroke(SiteTheme.border))
    }
}

/// Small uppercase letter-spaced title, as "ПОДКЛЮЧЕНИЕ" on the page.
struct SiteSectionTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.footnote.weight(.semibold))
            .tracking(2)
            .foregroundStyle(SiteTheme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Bright green button with dark text.
struct SitePrimaryButtonStyle: ButtonStyle {
    var tint: Color = SiteTheme.green

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.black.opacity(0.85))
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(tint, in: .rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Blue outlined button, as "QR-код" and "Поделиться" on the page.
struct SiteOutlineButtonStyle: ButtonStyle {
    var tint: Color = SiteTheme.blue

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(tint.opacity(0.12), in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.45)))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Square icon tile, as the app icons on the page.
struct SiteIconTile: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.14), in: .rect(cornerRadius: size * 0.3))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3).stroke(tint.opacity(0.25)))
    }
}

/// Stat chip, as "21 дн." / "07.01.2027" / "10" on the page.
struct SiteStatChip: View {
    let value: String
    let caption: String
    var tint: Color = SiteTheme.blue

    var body: some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(SiteTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(tint.opacity(0.10), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(tint.opacity(0.3)))
    }
}
