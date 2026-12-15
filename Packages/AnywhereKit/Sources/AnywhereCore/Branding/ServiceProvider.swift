//
//  ServiceProvider.swift
//  AnywhereCore
//
//  The VPN services this build of the app works with. Only subscriptions
//  served from one of these domains (or their subdomains) can be added.
//

import Foundation

package nonisolated enum ServiceProvider: String, CaseIterable, Sendable, Codable {
    case crackVPN
    case vpnX3

    /// Name shown in the app.
    package var displayName: String {
        switch self {
        case .crackVPN: "CrackVPN"
        case .vpnX3: "VPN-X3"
        }
    }

    /// Domains that serve this provider's subscriptions. Subdomains match too.
    package var subscriptionDomains: [String] {
        switch self {
        case .crackVPN: ["cracknet.ru"]
        case .vpnX3: ["wg-x3.ru"]
        }
    }

    /// Telegram bot used to pay for and renew the subscription.
    package var telegramBotURL: URL {
        switch self {
        case .crackVPN: URL(string: "https://t.me/CracknetVPN_bot")!
        case .vpnX3: URL(string: "https://t.me/wg_x3_bot")!
        }
    }

    /// Website / personal account.
    package var websiteURL: URL {
        switch self {
        case .crackVPN: URL(string: "https://lk.cracknet.ru")!
        case .vpnX3: URL(string: "https://wg-x-3.ru")!
        }
    }

    /// Name of the alternate app icon in the asset catalog.
    package var alternateIconName: String {
        switch self {
        case .crackVPN: "AppIcon-CrackVPN"
        case .vpnX3: "AppIcon-X3"
        }
    }

    /// The provider that serves `host`, if any.
    package static func match(host: String?) -> ServiceProvider? {
        guard var host = host?.lowercased(), !host.isEmpty else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        return allCases.first { provider in
            provider.subscriptionDomains.contains { domain in
                host == domain || host.hasSuffix("." + domain)
            }
        }
    }

    /// The provider whose subscription `urlString` points to. Only HTTPS links count.
    package static func match(subscriptionURL urlString: String) -> ServiceProvider? {
        guard let components = URLComponents(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https" else { return nil }
        return match(host: components.host)
    }
}
