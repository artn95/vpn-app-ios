//
//  ProviderBranding.swift
//
//  Switches the app icon and accent color to the service whose
//  subscription is in use (CrackVPN or VPN-X3). With no subscription the
//  default icon of the app is used.
//

import SwiftUI
import AnywhereCore
import AnywhereData

extension ServiceProvider {
    /// Accent color of the provider's brand.
    var tintColor: Color {
        switch self {
        case .crackVPN: Color(red: 0.12, green: 0.72, blue: 0.42)
        case .vpnX3: Color(red: 0.56, green: 0.27, blue: 0.93)
        }
    }

    /// Small brand logo bundled in the asset catalog.
    var logoImageName: String {
        switch self {
        case .crackVPN: "Logo-CrackVPN"
        case .vpnX3: "Logo-X3"
        }
    }
}

extension Subscription {
    /// The service this subscription belongs to, by the domain of its link.
    var provider: ServiceProvider? {
        ServiceProvider.match(subscriptionURL: url)
    }
}

@MainActor
enum ProviderBranding {
    /// The provider to brand the app with: the one of the selected server's
    /// subscription, else the first subscription in the list.
    static func activeProvider(subscriptions: [Subscription], selected: ProxyConfiguration?) -> ServiceProvider? {
        if let subscriptionId = selected?.subscriptionId,
           let provider = subscriptions.first(where: { $0.id == subscriptionId })?.provider {
            return provider
        }
        return subscriptions.lazy.compactMap(\.provider).first
    }

    /// Sets the home-screen icon for `provider` (nil: the default icon).
    static func applyIcon(for provider: ServiceProvider?) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }
        let wanted = provider?.alternateIconName
        guard application.alternateIconName != wanted else { return }
        application.setAlternateIconName(wanted) { _ in }
    }
}

/// Keeps the icon and accent color in step with the subscriptions.
struct ProviderBrandingModifier: ViewModifier {
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @Environment(ProxySelection.self) private var selection

    private var provider: ServiceProvider? {
        ProviderBranding.activeProvider(
            subscriptions: subscriptionStore.subscriptions,
            selected: selection.selectedConfiguration
        )
    }

    func body(content: Content) -> some View {
        content
            .tint(provider?.tintColor)
            .onChange(of: provider, initial: true) { _, newValue in
                ProviderBranding.applyIcon(for: newValue)
            }
    }
}

extension View {
    func providerBranding() -> some View {
        modifier(ProviderBrandingModifier())
    }
}
