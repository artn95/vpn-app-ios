//
//  ToolboxView.swift
//  Anywhere
//
//  Created by NodePassProject on 8/29/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ToolboxView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SubscriptionStore.self) private var subscriptionStore

    /// Services to show links for: those with a subscription, else all.
    private var providers: [ServiceProvider] {
        let used = ServiceProvider.allCases.filter { provider in
            subscriptionStore.subscriptions.contains { $0.provider == provider }
        }
        return used.isEmpty ? ServiceProvider.allCases : used
    }

    private static let horizontalPadding: CGFloat = 20
    private static let sectionSpacing: CGFloat = 26
    private static let cardSpacing: CGFloat = 10
    private static let columns = [GridItem(.adaptive(minimum: 160), spacing: cardSpacing)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ForEach(providers, id: \.self) { provider in
                        ServiceLinksCard(provider: provider, subscription: subscriptionStore.subscriptions.first { $0.provider == provider })
                    }
                    ForEach(ToolSection.allCases.filter { !$0.tools.isEmpty }) { section in
                        VStack(spacing: 0) {
                            SiteSectionTitle(text: section.title)
                                .padding(.horizontal, 20)
                                .padding(.top, 18)
                                .padding(.bottom, 14)
                            Rectangle().fill(SiteTheme.border).frame(height: 1)
                            ForEach(Array(section.tools.enumerated()), id: \.element) { index, tool in
                                if index > 0 {
                                    Rectangle().fill(SiteTheme.border).frame(height: 1)
                                        .padding(.leading, 76)
                                }
                                NavigationLink {
                                    destination(for: tool)
                                } label: {
                                    ToolRow(tool: tool)
                                }
                                .buttonStyle(ToolRowButtonStyle())
                            }
                        }
                        .siteCard()
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
                .padding(.horizontal, 16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(SiteTheme.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .toolbarBackground(SiteTheme.background, for: .navigationBar)
        }
    }

    // MARK: - Destinations

    @ViewBuilder
    private func destination(for tool: Tool) -> some View {
        switch tool {
        case .energy:
            EnergyView()
        case .data:
            DataView()
        case .personalization:
            PersonalizationView()
        case .tunnel:
            TunnelView()
        case .purify:
            PurifyView()
        case .routing:
            RoutingView()
        case .mitm:
            MITMView()
        case .modules:
            ModulesView()
        case .certificates:
            CertificatesView()
        case .scenes:
            ScenesView()
        case .diagnosis:
            DiagnosisView()
        case .about:
            AboutView()
        }
    }
}

// MARK: - Service links

private struct ServiceLinksCard: View {
    let provider: ServiceProvider
    let subscription: Subscription?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(provider.logoImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .clipShape(.rect(cornerRadius: 8))
                SiteSectionTitle(text: provider.displayName)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            Rectangle().fill(SiteTheme.border).frame(height: 1)
            LinkRow(title: String(localized: "Renew"), subtitle: String(localized: "Payment on the website"), symbol: "creditcard.fill", tint: provider.tintColor, url: subscription?.paymentURL ?? provider.renewURL)
            Rectangle().fill(SiteTheme.border).frame(height: 1).padding(.leading, 76)
            LinkRow(title: String(localized: "Personal Account"), subtitle: provider.websiteURL.host ?? "", symbol: "person.crop.circle.fill", tint: .blue, url: subscription?.accountURL ?? provider.websiteURL)
            Rectangle().fill(SiteTheme.border).frame(height: 1).padding(.leading, 76)
            LinkRow(title: String(localized: "Support"), subtitle: String(localized: "VPN support in Telegram"), symbol: "paperplane.fill", tint: .cyan, url: provider.supportURL)
        }
        .siteCard()
    }
}

private struct LinkRow: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 16) {
                SiteIconTile(symbol: symbol, tint: tint, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(SiteTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(width: 30, height: 30)
                    .background(SiteTheme.cardRaised, in: .circle)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(ToolRowButtonStyle())
    }
}

// MARK: - Row

private struct ToolRow: View {
    let tool: Tool

    var body: some View {
        HStack(spacing: 16) {
            SiteIconTile(symbol: tool.symbol, tint: tool.tint, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(tool.name)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(tool.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(SiteTheme.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 30, height: 30)
                .background(SiteTheme.cardRaised, in: .circle)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(.rect)
    }
}

private struct ToolRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.white.opacity(0.05) : .clear)
    }
}
