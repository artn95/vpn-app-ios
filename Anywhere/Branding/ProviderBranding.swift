//
//  ProviderBranding.swift
//
//  Switches the app icon and accent color to the service whose
//  subscription is in use (CrackVPN or VPN-X3). With no subscription the
//  default icon of the app is used.
//

import SwiftUI
import WidgetKit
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

    /// Where "Renew" leads when no subscription link is known.
    nonisolated var renewURL: URL { websiteURL }

    /// Personal-account link that signs the client in by its subscription URL.
    nonisolated func autoLoginURL(subscriptionURL: String) -> URL? {
        switch self {
        case .crackVPN:
            var components = URLComponents(string: "https://lk.cracknet.ru/api/auth/sub")
            components?.queryItems = [URLQueryItem(name: "u", value: subscriptionURL)]
            return components?.url
        case .vpnX3:
            return nil
        }
    }

    /// VPN support in Telegram (used when the panel sends no support-url).
    var supportURL: URL { telegramBotURL }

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

    /// Payment page that opens already signed in: the panel's renew link,
    /// else its client page, else a sign-in link built from the subscription
    /// URL, else the provider's site.
    var paymentURL: URL? {
        for link in [renewURL, webPageURL] {
            if let link, let url = URL(string: link) { return url }
        }
        return provider?.autoLoginURL(subscriptionURL: url) ?? provider?.renewURL
    }

    /// Personal account, signed in by the subscription link when possible.
    var accountURL: URL? {
        for link in [webPageURL, renewURL] {
            if let link, let url = URL(string: link) { return url }
        }
        return provider?.autoLoginURL(subscriptionURL: url) ?? provider?.websiteURL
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

    /// Provider of the home-screen icon: the subscription added first. It
    /// stays while that subscription exists (adding a second one or switching
    /// servers does not change it), so iOS shows its "icon changed" notice
    /// only when the first subscription is deleted.
    static func iconProvider(subscriptions: [Subscription]) -> ServiceProvider? {
        subscriptions.lazy.compactMap(\.provider).first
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

    private var iconProvider: ServiceProvider? {
        ProviderBranding.iconProvider(subscriptions: subscriptionStore.subscriptions)
    }

    func body(content: Content) -> some View {
        content
            .tint(provider?.tintColor)
            .onChange(of: provider, initial: true) { _, newValue in
                // Control Center button: green for CrackVPN, blue for VPN-X3.
                guard AWCore.getControlProvider() != newValue else { return }
                AWCore.setControlProvider(newValue)
                ControlCenter.shared.reloadAllControls()
            }
            .onChange(of: iconProvider, initial: true) { _, newValue in
                ProviderBranding.applyIcon(for: newValue)
            }
    }
}

extension View {
    func providerBranding() -> some View {
        modifier(ProviderBrandingModifier())
    }
}

/// Name and logo shown inside the app: the service of the active
/// subscription, or CrackX3 when there is none.
struct BrandIdentity: Equatable {
    let name: String
    let logoImageName: String

    static let app = BrandIdentity(name: "CrackX3", logoImageName: "Logo-AirX3")

    init(name: String, logoImageName: String) {
        self.name = name
        self.logoImageName = logoImageName
    }

    init(provider: ServiceProvider?) {
        if let provider {
            self.init(name: provider.displayName, logoImageName: provider.logoImageName)
        } else {
            self = .app
        }
    }
}

/// Logo and name at the top of the main screen.
struct BrandHeader: View {
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @Environment(ProxySelection.self) private var selection

    private var brand: BrandIdentity {
        BrandIdentity(provider: ProviderBranding.activeProvider(
            subscriptions: subscriptionStore.subscriptions,
            selected: selection.selectedConfiguration
        ))
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(brand.logoImageName)
                .resizable()
                .scaledToFit()
                .frame(width: 34, height: 34)
                .clipShape(.rect(cornerRadius: 9))
            Text(brand.name)
                .font(.title2.weight(.bold))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .animation(.snappy, value: brand)
        .accessibilityElement(children: .combine)
    }
}
